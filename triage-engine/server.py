"""MediMe Triage API Engine — FastAPI wrapper around the LangGraph triage graph.

The graph (triage_graph.py) is a human-in-the-loop state machine. Each
conversation is keyed by `thread_id` (session_id). The graph pauses at the
`collect_input` node via LangGraph `interrupt()`; the client resumes it by
sending the patient's next answer, forwarded through `Command(resume=...)`.

Deployment model (mobile-only): the Flutter app never calls this service
directly. The MediMe backend proxies patient turns here over an ngrok tunnel,
authenticating with a shared `X-Triage-Key` header. Ollama (llama3.1) runs on
the same host as this process — no cloud LLM, no token cost.

Session state is persisted to SQLite (SqliteSaver) so an engine restart does
not drop in-flight conversations.
"""

import logging
import os
import sqlite3
import threading

from fastapi import FastAPI, HTTPException, Header
from pydantic import BaseModel
from typing import Optional, List, Dict, Any
import uvicorn

from langgraph.types import Command
from langgraph.checkpoint.sqlite import SqliteSaver

from triage_graph import (
    build_triage_graph,
    detect_transcript_language,
    _heuristic_summary,
    _SUMMARIZER,
    _translate_specialty,
    _translate_differential,
)

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

# Shared secret. The backend must send it as `X-Triage-Key`. If unset, the
# guard is disabled (local dev only) — set it in production.
TRIAGE_SHARED_KEY: str = os.getenv("TRIAGE_SHARED_KEY", "")

# Durable checkpoint store. Lives next to the KB on the host disk.
CHECKPOINT_DB: str = os.getenv("TRIAGE_CHECKPOINT_DB", "triage_sessions.sqlite3")

logger = logging.getLogger("medime.triage")

# Persistent SQLite connection. `check_same_thread=False` lets Starlette's
# threadpool workers reuse the single connection, but sqlite3 connections are
# NOT safe for *concurrent* use across threads. We serialize every graph
# invocation (which drives all checkpoint reads/writes) behind this lock so no
# two threadpool workers touch the connection at the same time. See M8.
_conn = sqlite3.connect(CHECKPOINT_DB, check_same_thread=False)
_checkpointer = SqliteSaver(_conn)
_graph_lock = threading.Lock()

# Compiled once at process start with the durable checkpointer.
triage_graph = build_triage_graph(checkpointer=_checkpointer)

app = FastAPI(title="MediMe Triage API Engine")


class TriageRequest(BaseModel):
    session_id: str  # Unique ID per user/conversation to maintain state
    message: str     # The patient's natural language input
    # Optional patient context threaded into the graph for the assistant lanes
    # (lab_explain / medication_qa) and the clinical reasoner. Shape:
    #   {"medications": [...], "lab_results": [...]}
    context: Optional[Dict[str, Any]] = None


class TriageResponse(BaseModel):
    status: str                       # "looping", "complete", "emergency", or "assistant"
    response_text: str                # The next question or final instructions
    extracted_context: Dict[str, Any] # Current parsed clinical values
    # differentials: [{diagnosis: str, score: float}] on complete; plain strings on emergency.
    differentials: Optional[List[Any]] = None
    # match_scores: {condition_name: 0.0-1.0} — top 10 scored conditions.
    # Frontend multiplies by 100 to display "Migraine — 84% Match".
    match_scores: Optional[Dict[str, float]] = None
    specialty: Optional[str] = None
    urgency: Optional[str] = None
    # Booking signal. On a completed triage `book` is True and `book_specialty`
    # names the specialty the client should offer to book a doctor in. Both stay
    # unset for "looping" turns and for the emergency branch (escalate, not book).
    book: bool = False
    book_specialty: Optional[str] = None


class SummarizeRequest(BaseModel):
    session_id: str
    # Chronological chat turns: [{"role": "user"|"assistant", "content": str}, ...]
    transcript: List[Dict[str, str]]
    # Optional patient context: {"medications": [...], "lab_results": [...]}
    context: Optional[Dict[str, Any]] = None


class SummaryResponse(BaseModel):
    title: str          # short topic title (<= ~80 chars)
    key_topics: str     # what the patient discussed / asked about
    advice_given: str   # what the bot advised / explained (non-diagnostic)
    red_flags: str      # any emergency/red-flag mentions, else ""
    doctor_notes: str   # clinical HPI-style note for the treating doctor (always English)
    language: str       # 'en' | 'ar'


# Up to three differentials are summarized in the closing message.
MAX_SUMMARY_DIFFERENTIALS: int = 3


def _build_completion_text(
    differentials: List[str],
    specialty: str,
    lang: str,
) -> str:
    """Compose the final triage summary: the top differentials, the routed
    specialty, and an explicit invite to book a doctor in that specialty.
    Bilingual (English / Arabic) keyed by the patient's detected language."""
    top = differentials[:MAX_SUMMARY_DIFFERENTIALS]

    if lang == "ar":
        top_translated = [_translate_differential(d, "ar") for d in top]
        specialty_translated = _translate_specialty(specialty, "ar")
        if top_translated:
            dx = "، ".join(top_translated)
            lead = f"بناءً على ما وصفته، الاحتمالات الأكثر ترجيحًا هي: {dx}."
        else:
            lead = "بناءً على ما وصفته، لم أتمكن من تحديد حالة بعينها."
        return (
            f"{lead} أنصح بمراجعة طبيب {specialty_translated}. "
            f"هل ترغب في حجز موعد مع طبيب {specialty_translated}؟"
        )

    if top:
        dx = ", ".join(top)
        lead = f"Based on what you've described, the most likely possibilities are: {dx}."
    else:
        lead = "Based on what you've described, I couldn't pinpoint a single specific condition."
    return (
        f"{lead} I recommend seeing a {specialty} specialist. "
        f"Would you like to book an appointment with a {specialty} doctor?"
    )


def _require_key(x_triage_key: Optional[str]) -> None:
    """Reject requests without the shared secret when one is configured."""
    if TRIAGE_SHARED_KEY and x_triage_key != TRIAGE_SHARED_KEY:
        raise HTTPException(status_code=401, detail="Invalid or missing triage key.")


def _differentials_to_strings(diffs: List[dict]) -> List[str]:
    """Graph stores differentials as [{'diagnosis': str, ...}]; flatten to names."""
    return [d.get("diagnosis") for d in (diffs or []) if d.get("diagnosis")]


@app.get("/health")
async def health() -> Dict[str, str]:
    """Liveness probe for the tunnel / backend reachability check."""
    return {"status": "ok"}


@app.post("/triage", response_model=TriageResponse)
def process_triage_step(
    payload: TriageRequest,
    x_triage_key: Optional[str] = Header(default=None),
):
    # Sync def (NOT async): the LangGraph invoke -> Ollama call is blocking and
    # can take 20-40s. Starlette runs sync routes in a threadpool, keeping the
    # event loop free so tunnel keepalives don't time out (else origin drops).
    _require_key(x_triage_key)

    config = {"configurable": {"thread_id": payload.session_id}}

    try:
        # Serialize all graph access: the shared SQLite checkpoint connection is
        # not safe for concurrent use across Starlette threadpool workers (M8).
        with _graph_lock:
            # If the thread is paused on an interrupt, `.next` names the pending
            # node (e.g. ("collect_input",)). Empty/absent => new/finished thread.
            snapshot = triage_graph.get_state(config)
            is_paused = bool(snapshot.next)

            if is_paused:
                # Resume the interrupted graph with the patient's answer.
                triage_graph.invoke(Command(resume=payload.message), config=config)
            else:
                # New conversation thread — seed the initial state. Patient
                # context (labs/meds) feeds the assistant lanes + reasoner.
                initial = {
                    "user_input": payload.message,
                    "conversation": [payload.message],
                    "loop_count": 0,
                    "extracted": {},
                    "patient_context": payload.context or {},
                }
                triage_graph.invoke(initial, config=config)

            # Re-read where the graph settled.
            current = triage_graph.get_state(config)
        data = current.values

        # Case A: deterministic emergency gate fired (red_flag -> emergency_halt).
        if data.get("outcome") == "emergency":
            return TriageResponse(
                status="emergency",
                response_text="Emergency detected. Escalate immediately.",
                extracted_context=data.get("extracted", {}),
                specialty=data.get("specialty"),
                urgency=data.get("urgency", "immediate"),
            )

        # Case A2: assistant lane answered (lab_explain / medication_qa /
        # general_qa) and the graph is now PAUSED at the assistant_collect
        # interrupt awaiting the patient's next message. Return the reply with
        # status="assistant"; no booking, no triage loop. This MUST precede the
        # generic looping branch (Case B) so an assistant pause is not mistaken
        # for a triage question pause. Detected by either the conversational
        # outcome flag or the pending assistant_collect node.
        paused_on_assistant = "assistant_collect" in (current.next or ())
        if data.get("outcome") == "assistant" or paused_on_assistant:
            return TriageResponse(
                status="assistant",
                response_text=data.get("assistant_text")
                or "I'm sorry, I couldn't generate a response.",
                extracted_context=data.get("extracted", {}),
                book=False,
            )

        # Case B: graph paused at collect_input — needs another answer.
        if current.next:
            return TriageResponse(
                status="looping",
                response_text=data.get("next_question") or "Can you provide more details?",
                extracted_context=data.get("extracted", {}),
            )

        # Case C: loop completed / threshold hit — triage routed. Emit the top
        # differentials WITH match scores, the routed specialty + urgency, the
        # full score_map (top 10) for the frontend percentage display, and a
        # booking signal so the client can offer to book a doctor.
        extracted  = data.get("extracted", {})
        lang       = extracted.get("detected_language", "en")
        raw_diffs  = data.get("differentials", [])
        specialty  = data.get("specialty") or "General Practice"
        urgency    = data.get("urgency") or "routine"
        raw_scores = data.get("score_map", {})

        # Build [{diagnosis, score}] list for the response (max 3).
        diff_objects: List[Dict[str, Any]] = []
        for entry in raw_diffs[:MAX_SUMMARY_DIFFERENTIALS]:
            if isinstance(entry, dict):
                dx    = entry.get("diagnosis", "")
                score = entry.get("score", 0.0)
            else:
                dx    = str(entry)
                score = raw_scores.get(dx, 0.0)
            if not dx:
                continue
            translated_dx = _translate_differential(dx, lang) if lang == "ar" else dx
            diff_objects.append({"diagnosis": translated_dx, "score": round(float(score), 4)})

        # Top-10 match_scores map (translated condition names for Arabic).
        top_scores: Dict[str, float] = {}
        for cond, sc in list(raw_scores.items())[:10]:
            key = _translate_differential(cond, lang) if lang == "ar" else cond
            top_scores[key] = round(float(sc), 4)

        # Flat diagnosis name list for the completion text builder.
        diff_names = [d["diagnosis"] for d in diff_objects]
        translated_specialty = _translate_specialty(specialty, lang) if lang == "ar" else specialty

        return TriageResponse(
            status="complete",
            response_text=_build_completion_text(diff_names, translated_specialty, lang),
            extracted_context=extracted,
            differentials=diff_objects,
            match_scores=top_scores if top_scores else None,
            specialty=translated_specialty,
            urgency=urgency,
            book=True,
            book_specialty=translated_specialty,
        )

    except HTTPException:
        raise
    except Exception:
        # Log the full traceback server-side; never leak internals to clients (M9).
        logger.exception("Unhandled error in /triage for session %s", payload.session_id)
        raise HTTPException(status_code=500, detail="Internal triage error")


@app.post("/summarize", response_model=SummaryResponse)
def summarize_chat(
    payload: SummarizeRequest,
    x_triage_key: Optional[str] = Header(default=None),
) -> SummaryResponse:
    # Sync def (NOT async): the Ollama summarization call is blocking and slow.
    # Starlette runs sync routes in a threadpool so the event loop stays free.
    _require_key(x_triage_key)

    transcript = payload.transcript or []
    lang = detect_transcript_language(transcript)

    # Empty transcript guard — return a minimal, in-language summary.
    if not transcript:
        title = "ملخص المحادثة" if lang == "ar" else "Chat summary"
        return SummaryResponse(
            title=title,
            key_topics="",
            advice_given="",
            red_flags="",
            doctor_notes="",
            language=lang,
        )

    # Prefer the Ollama structured summarizer; on ANY failure (unavailable or
    # invoke throws) fall back to the deterministic heuristic. Never 500.
    try:
        ctx = payload.context or {}
        if _SUMMARIZER is not None:
            summary = _SUMMARIZER(transcript, ctx, lang)
        else:
            summary = _heuristic_summary(transcript, lang)
    except Exception:
        # Do NOT log transcript/PHI contents — session id only.
        logger.exception(
            "Summarizer failed for session %s; using heuristic", payload.session_id
        )
        summary = _heuristic_summary(transcript, lang)

    return SummaryResponse(
        title=summary.title,
        key_topics=summary.key_topics,
        advice_given=summary.advice_given,
        red_flags=summary.red_flags,
        doctor_notes=summary.doctor_notes,
        language=lang,
    )


if __name__ == "__main__":
    # Local API server on http://127.0.0.1:8000
    uvicorn.run("server:app", host="0.0.0.0", port=8000, reload=True)
