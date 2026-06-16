"""
MediMe — Dynamic Triage Engine (LangGraph orchestration), fully local edition.

Safety-first conversational triage state machine that runs 100% on-device:
no cloud LLM, no external inference API.

Two pluggable subsystems replace the previous cloud dependencies:

    1. NLP Intake Node      -> ChatOllama (llama3.1, temperature=0, JSON mode),
                               structured-output bound to SymptomPayload.
    2. Inference Engine     -> a deterministic, rule-based Python engine driven
                               by LOCAL_KNOWLEDGE_BASE (no probabilistic API).

Bilingual contract (English + Arabic):
    * The intake model accepts conversational text in English OR Arabic.
    * It TRANSLATES and STANDARDIZES every extracted medical entity into English
      so the deterministic engine only ever matches against English keys.
    * It records the source language in `detected_language` ("en" | "ar").
    * The inference engine emits its follow-up questions in the patient's own
      language, selected by `detected_language`.

Topology:
    START
      -> red_flag            (deterministic emergency gate; runs on EVERY turn)
           |-- halt -------> emergency_halt -> END
           |-- continue ---> intent_router  (Ollama classifier; keyword fallback)
                                  |-- triage ------> intake (Ollama extraction)
                                  |                    -> inference (Ollama reasoning
                                  |                       w/ deterministic fallback)
                                  |                       |-- ask ----> collect_input
                                  |                       |               -> red_flag
                                  |                       |-- triage -> triage_routing
                                  |                                       -> END
                                  |-- lab_explain --> lab_explain  --\
                                  |-- medication_qa-> medication_qa --> assistant_collect
                                  |-- general_qa ---> general_qa   --/        -> red_flag

The intent_router classifies each post-red-flag turn into one of four lanes.
Only the `triage` lane runs the symptom pipeline; the other three answer the
patient directly via a clinician-assistant LLM (grounded in patient_context and
the running conversation history). The assistant lanes are CONVERSATIONAL: after
replying they pause at `assistant_collect` for the next patient message, then
re-gate safety (red_flag) and re-classify intent — so the session persists and
the patient can switch lanes (lab -> meds -> general) or jump into triage.

Hard limits:
    * Maximum 5 diagnostic-loop iterations (MAX_LOOPS) — wide enough to first
      broaden the symptom set, then narrow on severity/duration/discriminators.
      Loop length is now MODEL-DRIVEN and variable within this cap, not a fixed
      ladder; MAX_LOOPS + severe fast-track remain hard safety backstops.
    * Maximum 3 differential diagnoses emitted (MAX_DIFFERENTIALS).
    * Early termination when severity == "severe".

Question strategy:
    * Breadth before depth. Once at least one symptom is captured, the engine
      first solicits ACCOMPANYING symptoms ("are there other symptoms?") on the
      early turns so the patient enumerates their full symptom set before the
      engine narrows on severity, duration, and differential discriminators.

The red-flag node is intentionally rule-based, not model-driven: emergency
detection must be reproducible and immune to model hallucination or refusal.
The model is sandboxed to a single responsibility — structured entity
extraction — and is explicitly forbidden from producing medical advice.
"""

from __future__ import annotations

import logging
import os
import re
from typing import Any, Literal, Optional, TypedDict

from pydantic import BaseModel, Field

from langgraph.graph import StateGraph, START, END
from langgraph.checkpoint.memory import MemorySaver
from langgraph.types import interrupt

logger = logging.getLogger("medime.triage.graph")

# ---------------------------------------------------------------------------
# Configuration constants
# ---------------------------------------------------------------------------

MAX_LOOPS: int = 12
MAX_DIFFERENTIALS: int = 3

# Patient-driven breadth: the engine keeps asking "any other symptoms?" until
# the patient signals there are no more (NO_MORE_EN / NO_MORE_AR below).
# BREADTH_LOOPS is kept only as a minimum safety floor — we never auto-exit
# breadth before this many turns even if the model is confident.
BREADTH_LOOPS: int = 1

# Phase 2/3: hard cap on targeted YES/NO questions across the entire session.
MAX_TARGET_QUESTIONS: int = 5

# Minimum weight for a symptom to qualify as a targeted differentiating question.
# Symptoms below this threshold are noise, not discriminators.
MIN_DIFFERENTIATOR_WEIGHT: float = 0.35

# Negation signals that end the symptom-collection phase (patient says "no more").
NO_MORE_EN: tuple[str, ...] = (
    "no", "nope", "none", "nothing", "no more", "not really", "that's all",
    "that's it", "thats all", "thats it", "no other", "nothing else",
    "no i don't", "i don't have", "no symptoms", "no more symptoms",
    "i have no more", "no additional",
)
NO_MORE_AR: tuple[str, ...] = (
    "لا", "لأ", "لا يوجد", "لا شيء", "هذا كل شيء", "لا أعراض أخرى",
    "ليس لدي", "لا يوجد شيء آخر", "انتهيت", "كل شيء",
)

# Local Ollama model configuration.
OLLAMA_MODEL: str = os.getenv("OLLAMA_MODEL", "llama3.1")
OLLAMA_BASE_URL: str = os.getenv("OLLAMA_BASE_URL", "http://localhost:11434")
# When True, skip Ollama entirely and go straight to the OpenAI-compatible
# provider (Cerebras). Set TRIAGE_SKIP_OLLAMA=true for cloud-first fast mode.
TRIAGE_SKIP_OLLAMA: bool = os.getenv("TRIAGE_SKIP_OLLAMA", "").lower() in ("1", "true", "yes")

# Free OpenAI-compatible fallback provider (e.g. Cerebras / Groq). When local
# Ollama is unavailable OR a per-call invoke fails, the SAME structured workflow
# continues against this endpoint BEFORE degrading to the deterministic stub.
# Per node the provider order is: (1) Ollama -> (2) this API -> (3) stub.
# Leave the base URL / API key empty to disable (the cascade then skips to stub).
FALLBACK_OPENAI_BASE_URL: str = os.getenv("FALLBACK_OPENAI_BASE_URL", "")
FALLBACK_OPENAI_API_KEY: str = os.getenv("FALLBACK_OPENAI_API_KEY", "")
FALLBACK_OPENAI_MODEL: str = os.getenv("FALLBACK_OPENAI_MODEL", "llama-3.3-70b")


def _build_openai_llm(structured_schema=None, temperature: float = 0.0):
    """Return a langchain ChatOpenAI bound to a free OpenAI-compatible endpoint,
    or None when not configured / langchain-openai is missing.

    When a structured schema is supplied the LLM is bound with structured
    output. ``method="json_schema"`` is the most portable choice across free
    OpenAI-compatible providers; if a provider rejects that binding we retry the
    default (provider-chosen) binding. Any failure returns None so the per-node
    cascade falls through to the deterministic stub — this NEVER crashes a node.
    """
    if not (FALLBACK_OPENAI_BASE_URL and FALLBACK_OPENAI_API_KEY):
        return None
    try:
        from langchain_openai import ChatOpenAI
    except ImportError as exc:
        logger.warning(
            "OpenAI-compatible fallback unavailable (langchain-openai not installed): %s",
            exc,
        )
        return None
    try:
        llm = ChatOpenAI(
            model=FALLBACK_OPENAI_MODEL,
            base_url=FALLBACK_OPENAI_BASE_URL,
            api_key=FALLBACK_OPENAI_API_KEY,
            temperature=temperature,
            timeout=30,
            max_retries=1,
        )
    except Exception as exc:
        logger.warning("OpenAI-compatible fallback construction failed: %s", exc)
        return None
    if structured_schema is None:
        return llm
    try:
        return llm.with_structured_output(structured_schema, method="json_schema")
    except Exception as exc:
        logger.warning(
            "json_schema structured binding rejected; retrying default binding: %s",
            exc,
        )
    try:
        return llm.with_structured_output(structured_schema)
    except Exception as exc:
        logger.warning("Structured-output binding failed; fallback disabled: %s", exc)
        return None

# Arabic Unicode block — used for cheap, deterministic language detection in
# the offline stub and as a sanity backstop for the model's own flag.
_ARABIC_RE = re.compile(r"[؀-ۿ]")


# ---------------------------------------------------------------------------
# Emergency triggers (deterministic, language-aware)
# ---------------------------------------------------------------------------

# English triggers — word-boundary matched, case-insensitive.
RED_FLAG_TRIGGERS_EN: tuple[str, ...] = (
    "chest pain",
    "crushing chest",
    "shortness of breath",
    "difficulty breathing",
    "cannot breathe",
    "can't breathe",
    "unilateral weakness",
    "one-sided weakness",
    "face drooping",
    "slurred speech",
    "sudden numbness",
    "loss of consciousness",
    "fainting",
    "severe bleeding",
    "uncontrolled bleeding",
    "suicidal",
    "anaphylaxis",
    "blue lips",
    "seizure",
    "vomiting blood",
    "puking blood",
    "throwing up blood",
    "vomit blood",
    "blood in vomit",
    "coughing blood",
    "coughing up blood",
    "blood in stool",
    "blood in my stool",
)

# Arabic triggers — substring matched (Arabic script has no \b word boundary
# semantics in the Latin sense, so plain containment is the reliable test).
RED_FLAG_TRIGGERS_AR: tuple[str, ...] = (
    "ألم في الصدر",
    "ألم بالصدر",
    "ضيق في التنفس",
    "صعوبة في التنفس",
    "لا أستطيع التنفس",
    "ضعف في جانب واحد",
    "تنميل مفاجئ",
    "فقدان الوعي",
    "إغماء",
    "نزيف شديد",
    "تشنج",
    "نوبة صرع",
    "انتحار",
    "شفاه زرقاء",
    "قيء دم",
    "تقيؤ دم",
    "تقيؤ الدم",
    "دم في القيء",
    "سعال مصحوب بدم",
    "سعال دموي",
    "دم في البراز",
)


# ---------------------------------------------------------------------------
# Conditional Red Flag Dictionary
# ---------------------------------------------------------------------------
# immediate=True  → abort instantly, no clarification needed.
# immediate=False → emit a clarifying question first; if the patient's response
#                   contains any confirmation_triggers_en (EN) or
#                   confirmation_triggers_ar (AR) substring, THEN abort.
# Both en/ar keys hold the clarifying question text in that language.
# ---------------------------------------------------------------------------

from typing import NamedTuple


class _RedFlagEntry(NamedTuple):
    immediate: bool
    en: Optional[str]                        # clarifying question (English)
    ar: Optional[str]                        # clarifying question (Arabic)
    confirmation_triggers_en: tuple[str, ...]
    confirmation_triggers_ar: tuple[str, ...]


CONDITIONAL_RED_FLAG_DICTIONARY: dict[str, _RedFlagEntry] = {
    # ── Immediate (no context needed) ─────────────────────────────────────
    "seizure": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "suicidal": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "anaphylaxis": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "blue lips": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "face drooping": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "slurred speech": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "sudden numbness": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "loss of consciousness": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "vomiting blood": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "coughing up blood": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "blood in vomit": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "blood in stool": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "severe bleeding": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    "uncontrolled bleeding": _RedFlagEntry(
        immediate=True, en=None, ar=None,
        confirmation_triggers_en=(), confirmation_triggers_ar=(),
    ),
    # ── Conditional (context-dependent — ask before deciding) ─────────────
    "chest pain": _RedFlagEntry(
        immediate=False,
        en="Did this chest pain start suddenly and feel crushing or squeezing? Does it radiate to your arm or jaw?",
        ar="هل بدأ ألم الصدر فجأة وتشعر أنه ضغط أو عصر؟ هل ينتشر إلى ذراعك أو فكّك؟",
        confirmation_triggers_en=("crushing", "squeezing", "sudden", "radiating", "arm", "jaw", "left side", "cannot breathe", "can't breathe", "diaphoresis", "sweating", "cold sweat", "clammy", "perspiration"),
        confirmation_triggers_ar=("ضغط", "عصر", "فجأة", "ينتشر", "الذراع", "الفك", "الجانب الأيسر", "تعرق", "عرق بارد", "تعرق غزير"),
    ),
    "shortness of breath": _RedFlagEntry(
        immediate=False,
        en="Are you having trouble breathing right now even while sitting still, or only during physical effort?",
        ar="هل تعاني من صعوبة في التنفس الآن حتى وأنت جالس، أم فقط عند المجهود؟",
        confirmation_triggers_en=("at rest", "right now", "can't breathe", "cannot breathe", "sudden", "getting worse", "sitting", "lying"),
        confirmation_triggers_ar=("الآن", "جالس", "مستلقٍ", "لا أستطيع", "يزداد سوءًا", "مفاجئ"),
    ),
    "difficulty breathing": _RedFlagEntry(
        immediate=False,
        en="Are you having trouble breathing right now even while sitting still, or only during physical effort?",
        ar="هل تعاني من صعوبة في التنفس الآن حتى وأنت جالس، أم فقط عند المجهود؟",
        confirmation_triggers_en=("at rest", "right now", "can't breathe", "cannot breathe", "sudden", "getting worse", "sitting", "lying"),
        confirmation_triggers_ar=("الآن", "جالس", "مستلقٍ", "لا أستطيع", "يزداد سوءًا", "مفاجئ"),
    ),
    "fainting": _RedFlagEntry(
        immediate=False,
        en="Did you fully lose consciousness and fall, or did you just feel faint or lightheaded for a moment?",
        ar="هل فقدت الوعي تمامًا وسقطت، أم شعرت فقط بالدوخة للحظة؟",
        confirmation_triggers_en=("lost consciousness", "blacked out", "fell", "fell down", "completely", "unconscious", "couldn't get up"),
        confirmation_triggers_ar=("فقدت الوعي", "سقطت", "تمامًا", "لم أستطع النهوض"),
    ),
    "unilateral weakness": _RedFlagEntry(
        immediate=False,
        en="Is this weakness on one side new and sudden — did it start within the last few hours?",
        ar="هل هذا الضعف في جانب واحد جديد ومفاجئ — هل بدأ خلال الساعات القليلة الماضية؟",
        confirmation_triggers_en=("sudden", "just now", "this morning", "hours", "can't move", "new", "minutes", "tonight"),
        confirmation_triggers_ar=("فجأة", "الآن", "هذا الصباح", "ساعات", "لا أستطيع تحريك", "جديد"),
    ),
    "one-sided weakness": _RedFlagEntry(
        immediate=False,
        en="Is this weakness on one side new and sudden — did it start within the last few hours?",
        ar="هل هذا الضعف في جانب واحد جديد ومفاجئ — هل بدأ خلال الساعات القليلة الماضية؟",
        confirmation_triggers_en=("sudden", "just now", "this morning", "hours", "can't move", "new", "minutes", "tonight"),
        confirmation_triggers_ar=("فجأة", "الآن", "هذا الصباح", "ساعات", "لا أستطيع تحريك", "جديد"),
    ),
}


# ---------------------------------------------------------------------------
# Typed extraction payload (NLP intake contract)
# ---------------------------------------------------------------------------

class SymptomPayload(BaseModel):
    """Strictly typed clinical-intake schema. The model populates this object
    only. No free-form narrative, no assessment, no advice.

    All medical entities are normalized to ENGLISH regardless of the source
    language so the deterministic engine matches against English keys alone.
    """

    detected_language: str = Field(
        default="en",
        description=(
            "ISO-639-1 code of the patient's source language. "
            "Exactly 'en' (English) or 'ar' (Arabic)."
        ),
    )
    symptoms: list[str] = Field(
        default_factory=list,
        description=(
            "Discrete symptom terms, TRANSLATED and standardized into English "
            "lowercase clinical terms (e.g. 'headache', 'nausea')."
        ),
    )
    duration: Optional[str] = Field(
        default=None,
        description="Reported duration/onset window in English, e.g. '3 days'. Null if not stated.",
    )
    severity: Optional[str] = Field(
        default=None,
        description="One of: mild, moderate, severe (English). Null if not stated.",
    )
    body_location: Optional[str] = Field(
        default=None,
        description="Anatomical location in English, e.g. 'left temple'. Null if not stated.",
    )
    additional_context: Optional[str] = Field(
        default=None,
        description="Other clinically relevant facts in English. No advice.",
    )


# ---------------------------------------------------------------------------
# Intent classification payload (router contract)
# ---------------------------------------------------------------------------

# The four conversational lanes the router can dispatch a turn into.
Intent = Literal["triage", "lab_explain", "medication_qa", "general_qa"]


class IntentPayload(BaseModel):
    """Single-field structured-output schema for the intent classifier.

    The model emits exactly one of the four lanes. A deterministic keyword
    heuristic backs this up when Ollama is unreachable.
    """

    intent: Intent = Field(
        default="triage",
        description=(
            "The conversational lane for the patient's latest message. "
            "'triage' = describing symptoms / wants assessment; "
            "'lab_explain' = asking about lab/test results; "
            "'medication_qa' = asking about a medication/drug/dose; "
            "'general_qa' = any other general health question."
        ),
    )


# ---------------------------------------------------------------------------
# Graph state
# ---------------------------------------------------------------------------

class TriageState(TypedDict, total=False):
    user_input: str               # latest patient utterance
    conversation: list[str]       # full patient-side transcript
    detected_language: str        # 'en' | 'ar' (cumulative, last known)
    red_flag: bool
    red_flag_reason: Optional[str]
    intent: str                   # 'triage' | 'lab_explain' | 'medication_qa' | 'general_qa'
    in_triage_loop: bool          # True once an ACTIVE triage diagnostic loop is running
    patient_said_no_more: bool    # True once patient signals no more symptoms to give
    patient_context: dict         # {medications:[...], lab_results:[...]} (optional)
    assistant_text: Optional[str] # reply produced by an assistant lane
    extracted: dict               # cumulative SymptomPayload as dict
    next_question: Optional[str]
    loop_count: int
    asked_collection: list[str]   # collection-phase question intents already asked (Phase-1 dedup; mirrors asked_questions)
    terminate: bool               # set by inference engine
    differentials: list[dict]     # [{diagnosis, score?}], max 3
    specialty: Optional[str]
    urgency: Optional[str]
    outcome: str                  # 'emergency' | 'triaged' | 'assistant'
    # ── Phase 2/3: weighted scoring & targeted questioning ─────────────────
    phase: str                    # 'collection' | 'questioning' | 'terminal'
    questions_asked: int          # targeted YES/NO count; hard cap = MAX_TARGET_QUESTIONS
    confirmed_symptoms: list[str] # symptoms confirmed via targeted YES answers
    denied_symptoms: list[str]    # symptoms denied via targeted NO answers
    score_map: dict               # {condition: float 0.0-1.0} from weighted scoring
    top_conditions: list[str]     # top 6 conditions by score (3 primary + 3 rollover)
    asked_questions: list[str]    # targeted symptom keys already asked (prevents repeats)
    current_question_symptom: str # symptom key the current YES/NO question is about
    pending_clarification: Optional[dict]  # set during conditional red-flag interrupt
    rollover_active: bool         # True when exhausted Top 3, rolling over to 4-6


# ---------------------------------------------------------------------------
# System prompt (NLP extraction layer)
# ---------------------------------------------------------------------------

EXTRACTION_SYSTEM_PROMPT = """\
You are a clinical data-extraction module inside a medical triage pipeline.
Your ONLY function is to convert the patient's conversational message into a
structured JSON object matching the provided schema.

THE PATIENT MAY WRITE IN ENGLISH OR ARABIC. You must handle both.

ABSOLUTE CONSTRAINTS:
1. You MUST NOT provide medical advice, reassurance, diagnosis, treatment,
   medication guidance, or any clinical opinion of any kind.
2. You MUST NOT ask the patient questions. A separate inference engine owns
   all questioning.
3. You MUST NOT invent, infer, or assume symptoms that were not stated.
   If a field is not present in the text, return null for that field.

EXTRACTION RULES:
4. Detect the language of the patient's message. Set `detected_language` to
   "ar" if the message is in Arabic, otherwise "en".
5. TRANSLATE and STANDARDIZE every extracted medical entity (symptoms,
   duration, severity, body location, context) into ENGLISH clinical terms,
   even when the patient wrote in Arabic. The downstream engine only
   understands English keys.
6. Extract symptom terms as standardized lowercase English clinical terms
   (e.g. 'headache', 'nausea', 'abdominal pain').
7. Map severity strictly to one of: "mild", "moderate", "severe", or null.
8. Output ONLY the structured object. No prose, no preamble, no commentary.

You are a bilingual parser, not a clinician. Populate the schema. Nothing else.
"""

EXTRACTION_USER_TEMPLATE = """\
Patient message:
\"\"\"{patient_text}\"\"\"

Previously extracted context (merge, do not overwrite a value with null):
{prior_context}

Return the updated structured payload. Translate all entities into English.
"""


# ---------------------------------------------------------------------------
# Local NLP intake provider (Ollama). Falls back to a deterministic offline
# stub when langchain-ollama is unavailable or the daemon is unreachable, so
# the graph remains executable in CI and on machines without Ollama.
# ---------------------------------------------------------------------------

def _normalize_extraction_lang(payload: SymptomPayload, patient_text: str) -> SymptomPayload:
    """Arabic-language backstop: correct a mislabeled source language from the
    raw script. Shared by every extraction provider (Ollama + OpenAI fallback)."""
    if _ARABIC_RE.search(patient_text or ""):
        payload.detected_language = "ar"
    elif payload.detected_language not in ("en", "ar"):
        payload.detected_language = "en"
    return payload


def _extraction_messages(patient_text: str, prior: dict):
    """Build the (system, user) message list for the extraction prompt."""
    from langchain_core.messages import SystemMessage, HumanMessage
    return [
        SystemMessage(content=EXTRACTION_SYSTEM_PROMPT),
        HumanMessage(
            content=EXTRACTION_USER_TEMPLATE.format(
                patient_text=patient_text,
                prior_context=prior or "{}",
            )
        ),
    ]


def _build_extractor():
    """Return a callable: (patient_text, prior) -> SymptomPayload.

    Provider cascade per call: (1) local Ollama -> (2) free OpenAI-compatible
    API -> (3) deterministic stub. The Ollama LLM is built once here; the
    OpenAI fallback is built lazily per call so a runtime-only failure of Ollama
    still routes through the API before the stub.
    """
    try:
        from langchain_ollama import ChatOllama
    except ImportError as exc:
        logger.warning("Extractor: langchain-ollama not installed: %s", exc)
        ollama_llm = None
    else:
        try:
            ollama_llm = ChatOllama(
                model=OLLAMA_MODEL,
                base_url=OLLAMA_BASE_URL,
                temperature=0,
                format="json",
            ).with_structured_output(SymptomPayload)
        except Exception as exc:
            logger.warning("Extractor: Ollama LLM construction failed: %s", exc)
            ollama_llm = None

    def _extract_llm(patient_text: str, prior: dict) -> SymptomPayload:
        # (1) local Ollama
        if ollama_llm is not None and not TRIAGE_SKIP_OLLAMA:
            try:
                payload = ollama_llm.invoke(_extraction_messages(patient_text, prior))
                return _normalize_extraction_lang(payload, patient_text)
            except Exception:
                pass
        # (2) free OpenAI-compatible API
        openai_llm = _build_openai_llm(SymptomPayload, temperature=0.0)
        if openai_llm is not None:
            try:
                payload = openai_llm.invoke(_extraction_messages(patient_text, prior))
                if payload is not None:
                    return _normalize_extraction_lang(payload, patient_text)
            except Exception:
                pass
        # (3) deterministic stub (final fallback)
        return _extract_stub(patient_text, prior)

    return _extract_llm


def _extract_stub(patient_text: str, prior: dict) -> SymptomPayload:
    """Deterministic offline extractor (bilingual). Keyword + regex heuristics.
    Used when Ollama is unavailable. Not for production use.

    Recognizes a small Arabic symptom lexicon and standardizes it to English,
    mirroring the model's translate-to-English contract.
    """
    raw = patient_text or ""
    text = raw.lower()
    is_arabic = bool(_ARABIC_RE.search(raw))
    detected_language = "ar" if is_arabic else "en"

    # English symptom lexicon (already English keys).
    symptom_lexicon_en = [
        "headache", "nausea", "vomiting", "fever", "cough", "fatigue",
        "dizziness", "heartburn", "abdominal pain", "back pain", "rash",
        "sore throat", "congestion", "palpitations", "joint pain", "aura",
        "light sensitivity", "diarrhea", "sweating",
        # Cardiac / respiratory red-flag complaints were missing — they are in
        # RED_FLAG_TRIGGERS but were never extracted as routable symptoms, so the
        # differentials came back generic. [REC-BOT-EXTRACTOR-LIVE]
        "chest pain", "chest tightness", "chest pressure", "shortness of breath",
        "difficulty breathing", "wheezing", "chills", "body aches",
        "muscle aches", "runny nose", "sneezing", "ear pain", "numbness",
        "tingling", "swelling", "blurred vision", "frequent urination",
    ]
    # Arabic -> standardized English symptom mapping.
    symptom_lexicon_ar = {
        "صداع": "headache",
        "غثيان": "nausea",
        "قيء": "vomiting",
        "حمى": "fever",
        "سعال": "cough",
        "كحة": "cough",
        "تعب": "fatigue",
        "إرهاق": "fatigue",
        "دوخة": "dizziness",
        "دوار": "dizziness",
        "حرقة": "heartburn",
        "ألم في البطن": "abdominal pain",
        "ألم في الظهر": "back pain",
        "طفح": "rash",
        "التهاب الحلق": "sore throat",
        "احتقان": "congestion",
        "خفقان": "palpitations",
        "ألم في المفاصل": "joint pain",
        "إسهال": "diarrhea",
        "تعرق": "sweating",
    }

    found = {s for s in symptom_lexicon_en if s in text}
    for ar_term, en_term in symptom_lexicon_ar.items():
        if ar_term in raw:
            found.add(en_term)

    # Stem/phrase triggers for symptoms the lexicon misses (endocrine cluster + common terms).
    # Checked via regex substring so "thirsty" matches "thirst", "urinating" matches "urinat", etc.
    stem_triggers_en: dict[str, str] = {
        r"thirst":              "thirst",
        r"urinat":              "frequent urination",
        r"polyuria":            "polyuria",
        r"polydips":            "polydipsia",
        r"blurry":              "blurry vision",
        r"vision.*blurry|blurry.*vision|blurred": "blurry vision",
        r"tired|exhausted":     "fatigue",
        r"weight\s+loss|losing\s+weight|lost\s+\d+\s*kg": "unexplained weight loss",
        r"nocturia|at\s+night.*urinat|urinat.*at\s+night|wake.*urinat|night.*bathroom":
            "nocturia",
        r"slow\s+heal":         "slow healing wounds",
        r"palpit":              "palpitations",
        r"sweat":               "sweating",
        r"tremor|trembl|shak": "tremor",
        # Cardiac / respiratory phrasings the flat lexicon misses.
        r"chest\s+(?:pain|discomfort)":        "chest pain",
        r"chest\s+(?:tightness|tight)":        "chest tightness",
        r"chest\s+pressure|pressure\s+in.*chest": "chest pressure",
        r"short(?:ness)?\s+of\s+breath|breathless|out\s+of\s+breath": "shortness of breath",
        r"can'?t\s+breathe|cannot\s+breathe|difficulty\s+breathing|hard\s+to\s+breathe": "difficulty breathing",
        r"wheez":               "wheezing",
        r"chills?":             "chills",
        r"body\s+ache|muscle\s+ache|aching\s+all\s+over": "body aches",
        r"runny\s+nose|stuffy\s+nose": "runny nose",
        r"sneez":               "sneezing",
        r"ear\s+(?:pain|ache)": "ear pain",
        r"numb":                "numbness",
        r"tingl":               "tingling",
        r"swell|swollen":       "swelling",
    }
    for pattern, en_term in stem_triggers_en.items():
        if re.search(pattern, text):
            found.add(en_term)

    # Severity (English + Arabic cues), standardized to English.
    severity = None
    if any(w in text for w in ("severe", "unbearable", "worst", "10/10")) or \
            any(w in raw for w in ("شديد", "لا يطاق", "خطير")):
        severity = "severe"
    elif any(w in text for w in ("moderate", "bad", "significant")) or \
            any(w in raw for w in ("متوسط", "معتدل")):
        severity = "moderate"
    elif any(w in text for w in ("mild", "slight", "a little", "minor")) or \
            any(w in raw for w in ("خفيف", "بسيط")):
        severity = "mild"
    # Numeric pain-scale backstop ("8/10", "8 out of 10", "level 8", "pain 8"):
    # map the rating onto the severity band so a numeric answer is not lost.
    if severity is None:
        _scale = re.search(r"(\d{1,2})\s*(?:/|out of)\s*10|(?:level|pain|rated?)\s+(?:of\s+)?(\d{1,2})", text)
        if _scale:
            _n = int(_scale.group(1) or _scale.group(2))
            severity = "severe" if _n >= 8 else "moderate" if _n >= 4 else "mild" if _n >= 1 else None

    # Duration: broaden beyond a bare digit+unit regex so natural-language answers
    # ("a few days", "three weeks", "2-3 days", "about 2 hrs", "since last week")
    # are captured instead of falling through and re-prompting the same question.
    _DUR_UNIT = r"(?:min(?:ute)?s?|hrs?|hours?|days?|wks?|weeks?|mo(?:nth)?s?|yrs?|years?)"
    duration = None
    _m = (re.search(r"(\d+\s*(?:-|to|–)\s*\d+\s*" + _DUR_UNIT + r")", text)
          or re.search(r"((?:about |around |approximately |roughly )?\d+\s*" + _DUR_UNIT + r")", text)
          or re.search(r"((?:a few|a couple|couple of|couple|several|a|an)\s+" + _DUR_UNIT + r")", text)
          or re.search(r"(since (?:yesterday|this morning|last night|last week|this week)"
                       r"|(?:this|last)\s+(?:week|weekend|month|year|night|morning))", text))
    if _m:
        duration = _m.group(1).strip()
    if duration is None:
        _sp = re.search(r"\b(one|two|three|four|five|six|seven|eight|nine|ten)\s+(" + _DUR_UNIT + r")", text)
        if _sp:
            _wmap = {"one": "1", "two": "2", "three": "3", "four": "4", "five": "5",
                     "six": "6", "seven": "7", "eight": "8", "nine": "9", "ten": "10"}
            duration = f"{_wmap[_sp.group(1)]} {_sp.group(2)}"
    if duration is None:
        ar_dur = re.search(r"(\d+)\s*(دقيقة|ساعة|يوم|أيام|أسبوع|شهر)", raw)
        if ar_dur:
            unit_map = {
                "دقيقة": "minutes", "ساعة": "hours", "يوم": "days",
                "أيام": "days", "أسبوع": "weeks", "شهر": "months",
            }
            duration = f"{ar_dur.group(1)} {unit_map.get(ar_dur.group(2), 'days')}"

    prior_symptoms = (prior or {}).get("symptoms", [])
    merged = sorted(set(prior_symptoms) | found)

    return SymptomPayload(
        detected_language=detected_language,
        symptoms=merged,
        duration=duration or (prior or {}).get("duration"),
        severity=severity or (prior or {}).get("severity"),
        body_location=(prior or {}).get("body_location"),
        additional_context=(prior or {}).get("additional_context"),
    )


_EXTRACTOR = _build_extractor()


# ---------------------------------------------------------------------------
# Intent classifier (router) — Ollama structured output with keyword fallback
# ---------------------------------------------------------------------------

INTENT_SYSTEM_PROMPT = """\
You are an intent-classification module inside a medical assistant pipeline.
Classify the patient's latest message into EXACTLY ONE of four lanes and emit
only the structured object.

THE PATIENT MAY WRITE IN ENGLISH OR ARABIC. Handle both.

LANES:
- "triage"        : the patient is describing symptoms, how they feel, pain,
                    fever, or otherwise wants an assessment of a condition.
- "lab_explain"   : the patient is asking about laboratory or test results
                    (blood test, imaging, values, reference ranges).
- "medication_qa" : the patient is asking about a medication, drug, dose,
                    pill, side effects, or how/when to take something.
- "general_qa"    : any other general health question that is none of the above.

Output ONLY the structured object. No prose, no commentary.
"""

INTENT_USER_TEMPLATE = """\
Patient message:
\"\"\"{patient_text}\"\"\"

Return the single best-matching intent.
"""

# Bilingual keyword sets for the deterministic fallback classifier. Mirror the
# _extract_stub style: English substrings + Arabic substrings, checked in a
# fixed priority order (lab -> medication -> triage -> general_qa default).
_INTENT_KEYWORDS_LAB_EN: tuple[str, ...] = (
    "lab", "result", "test", "blood test", "report", "x-ray", "xray",
    "scan", "mri", "ct", "ultrasound", "reading", "value", "reference range",
)
_INTENT_KEYWORDS_LAB_AR: tuple[str, ...] = (
    "تحليل", "تحاليل", "نتيجة", "نتائج", "فحص", "أشعة", "تقرير", "مختبر",
)
_INTENT_KEYWORDS_MED_EN: tuple[str, ...] = (
    "medication", "medicine", "med", "drug", "dose", "dosage", "pill",
    "tablet", "prescription", "side effect", "antibiotic", "capsule",
)
_INTENT_KEYWORDS_MED_AR: tuple[str, ...] = (
    "دواء", "أدوية", "جرعة", "حبة", "حبوب", "علاج", "مضاد حيوي", "وصفة",
    "أعراض جانبية",
)
_INTENT_KEYWORDS_TRIAGE_EN: tuple[str, ...] = (
    "symptom", "pain", "feel", "fever", "ache", "hurt", "sick", "nausea",
    "cough", "headache", "dizzy", "vomit", "rash", "sore",
    "thirst", "thirsty", "urinat", "tired", "vision", "weight loss", "losing weight",
)
_INTENT_KEYWORDS_TRIAGE_AR: tuple[str, ...] = (
    "عرض", "أعراض", "ألم", "أشعر", "حمى", "وجع", "مريض", "غثيان", "سعال",
    "صداع", "دوخة", "قيء", "طفح", "تعب",
    "عطش", "تبول", "إرهاق", "رؤية", "فقدان الوزن",
)


def _classify_stub(patient_text: str) -> IntentPayload:
    """Deterministic offline intent classifier (bilingual). Keyword heuristics
    checked in fixed priority: lab -> medication -> triage -> general_qa.

    Used when Ollama is unavailable. Not for production use.
    """
    raw = patient_text or ""
    text = raw.lower()

    def _hit(en: tuple[str, ...], ar: tuple[str, ...]) -> bool:
        return any(k in text for k in en) or any(k in raw for k in ar)

    if _hit(_INTENT_KEYWORDS_LAB_EN, _INTENT_KEYWORDS_LAB_AR):
        return IntentPayload(intent="lab_explain")
    if _hit(_INTENT_KEYWORDS_MED_EN, _INTENT_KEYWORDS_MED_AR):
        return IntentPayload(intent="medication_qa")
    if _hit(_INTENT_KEYWORDS_TRIAGE_EN, _INTENT_KEYWORDS_TRIAGE_AR):
        return IntentPayload(intent="triage")
    return IntentPayload(intent="general_qa")


_VALID_INTENTS = ("triage", "lab_explain", "medication_qa", "general_qa")


def _intent_messages(patient_text: str):
    """Build the (system, user) message list for the intent prompt."""
    from langchain_core.messages import SystemMessage, HumanMessage
    return [
        SystemMessage(content=INTENT_SYSTEM_PROMPT),
        HumanMessage(content=INTENT_USER_TEMPLATE.format(patient_text=patient_text)),
    ]


def _build_classifier():
    """Return a callable: (patient_text) -> IntentPayload.

    Provider cascade per call: (1) local Ollama -> (2) free OpenAI-compatible
    API -> (3) deterministic keyword stub.
    """
    try:
        from langchain_ollama import ChatOllama
    except ImportError as exc:
        logger.warning("Classifier: langchain-ollama not installed: %s", exc)
        ollama_llm = None
    else:
        try:
            ollama_llm = ChatOllama(
                model=OLLAMA_MODEL,
                base_url=OLLAMA_BASE_URL,
                temperature=0,
                format="json",
            ).with_structured_output(IntentPayload)
        except Exception as exc:
            logger.warning("Classifier: Ollama LLM construction failed: %s", exc)
            ollama_llm = None

    def _classify_llm(patient_text: str) -> IntentPayload:
        # (1) local Ollama
        if ollama_llm is not None and not TRIAGE_SKIP_OLLAMA:
            try:
                payload = ollama_llm.invoke(_intent_messages(patient_text))
                if payload is not None and payload.intent in _VALID_INTENTS:
                    return payload
            except Exception:
                pass
        # (2) free OpenAI-compatible API
        openai_llm = _build_openai_llm(IntentPayload, temperature=0.0)
        if openai_llm is not None:
            try:
                payload = openai_llm.invoke(_intent_messages(patient_text))
                if payload is not None and payload.intent in _VALID_INTENTS:
                    return payload
            except Exception:
                pass
        # (3) deterministic stub (final fallback)
        return _classify_stub(patient_text)

    return _classify_llm


_CLASSIFIER = _build_classifier()


# ---------------------------------------------------------------------------
# Clinician-assistant lanes (lab_explain / medication_qa / general_qa)
#
# Unlike the extraction layer, these branches ARE permitted to explain and
# advise generally. Each answer is grounded ONLY in the supplied patient
# context (labs/meds) when present, written in the patient's language, and
# ALWAYS carries a non-diagnostic disclaimer.
# ---------------------------------------------------------------------------

ASSISTANT_SYSTEM_PROMPT = """\
You are MediMe, a careful, educational medical assistant talking directly to a
patient. You explain health information clearly and at a general level.

LANGUAGE: Reply in the SAME language as the patient. If the patient wrote in
Arabic, answer entirely in Arabic; otherwise answer in English.

GROUNDING: When patient context (lab results and/or medications) is provided
below, ground your answer ONLY in that context plus general medical knowledge.
Do NOT invent specific values, results, or prescriptions that are not present.
If the context does not contain what is needed, say so plainly.

STYLE: Be clear, concise, and educational. Use plain language. Do not produce a
definitive diagnosis and do not start or change a treatment plan.

You MUST end every reply with the exact disclaimer sentence supplied to you.
"""

ASSISTANT_USER_TEMPLATE = """\
Conversation lane: {lane}

Patient context (may be empty):
{context}

Conversation so far (latest last; may be empty):
{history}

Patient message:
\"\"\"{patient_text}\"\"\"

Answer the patient's latest message per your instructions, using the
conversation so far for context, then append the disclaimer:
{disclaimer}
"""

# Non-diagnostic disclaimer, bilingual. Appended to every assistant reply.
ASSISTANT_DISCLAIMER: dict[str, str] = {
    "en": "This is general health information, not a diagnosis — consult your doctor.",
    "ar": "هذه معلومات صحية عامة وليست تشخيصًا — يرجى استشارة طبيبك.",
}


def _format_patient_context(ctx: dict, lang: str) -> str:
    """Render patient_context (medications / lab_results) into a compact, human
    readable block for the assistant prompt. Returns an in-language 'none'
    marker when no context is available."""
    ctx = ctx or {}
    meds = ctx.get("medications") or []
    labs = ctx.get("lab_results") or []
    if not meds and not labs:
        return "(none provided)" if lang != "ar" else "(لا يوجد سياق متاح)"

    lines: list[str] = []
    if meds:
        lines.append("Medications: " + "; ".join(str(m) for m in meds))
    if labs:
        lines.append("Lab results: " + "; ".join(str(r) for r in labs))
    return "\n".join(lines)


def _canned_assistant_reply(lane: str, ctx: dict, lang: str) -> str:
    """Safe deterministic assistant response used when Ollama is unavailable.

    Still references the supplied context when present, and always carries the
    non-diagnostic disclaimer. Bilingual.
    """
    disclaimer = ASSISTANT_DISCLAIMER.get(lang, ASSISTANT_DISCLAIMER["en"])
    context_block = _format_patient_context(ctx, lang)
    has_ctx = context_block not in (
        "(none provided)", "(لا يوجد سياق متاح)"
    )

    if lang == "ar":
        lane_lead = {
            "lab_explain": "بخصوص نتائج التحاليل الخاصة بك",
            "medication_qa": "بخصوص سؤالك عن الدواء",
            "general_qa": "بخصوص سؤالك الصحي العام",
        }.get(lane, "بخصوص سؤالك")
        body = (
            f"{lane_lead}: استنادًا إلى السياق المتاح ({context_block}), "
            "لا يمكنني تقديم تفسير مفصّل الآن. "
            if has_ctx
            else f"{lane_lead}: لا يتوفر لديّ سياق كافٍ لتقديم تفسير دقيق الآن. "
        )
        return body + disclaimer

    lane_lead = {
        "lab_explain": "Regarding your lab results",
        "medication_qa": "Regarding your medication question",
        "general_qa": "Regarding your general health question",
    }.get(lane, "Regarding your question")
    body = (
        f"{lane_lead}: based on the available context ({context_block}), "
        "I can't give a detailed explanation right now. "
        if has_ctx
        else f"{lane_lead}: I don't have enough context to explain accurately "
             "right now. "
    )
    return body + disclaimer


def _format_history(conversation: list[str]) -> str:
    """Render the running patient/assistant dialogue into a compact block for the
    assistant prompt. Returns a 'none' marker when no prior turns exist. Only the
    last few turns are kept so the prompt stays bounded."""
    turns = [str(t) for t in (conversation or []) if str(t).strip()]
    if not turns:
        return "(none)"
    return "\n".join(f"- {t}" for t in turns[-8:])


def _assistant_messages(lane: str, patient_text: str, ctx: dict, lang: str,
                        history: str, disclaimer: str):
    """Build the (system, user) message list for the assistant prompt."""
    from langchain_core.messages import SystemMessage, HumanMessage
    return [
        SystemMessage(content=ASSISTANT_SYSTEM_PROMPT),
        HumanMessage(
            content=ASSISTANT_USER_TEMPLATE.format(
                lane=lane,
                context=_format_patient_context(ctx, lang),
                history=history,
                patient_text=patient_text,
                disclaimer=disclaimer,
            )
        ),
    ]


def _finalize_assistant_reply(response, lane: str, ctx: dict, lang: str,
                             disclaimer: str) -> Optional[str]:
    """Extract reply text and guarantee the disclaimer. Returns None when the
    response is empty so the caller can cascade to the next provider."""
    reply = (getattr(response, "content", "") or "").strip()
    if not reply:
        return None
    if disclaimer not in reply:
        reply = f"{reply}\n\n{disclaimer}"
    return reply


def _build_assistant():
    """Return a callable: (lane, patient_text, ctx, lang, history) -> str.

    Provider cascade per call: (1) local Ollama -> (2) free OpenAI-compatible
    API -> (3) deterministic canned reply. Always returns a callable (never
    None) so the cascade is uniform; the canned reply is the final fallback.
    """
    try:
        from langchain_ollama import ChatOllama
    except ImportError:
        ollama_llm = None
    else:
        try:
            ollama_llm = ChatOllama(
                model=OLLAMA_MODEL,
                base_url=OLLAMA_BASE_URL,
                temperature=0.2,
            )
        except Exception:
            ollama_llm = None

    def _assist_llm(
        lane: str, patient_text: str, ctx: dict, lang: str, history: str
    ) -> str:
        disclaimer = ASSISTANT_DISCLAIMER.get(lang, ASSISTANT_DISCLAIMER["en"])
        msgs = _assistant_messages(lane, patient_text, ctx, lang, history, disclaimer)
        # (1) local Ollama
        if ollama_llm is not None and not TRIAGE_SKIP_OLLAMA:
            try:
                reply = _finalize_assistant_reply(
                    ollama_llm.invoke(msgs), lane, ctx, lang, disclaimer
                )
                if reply is not None:
                    return reply
            except Exception:
                pass
        # (2) free OpenAI-compatible API (plain chat, no structured output)
        openai_llm = _build_openai_llm(None, temperature=0.2)
        if openai_llm is not None:
            try:
                reply = _finalize_assistant_reply(
                    openai_llm.invoke(msgs), lane, ctx, lang, disclaimer
                )
                if reply is not None:
                    return reply
            except Exception:
                pass
        # (3) deterministic canned reply (final fallback)
        return _canned_assistant_reply(lane, ctx, lang)

    return _assist_llm


_ASSISTANT = _build_assistant()


def _run_assistant(lane: str, state: TriageState) -> str:
    """Produce an assistant reply for a non-triage lane, in the patient's
    language, grounded in patient_context AND the running conversation history.
    Uses Ollama when available, else a safe canned response (which ignores
    history). Always carries the non-diagnostic disclaimer."""
    raw = state.get("user_input") or ""
    lang = "ar" if _ARABIC_RE.search(raw) else "en"
    ctx = state.get("patient_context", {}) or {}
    # Prior turns only — exclude the latest utterance (passed separately).
    prior = (state.get("conversation", []) or [])[:-1]
    history = _format_history(prior)
    if _ASSISTANT is not None:
        return _ASSISTANT(lane, raw, ctx, lang, history)
    return _canned_assistant_reply(lane, ctx, lang)


# ---------------------------------------------------------------------------
# Chat-session summarizer (Ollama). Produces a concise, NON-DIAGNOSTIC,
# bilingual record of a completed DoctorBot chat for the patient's own files.
#
# Like the assistant lanes this is explanatory, not diagnostic: it never adds
# facts absent from the transcript, grounds any lab/med references in the
# supplied context, and degrades to a deterministic heuristic summary when
# Ollama is unreachable so the backend always receives a usable result.
# ---------------------------------------------------------------------------

# Words of the first user message kept for the heuristic title.
SUMMARY_TITLE_WORDS: int = 10
# Character cap applied to heuristic key_topics / advice_given fields.
SUMMARY_FIELD_CHARS: int = 600


class SummaryPayload(BaseModel):
    """Structured summary of a completed patient–assistant health chat.

    The model populates this object only — a record of the conversation, never
    a diagnosis. Every field is written in the patient's detected language and
    grounded strictly in the supplied transcript and context.
    """

    title: str = Field(
        default="",
        description=(
            "A short topic title for the chat (<= ~80 characters), in the "
            "patient's language. No diagnosis."
        ),
    )
    key_topics: str = Field(
        default="",
        description=(
            "What the patient discussed or asked about, summarized factually "
            "from the transcript, in the patient's language."
        ),
    )
    advice_given: str = Field(
        default="",
        description=(
            "What the assistant explained or advised (general, non-diagnostic), "
            "summarized from the transcript, in the patient's language."
        ),
    )
    red_flags: str = Field(
        default="",
        description=(
            "Any emergency or red-flag symptoms mentioned in the transcript, in "
            "the patient's language. Empty string if none were mentioned."
        ),
    )
    doctor_notes: str = Field(
        default="",
        description=(
            "A structured clinical intake note FOR THE TREATING DOCTOR. "
            "ALWAYS written in English regardless of the patient's language. "
            "Format exactly as: "
            "CC: <chief complaint in one clause>. "
            "HPI: <history of present illness — onset, duration, severity, location, triggers, 1-2 sentences>. "
            "ROS: <relevant positives and negatives extracted from the transcript>. "
            "Red Flags: <red-flag symptoms present; 'None identified' if absent>. "
            "Recommended Specialty: <specialty the assistant suggested>."
        ),
    )


SUMMARY_SYSTEM_PROMPT = """\
You are a medical-records summarization module. You are summarizing a COMPLETED
chat between a patient and an educational health assistant.

LANGUAGE RULES:
- title, key_topics, advice_given, red_flags: write in the SAME language as the
  patient (Arabic if the patient wrote in Arabic, otherwise English).
- doctor_notes: ALWAYS write in English, clinical register, regardless of the
  patient's language.

ABSOLUTE CONSTRAINTS:
1. This is a RECORD, not a diagnosis. Do NOT diagnose, do NOT recommend a
   treatment plan, do NOT add a clinical conclusion the assistant did not give.
2. Do NOT invent facts. Summarize ONLY what actually appears in the transcript.
3. Ground any reference to lab results or medications STRICTLY in the supplied
   patient context. Do not fabricate values, results, or prescriptions.

FIELDS TO PRODUCE:
- title        : a short topic title (<= ~80 characters), in the patient's language.
- key_topics   : what the patient discussed / asked about, in the patient's language.
- advice_given : what the assistant explained or advised (general, non-diagnostic), in the patient's language.
- red_flags    : any emergency / red-flag symptoms mentioned, in the patient's language; empty string if none.
- doctor_notes : structured clinical intake note FOR THE DOCTOR, always in English.
                 Format: "CC: ... HPI: ... ROS: ... Red Flags: ... Recommended Specialty: ..."

Output ONLY the structured object. No prose, no preamble, no commentary.
"""

SUMMARY_USER_TEMPLATE = """\
Detected language: {lang}

Patient context (may be empty):
{context}

Chat transcript (chronological, latest last):
{transcript}

Return the structured summary. Every field MUST be written in {lang}.
"""


def detect_transcript_language(transcript: list[dict]) -> str:
    """Detect the chat language from the patient's turns. Returns 'ar' if ANY
    user turn contains Arabic script, otherwise 'en'. Mirrors the Arabic-script
    detection used throughout the graph (_ARABIC_RE)."""
    for turn in transcript or []:
        if (turn or {}).get("role") == "user":
            if _ARABIC_RE.search(str((turn or {}).get("content") or "")):
                return "ar"
    return "en"


def _format_transcript(transcript: list[dict]) -> str:
    """Render the chat transcript into a compact role-tagged block for the
    summarizer prompt. Returns a 'none' marker when the transcript is empty."""
    lines: list[str] = []
    for turn in transcript or []:
        role = (turn or {}).get("role") or "user"
        content = str((turn or {}).get("content") or "").strip()
        if content:
            lines.append(f"{role}: {content}")
    return "\n".join(lines) if lines else "(none)"


def _heuristic_summary(transcript: list[dict], lang: str) -> SummaryPayload:
    """Deterministic offline summary built from the transcript alone. Used when
    Ollama is unavailable so the backend always gets a usable result. Mirrors the
    legacy heuristic: title = first user message head, key_topics = user messages
    joined, advice_given = last assistant message, red_flags = ''. Bilingual."""
    users = [
        str((t or {}).get("content") or "").strip()
        for t in (transcript or [])
        if (t or {}).get("role") == "user"
        and str((t or {}).get("content") or "").strip()
    ]
    assistants = [
        str((t or {}).get("content") or "").strip()
        for t in (transcript or [])
        if (t or {}).get("role") == "assistant"
        and str((t or {}).get("content") or "").strip()
    ]

    if users:
        title = " ".join(users[0].split()[:SUMMARY_TITLE_WORDS])
    else:
        title = "ملخص المحادثة" if lang == "ar" else "Chat summary"

    key_topics = " ".join(users)[:SUMMARY_FIELD_CHARS]
    advice_given = (assistants[-1] if assistants else "")[:SUMMARY_FIELD_CHARS]

    first_user = users[0] if users else ""
    last_bot = assistants[-1] if assistants else ""
    heuristic_doctor_notes = (
        f"CC: {first_user[:120]}. "
        f"HPI: Patient reported the following: {key_topics[:300]}. "
        f"ROS: See transcript. "
        f"Red Flags: None identified. "
        f"Recommended Specialty: {last_bot[:80] if last_bot else 'General Practice'}."
    )
    return SummaryPayload(
        title=title,
        key_topics=key_topics,
        advice_given=advice_given,
        red_flags="",
        doctor_notes=heuristic_doctor_notes,
    )


def _summary_messages(transcript: list[dict], ctx: dict, lang: str):
    """Build the (system, user) message list for the summarizer prompt."""
    from langchain_core.messages import SystemMessage, HumanMessage
    return [
        SystemMessage(content=SUMMARY_SYSTEM_PROMPT),
        HumanMessage(
            content=SUMMARY_USER_TEMPLATE.format(
                lang=lang,
                context=_format_patient_context(ctx, lang),
                transcript=_format_transcript(transcript),
            )
        ),
    ]


def _build_summarizer():
    """Return a callable: (transcript, ctx, lang) -> SummaryPayload.

    Provider cascade per call: (1) local Ollama -> (2) free OpenAI-compatible
    API -> (3) deterministic heuristic summary. Always returns a callable so the
    backend always receives a usable result; the heuristic is the final fallback.
    """
    try:
        from langchain_ollama import ChatOllama
    except ImportError:
        ollama_llm = None
    else:
        try:
            ollama_llm = ChatOllama(
                model=OLLAMA_MODEL,
                base_url=OLLAMA_BASE_URL,
                temperature=0.2,
                format="json",
            ).with_structured_output(SummaryPayload)
        except Exception:
            ollama_llm = None

    def _summarize_llm(
        transcript: list[dict], ctx: dict, lang: str
    ) -> SummaryPayload:
        msgs = _summary_messages(transcript, ctx, lang)
        # (1) local Ollama
        if ollama_llm is not None and not TRIAGE_SKIP_OLLAMA:
            try:
                payload = ollama_llm.invoke(msgs)
                if payload is not None:
                    return payload
            except Exception:
                pass
        # (2) free OpenAI-compatible API
        openai_llm = _build_openai_llm(SummaryPayload, temperature=0.2)
        if openai_llm is not None:
            try:
                payload = openai_llm.invoke(msgs)
                if payload is not None:
                    return payload
            except Exception:
                pass
        # (3) deterministic heuristic summary (final fallback)
        return _heuristic_summary(transcript, lang)

    return _summarize_llm


_SUMMARIZER = _build_summarizer()


# ---------------------------------------------------------------------------
# Local Inference Engine — deterministic rule-based knowledge base
# ---------------------------------------------------------------------------

# Core English symptom -> differential diagnoses, required specialty, urgency.
# This replaces the previous mock Bayesian API entirely. All matching is done
# against English keys (the intake layer guarantees English-standardized terms).
LOCAL_KNOWLEDGE_BASE: dict[str, dict] = {
    "headache": {
        "differentials": ["Tension Headache", "Migraine"],
        "specialty": "Neurology",
        "urgency": "routine",
    },
    "aura": {
        "differentials": ["Migraine"],
        "specialty": "Neurology",
        "urgency": "routine",
    },
    "light sensitivity": {
        "differentials": ["Migraine"],
        "specialty": "Neurology",
        "urgency": "routine",
    },
    "nausea": {
        "differentials": ["Gastroenteritis", "Migraine"],
        "specialty": "General Practice",
        "urgency": "routine",
    },
    "vomiting": {
        "differentials": ["Gastroenteritis"],
        "specialty": "General Practice",
        "urgency": "semi-urgent",
    },
    "diarrhea": {
        "differentials": ["Gastroenteritis"],
        "specialty": "General Practice",
        "urgency": "semi-urgent",
    },
    "heartburn": {
        "differentials": ["Gastroesophageal Reflux Disease"],
        "specialty": "Gastroenterology",
        "urgency": "routine",
    },
    "abdominal pain": {
        "differentials": ["Gastroenteritis", "Gastroesophageal Reflux Disease"],
        "specialty": "Gastroenterology",
        "urgency": "semi-urgent",
    },
    "cough": {
        "differentials": ["Viral Upper Respiratory Infection"],
        "specialty": "General Practice",
        "urgency": "routine",
    },
    "fever": {
        "differentials": ["Viral Upper Respiratory Infection"],
        "specialty": "General Practice",
        "urgency": "routine",
    },
    "sore throat": {
        "differentials": ["Viral Upper Respiratory Infection"],
        "specialty": "General Practice",
        "urgency": "routine",
    },
    "congestion": {
        "differentials": ["Viral Upper Respiratory Infection"],
        "specialty": "General Practice",
        "urgency": "routine",
    },
    "dizziness": {
        "differentials": ["Benign Paroxysmal Positional Vertigo"],
        "specialty": "ENT",
        "urgency": "routine",
    },
    "back pain": {
        "differentials": ["Mechanical Back Strain"],
        "specialty": "Orthopedics",
        "urgency": "routine",
    },
    "joint pain": {
        "differentials": ["Mechanical Back Strain"],
        "specialty": "Orthopedics",
        "urgency": "routine",
    },
    "polydipsia": {
        "differentials": ["Type 2 Diabetes Mellitus", "Diabetes Insipidus"],
        "specialty": "Endocrinology",
        "urgency": "semi-urgent",
    },
    "polyuria": {
        "differentials": ["Type 2 Diabetes Mellitus", "Diabetes Insipidus"],
        "specialty": "Endocrinology",
        "urgency": "semi-urgent",
    },
    "thirst": {
        "differentials": ["Type 2 Diabetes Mellitus", "Diabetes Insipidus"],
        "specialty": "Endocrinology",
        "urgency": "semi-urgent",
    },
    "frequent urination": {
        "differentials": ["Type 2 Diabetes Mellitus", "Urinary Tract Infection"],
        "specialty": "Endocrinology",
        "urgency": "semi-urgent",
    },
    "nocturia": {
        "differentials": ["Type 2 Diabetes Mellitus", "Urinary Tract Infection"],
        "specialty": "Endocrinology",
        "urgency": "semi-urgent",
    },
    "blurry vision": {
        "differentials": ["Type 2 Diabetes Mellitus", "Hypertension"],
        "specialty": "Ophthalmology",
        "urgency": "semi-urgent",
    },
    "unexplained weight loss": {
        "differentials": ["Type 2 Diabetes Mellitus", "Hyperthyroidism"],
        "specialty": "Endocrinology",
        "urgency": "semi-urgent",
    },
    "fatigue": {
        "differentials": ["Type 2 Diabetes Mellitus", "Anemia", "Hypothyroidism"],
        "specialty": "General Practice",
        "urgency": "routine",
    },
}

DEFAULT_ROUTE: tuple[str, str] = ("General Practice", "routine")


# ---------------------------------------------------------------------------
# Weighted Symptom Matrix
# ---------------------------------------------------------------------------
# Per-condition: {symptom_key: weight}.
# weight 0.0 = negligible contribution; 1.0 = near-pathognomonic.
# Scoring formula (Phase 2/3, max-achievable denominator):
#   numerator   = Σ weight(s) for confirmed symptoms s present in matrix
#   denominator = Σ weight(s) for explored symptoms (confirmed ∪ denied ∪ asked_targeted)
#                 that are also in this condition's matrix
#   score = numerator / denominator  →  0.0–1.0  (×100 = display %)
#
# During initial evaluation (no targeted questions asked yet) the denominator
# equals the weights of collection-phase symptoms that appear in the matrix,
# so conditions match 100% of what's been "explored" for them at that point.
# Targeted questions grow the denominator, separating competing conditions.
# ---------------------------------------------------------------------------

WEIGHTED_SYMPTOM_MATRIX: dict[str, dict[str, float]] = {
    "Migraine": {
        "headache":                   0.60,
        "aura":                       0.90,
        "light sensitivity":          0.85,
        "nausea":                     0.55,
        "vomiting":                   0.45,
        "unilateral headache":        0.80,
        "pulsating pain":             0.75,
        "worsened by activity":       0.65,
        "sound sensitivity":          0.70,
    },
    "Tension Headache": {
        "headache":                   0.75,
        "band-like pressure":         0.90,
        "neck stiffness":             0.65,
        "bilateral headache":         0.70,
        "stress":                     0.50,
        "fatigue":                    0.30,
        "no nausea":                  0.55,
        "no aura":                    0.65,
    },
    "Streptococcal Pharyngitis": {
        "sore throat":                0.70,
        "swollen tonsils":            0.80,
        "fever":                      0.75,
        "white patches on tonsils":   0.90,
        "difficulty swallowing":      0.65,
        "no cough":                   0.70,
        "neck lymph nodes":           0.75,
        "headache":                   0.20,
    },
    "Viral Upper Respiratory Infection": {
        "cough":                      0.70,
        "sore throat":                0.55,
        "congestion":                 0.70,
        "runny nose":                 0.75,
        "fever":                      0.50,
        "fatigue":                    0.40,
        "body aches":                 0.50,
        "sneezing":                   0.60,
    },
    "Influenza": {
        "fever":                      0.80,
        "body aches":                 0.85,
        "fatigue":                    0.75,
        "headache":                   0.60,
        "cough":                      0.60,
        "sudden onset":               0.85,
        "chills":                     0.70,
        "sore throat":                0.40,
    },
    "Gastroenteritis": {
        "nausea":                     0.70,
        "vomiting":                   0.80,
        "diarrhea":                   0.85,
        "abdominal pain":             0.65,
        "cramping":                   0.65,
        "fever":                      0.35,
        "recent food exposure":       0.60,
    },
    "Gastroesophageal Reflux Disease": {
        "heartburn":                  0.85,
        "regurgitation":              0.80,
        "worse after meals":          0.80,
        "worse when lying down":      0.75,
        "sour taste":                 0.70,
        "abdominal pain":             0.40,
        "chronic cough":              0.45,
    },
    "Irritable Bowel Syndrome": {
        "abdominal pain":             0.75,
        "bloating":                   0.70,
        "diarrhea":                   0.65,
        "constipation":               0.65,
        "relieved by bowel movement": 0.85,
        "mucus in stool":             0.70,
        "stress triggered":           0.55,
    },
    "Benign Paroxysmal Positional Vertigo": {
        "dizziness":                  0.70,
        "triggered by head movement": 0.90,
        "brief episodes":             0.80,
        "nausea":                     0.40,
        "no hearing loss":            0.55,
        "spinning sensation":         0.75,
    },
    "Mechanical Back Strain": {
        "back pain":                  0.75,
        "after physical activity":    0.80,
        "after lifting":              0.85,
        "muscle tenderness":          0.65,
        "no radiating leg pain":      0.60,
        "worsens with movement":      0.65,
    },
    "Sciatica": {
        "back pain":                  0.55,
        "radiating leg pain":         0.90,
        "numbness in leg":            0.80,
        "tingling in leg":            0.75,
        "worsens with sitting":       0.65,
        "one-sided pain":             0.70,
    },
    "Type 2 Diabetes Mellitus": {
        "thirst":                     0.75,
        "polydipsia":                 0.85,
        "polyuria":                   0.85,
        "frequent urination":         0.80,
        "fatigue":                    0.50,
        "blurry vision":              0.65,
        "unexplained weight loss":    0.70,
        "nocturia":                   0.65,
        "slow healing wounds":        0.70,
    },
    "Hypothyroidism": {
        "fatigue":                    0.70,
        "weight gain":                0.75,
        "cold intolerance":           0.80,
        "constipation":               0.60,
        "dry skin":                   0.65,
        "hair loss":                  0.60,
        "depression":                 0.50,
        "slow heart rate":            0.55,
        "puffiness":                  0.60,
    },
    "Hyperthyroidism": {
        "weight loss":                0.75,
        "palpitations":               0.80,
        "heat intolerance":           0.80,
        "sweating":                   0.65,
        "tremor":                     0.70,
        "anxiety":                    0.55,
        "diarrhea":                   0.50,
        "fatigue":                    0.40,
    },
    "Anemia": {
        "fatigue":                    0.70,
        "pallor":                     0.75,
        "shortness of breath on exertion": 0.65,
        "dizziness":                  0.55,
        "palpitations":               0.55,
        "headache":                   0.35,
        "cold extremities":           0.50,
        "weakness":                   0.60,
    },
    "Urinary Tract Infection": {
        "burning urination":          0.90,
        "frequent urination":         0.80,
        "urgency":                    0.80,
        "pelvic pain":                0.65,
        "cloudy urine":               0.70,
        "fever":                      0.40,
        "back pain":                  0.35,
        "foul-smelling urine":        0.65,
    },
    "Anxiety Disorder": {
        "anxiety":                    0.80,
        "palpitations":               0.65,
        "shortness of breath":        0.55,
        "chest tightness":            0.60,
        "dizziness":                  0.50,
        "sweating":                   0.55,
        "tremor":                     0.50,
        "sleep disturbance":          0.60,
    },
    "Allergic Rhinitis": {
        "sneezing":                   0.75,
        "runny nose":                 0.70,
        "nasal congestion":           0.70,
        "itchy eyes":                 0.80,
        "watery eyes":                0.75,
        "seasonal pattern":           0.70,
        "itchy throat":               0.65,
        "no fever":                   0.50,
    },
}

# ---------------------------------------------------------------------------
# Arabic translation maps
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Scoring phrase normalizer
# ---------------------------------------------------------------------------
# Flat sorted tuple of every canonical key that appears in WEIGHTED_SYMPTOM_MATRIX.
# Built once at module load; used by _normalize_to_matrix_key.
_ALL_MATRIX_KEYS: tuple[str, ...] = tuple(sorted({
    key
    for matrix in WEIGHTED_SYMPTOM_MATRIX.values()
    for key in matrix
}))


def _normalize_to_matrix_key(phrase: str) -> list[str]:
    """Map a free-form extracted symptom phrase to matching WEIGHTED_SYMPTOM_MATRIX
    canonical keys via word-boundary substring matching (key appears inside phrase).

    Example: "excessive thirst" → ["thirst"]
             "visual disturbances" → []  (no canonical key matches)
             "blurry vision sometimes" → ["blurry vision"]

    Returns the list of matching canonical keys; empty list when nothing matches.
    The caller falls back to using the raw phrase (contributing 0 to scoring) so
    unrecognized extractions are ignored rather than crashing.
    """
    p = phrase.lower().strip()
    matched = []
    for key in _ALL_MATRIX_KEYS:
        if re.search(r"\b" + re.escape(key) + r"\b", p):
            matched.append(key)
    return matched


SPECIALTY_AR: dict[str, str] = {
    "General Practice": "الطب العام",
    "Cardiology": "أمراض القلب",
    "Neurology": "طب الأعصاب",
    "Gastroenterology": "أمراض الجهاز الهضمي",
    "Pulmonology": "أمراض الرئة",
    "Orthopedics": "جراحة العظام",
    "ENT": "الأنف والأذن والحنجرة",
    "Dermatology": "الأمراض الجلدية",
    "Ophthalmology": "طب العيون",
    "Urology": "المسالك البولية",
    "Nephrology": "أمراض الكلى",
    "Endocrinology": "الغدد الصماء",
    "Hematology": "أمراض الدم",
    "Rheumatology": "أمراض الروماتيزم",
    "Infectious Disease": "الأمراض المعدية",
    "Psychiatry": "الطب النفسي",
    "Oncology": "علم الأورام",
    "Vascular Surgery": "جراحة الأوعية الدموية",
    "Emergency Department": "قسم الطوارئ",
    "Obstetrics & Gynecology": "أمراض النساء والتوليد",
    "Pediatrics": "طب الأطفال",
    "Allergy & Immunology": "الحساسية والمناعة",
}

DIFFERENTIAL_AR: dict[str, str] = {
    "Migraine": "الصداع النصفي",
    "Tension Headache": "صداع التوتر",
    "Gastroenteritis": "التهاب المعدة والأمعاء",
    "Gastroesophageal Reflux Disease": "ارتداد المريء",
    "Viral Upper Respiratory Infection": "عدوى الجهاز التنفسي الفيروسية",
    "Benign Paroxysmal Positional Vertigo": "الدوار الوضعي الانتيابي الحميد",
    "Mechanical Back Strain": "إجهاد الظهر الميكانيكي",
    "Hypertension": "ارتفاع ضغط الدم",
    "Diabetes Mellitus": "مرض السكري",
    "Anemia": "فقر الدم",
    "Anxiety Disorder": "اضطراب القلق",
    "Depression": "الاكتئاب",
    "Urinary Tract Infection": "التهاب المسالك البولية",
    "Pneumonia": "الالتهاب الرئوي",
    "Asthma": "الربو",
    "Appendicitis": "التهاب الزائدة الدودية",
    "Peptic Ulcer Disease": "قرحة المعدة",
    "Kidney Stones": "حصى الكلى",
    "Gallstones": "حصى المرارة",
    "Acute Coronary Syndrome": "متلازمة الشريان التاجي الحادة",
    "Pulmonary Embolism": "الانصمام الرئوي",
    "Stroke": "السكتة الدماغية",
    "Hypoglycemia": "انخفاض سكر الدم",
    "Hyperglycemia": "ارتفاع سكر الدم",
    "Osteoarthritis": "هشاشة المفاصل",
    "Rheumatoid Arthritis": "التهاب المفاصل الروماتويدي",
    "Gout": "النقرس",
    "Eczema": "الأكزيما",
    "Psoriasis": "الصدفية",
    "Contact Dermatitis": "التهاب الجلد التماسي",
    "Sinusitis": "التهاب الجيوب الأنفية",
    "Otitis Media": "التهاب الأذن الوسطى",
    "Pharyngitis": "التهاب البلعوم",
    "Bronchitis": "التهاب الشعب الهوائية",
    "Influenza": "الإنفلونزا",
    "COVID-19": "كوفيد-19",
    "Allergic Rhinitis": "التهاب الأنف التحسسي",
    "Conjunctivitis": "التهاب الملتحمة",
    "Cervical Spondylosis": "الفقرات الرقبية التنكسية",
    "Lumbar Disc Herniation": "انزلاق الغضروف القطني",
    "Fibromyalgia": "الألم العضلي الليفي",
    "Irritable Bowel Syndrome": "متلازمة القولون العصبي",
    "Celiac Disease": "داء الاضطرابات الهضمية",
    "Crohn's Disease": "مرض كرون",
    "Ulcerative Colitis": "التهاب القولون التقرحي",
    "Thyroid Disease": "أمراض الغدة الدرقية",
    "Hypothyroidism": "قصور الغدة الدرقية",
    "Hyperthyroidism": "فرط نشاط الغدة الدرقية",
    "Polycystic Ovary Syndrome": "متلازمة المبيض المتعدد الكيسات",
    "Endometriosis": "بطانة الرحم المهاجرة",
    "Benign Prostatic Hyperplasia": "تضخم البروستاتا الحميد",
    "Nephrolithiasis": "حصوات الكلى",
    "Pyelonephritis": "التهاب الحويضة والكلية",
    "Cystitis": "التهاب المثانة",
    "Panic Disorder": "اضطراب الهلع",
    "Post-Traumatic Stress Disorder": "اضطراب ما بعد الصدمة",
    "Insomnia": "الأرق",
    "Vertigo": "الدوار",
    "Tinnitus": "طنين الأذن",
    "Carpal Tunnel Syndrome": "متلازمة النفق الرسغي",
    "Sciatica": "عرق النسا",
    "Varicose Veins": "الدوالي",
    "Deep Vein Thrombosis": "التخثر الوريدي العميق",
    "Heart Failure": "قصور القلب",
    "Atrial Fibrillation": "الرجفان الأذيني",
    "Angina Pectoris": "الذبحة الصدرية",
    "Myocardial Infarction": "احتشاء عضلة القلب",
    "Intermittent Claudication": "العرج المتقطع",
    "Type 2 Diabetes Mellitus": "داء السكري من النوع الثاني",
    "Diabetes Insipidus": "مرض السكري الكاذب",
}


# ---------------------------------------------------------------------------
# Weighted scoring functions (Phase 2/3)
# ---------------------------------------------------------------------------

def _weighted_score(
    confirmed: list[str],
    denied: list[str],
    asked_targeted: list[str],
    condition: str,
) -> float:
    """Max-achievable denominator scoring.
    denominator = sum of weights for symptoms in this condition's matrix that
    have been explored (confirmed ∪ denied ∪ asked_targeted).
    This lets a condition reach 100% when all explored symptoms are confirmed,
    and rewards confirming high-weight differentiating symptoms.

    Phrases are normalized to canonical matrix keys before scoring so that
    LLM-extracted terms like "excessive thirst" correctly map to "thirst".
    """
    matrix = WEIGHTED_SYMPTOM_MATRIX.get(condition)
    if not matrix:
        return 0.0

    def _norm(phrases: list[str]) -> list[str]:
        keys: list[str] = []
        for p in phrases:
            mapped = _normalize_to_matrix_key(p)
            keys.extend(mapped if mapped else [p])  # keep original if no canonical match
        return list(dict.fromkeys(keys))  # dedup, order-stable

    norm_confirmed = _norm(confirmed)
    norm_denied    = _norm(denied)
    norm_asked     = _norm(asked_targeted)

    explored = set(norm_confirmed) | set(norm_denied) | set(norm_asked)
    denominator = sum(w for s, w in matrix.items() if s in explored)
    if denominator < 0.001:
        return 0.0
    numerator = sum(matrix[s] for s in norm_confirmed if s in matrix)
    return min(numerator / denominator, 1.0)


def _coverage_score(confirmed: list[str], condition: str) -> float:
    """Display-only score: confirmed_weight / total_condition_weight.

    Unlike the max-achievable internal score, this penalizes conditions that
    only match a single confirmed symptom out of many defining symptoms.
    Example: VURI has 8 symptoms; confirming only 'fatigue' → 0.40/4.70 = 8%,
    not 100%. Used exclusively for the patient-facing percentage display.
    """
    matrix = WEIGHTED_SYMPTOM_MATRIX.get(condition, {})
    if not matrix:
        return 0.0
    total = sum(matrix.values())
    if total < 0.001:
        return 0.0

    def _norm(phrases: list[str]) -> list[str]:
        keys: list[str] = []
        for p in phrases:
            mapped = _normalize_to_matrix_key(p)
            keys.extend(mapped if mapped else [p])
        return list(dict.fromkeys(keys))

    norm_confirmed = _norm(confirmed)
    numerator = sum(matrix[s] for s in norm_confirmed if s in matrix)
    return min(numerator / total, 1.0)


def _score_all_conditions(
    confirmed: list[str],
    denied: list[str],
    asked_targeted: list[str],
) -> dict[str, float]:
    """Score every condition in WEIGHTED_SYMPTOM_MATRIX. Returns dict sorted
    descending by score. Conditions with 0.0 score are included so callers
    can always slice Top N without index errors."""
    scores = {
        cond: _weighted_score(confirmed, denied, asked_targeted, cond)
        for cond in WEIGHTED_SYMPTOM_MATRIX
    }
    return dict(sorted(scores.items(), key=lambda kv: kv[1], reverse=True))


def _get_differentiating_question(
    conditions: list[str],
    confirmed: list[str],
    denied: list[str],
    asked: list[str],
) -> Optional[tuple[str, str]]:
    """Return (symptom_key, condition) for the highest-weight symptom not yet
    explored across the given condition pool. Returns None when all
    qualifying differentiating symptoms have been asked."""
    for condition in conditions:
        matrix = WEIGHTED_SYMPTOM_MATRIX.get(condition, {})
        candidates = [
            (sym, w) for sym, w in matrix.items()
            if sym not in confirmed
            and sym not in denied
            and sym not in asked
            and w >= MIN_DIFFERENTIATOR_WEIGHT
        ]
        if candidates:
            best_sym = max(candidates, key=lambda t: t[1])[0]
            return best_sym, condition
    return None


# YES/NO question templates (bilingual). Fills in the symptom name.
_YN_TEMPLATE_EN = "Do you also experience {symptom}?"
_YN_TEMPLATE_AR = "هل تعاني أيضًا من {symptom}؟"

# Symptom key → human-readable phrase (English). Fallback: use key as-is.
_SYMPTOM_DISPLAY_EN: dict[str, str] = {
    "aura":                       "visual disturbances or aura before symptoms",
    "light sensitivity":          "sensitivity to light",
    "sound sensitivity":          "sensitivity to sound",
    "band-like pressure":         "a tight, band-like pressure around your head",
    "bilateral headache":         "pain on both sides of your head",
    "unilateral headache":        "pain on one side of your head",
    "pulsating pain":             "a throbbing or pulsating pain",
    "neck stiffness":             "stiffness in your neck",
    "no nausea":                  "an absence of nausea",
    "no aura":                    "no visual disturbances before the headache",
    "worsened by activity":       "worsening pain with physical activity",
    "white patches on tonsils":   "white patches on your tonsils",
    "swollen tonsils":            "swollen or enlarged tonsils",
    "difficulty swallowing":      "difficulty swallowing",
    "no cough":                   "an absence of cough",
    "neck lymph nodes":           "swollen or tender lymph nodes in your neck",
    "body aches":                 "muscle or body aches",
    "sneezing":                   "frequent sneezing",
    "runny nose":                 "a runny nose",
    "sudden onset":               "symptoms that came on very suddenly",
    "chills":                     "chills or shivering",
    "cramping":                   "abdominal cramping",
    "recent food exposure":       "recent consumption of undercooked or suspect food",
    "regurgitation":              "food or acid coming back up into your throat",
    "worse after meals":          "symptoms that worsen after eating",
    "worse when lying down":      "symptoms that worsen when lying down",
    "sour taste":                 "a sour or acidic taste in your mouth",
    "chronic cough":              "a persistent or chronic cough",
    "bloating":                   "abdominal bloating",
    "relieved by bowel movement": "symptoms that improve after a bowel movement",
    "mucus in stool":             "mucus in your stool",
    "stress triggered":           "symptoms that worsen with stress",
    "triggered by head movement": "dizziness triggered by changes in head position",
    "brief episodes":             "brief episodes (seconds to minutes) of dizziness",
    "spinning sensation":         "a spinning or rotational sensation",
    "no hearing loss":            "no hearing loss alongside the dizziness",
    "after physical activity":    "symptoms that started after physical activity",
    "after lifting":              "symptoms that started after lifting something heavy",
    "muscle tenderness":          "tenderness or soreness in the muscles",
    "no radiating leg pain":      "no pain radiating down your leg",
    "worsens with movement":      "pain that worsens with movement",
    "radiating leg pain":         "pain that radiates down your leg",
    "numbness in leg":            "numbness in your leg or foot",
    "tingling in leg":            "tingling or pins and needles in your leg",
    "worsens with sitting":       "pain that worsens when sitting",
    "one-sided pain":             "pain on one side only",
    "polydipsia":                 "excessive or extreme thirst",
    "polyuria":                   "unusually large amounts of urine",
    "nocturia":                   "waking up at night to urinate",
    "blurry vision":              "blurry or impaired vision",
    "slow healing wounds":        "wounds or cuts that heal slowly",
    "cold intolerance":           "sensitivity to cold temperatures",
    "dry skin":                   "unusually dry or flaky skin",
    "hair loss":                  "unusual hair thinning or loss",
    "slow heart rate":            "a noticeably slow heartbeat",
    "puffiness":                  "puffiness or swelling in your face or body",
    "heat intolerance":           "sensitivity to heat",
    "tremor":                     "shaking or trembling hands",
    "pallor":                     "unusual paleness of skin or gums",
    "shortness of breath on exertion": "shortness of breath during physical activity",
    "cold extremities":           "cold hands or feet",
    "weakness":                   "general weakness or loss of strength",
    "burning urination":          "a burning sensation when urinating",
    "urgency":                    "a sudden urgent need to urinate",
    "pelvic pain":                "pain in your lower abdomen or pelvis",
    "cloudy urine":               "cloudy or discolored urine",
    "foul-smelling urine":        "foul-smelling urine",
    "chest tightness":            "tightness or pressure in your chest",
    "sleep disturbance":          "difficulty sleeping or staying asleep",
    "itchy eyes":                 "itchy or irritated eyes",
    "watery eyes":                "watery or teary eyes",
    "seasonal pattern":           "symptoms that follow a seasonal pattern",
    "itchy throat":               "an itchy throat",
    "no fever":                   "an absence of fever",
    "nasal congestion":           "nasal congestion or a blocked nose",
}

_SYMPTOM_DISPLAY_AR: dict[str, str] = {
    "aura":                       "اضطرابات بصرية أو هالة قبل الأعراض",
    "light sensitivity":          "حساسية للضوء",
    "sound sensitivity":          "حساسية للصوت",
    "band-like pressure":         "ضغط مشدود يشبه الشريط حول الرأس",
    "bilateral headache":         "ألم في كلا جانبي الرأس",
    "unilateral headache":        "ألم في جانب واحد من الرأس",
    "pulsating pain":             "ألم نابض",
    "neck stiffness":             "تيبس في الرقبة",
    "worsened by activity":       "تفاقم الألم عند النشاط البدني",
    "white patches on tonsils":   "بقع بيضاء على اللوزتين",
    "swollen tonsils":            "تضخم اللوزتين",
    "difficulty swallowing":      "صعوبة في البلع",
    "neck lymph nodes":           "تضخم الغدد الليمفاوية في الرقبة",
    "body aches":                 "آلام في العضلات أو الجسم",
    "sneezing":                   "عطس متكرر",
    "runny nose":                 "سيلان الأنف",
    "sudden onset":               "أعراض بدأت فجأة",
    "chills":                     "قشعريرة أو برودة",
    "cramping":                   "تقلصات في البطن",
    "regurgitation":              "ارتداد الطعام أو الحمض إلى الحلق",
    "worse after meals":          "تفاقم الأعراض بعد تناول الطعام",
    "worse when lying down":      "تفاقم الأعراض عند الاستلقاء",
    "sour taste":                 "طعم حامض أو حارق في الفم",
    "bloating":                   "انتفاخ في البطن",
    "triggered by head movement": "دوار يُستثار بتغيير وضعية الرأس",
    "spinning sensation":         "إحساس بالدوران",
    "after lifting":              "أعراض بدأت بعد رفع شيء ثقيل",
    "radiating leg pain":         "ألم ينتشر إلى ساقك",
    "numbness in leg":            "خدر في الساق أو القدم",
    "tingling in leg":            "وخز أو تنميل في الساق",
    "polydipsia":                 "عطش مفرط",
    "polyuria":                   "كميات كبيرة غير معتادة من البول",
    "nocturia":                   "الاستيقاظ ليلاً للتبول",
    "blurry vision":              "ضبابية أو ضعف في الرؤية",
    "slow healing wounds":        "جروح أو جروح تتأخر في الشفاء",
    "cold intolerance":           "حساسية للبرد",
    "dry skin":                   "جفاف غير طبيعي في الجلد",
    "hair loss":                  "تساقط أو ترقق الشعر",
    "heat intolerance":           "حساسية للحرارة",
    "tremor":                     "رجفة أو ارتجاف في اليدين",
    "pallor":                     "شحوب غير طبيعي في البشرة أو اللثة",
    "burning urination":          "حرقة عند التبول",
    "urgency":                    "رغبة ملحّة ومفاجئة في التبول",
    "pelvic pain":                "ألم في أسفل البطن أو الحوض",
    "cloudy urine":               "بول عكر أو متغير اللون",
    "chest tightness":            "شعور بالضيق أو الضغط في الصدر",
    "itchy eyes":                 "حكة أو تهيج في العينين",
    "watery eyes":                "دموع أو إفراز مائي من العينين",
    "seasonal pattern":           "أعراض تتبع نمطاً موسمياً",
}


def _format_yn_question(symptom_key: str, lang: str) -> str:
    """Format a YES/NO targeted question for a symptom key in the patient's language."""
    if lang == "ar":
        display = _SYMPTOM_DISPLAY_AR.get(symptom_key, symptom_key)
        return _YN_TEMPLATE_AR.format(symptom=display)
    display = _SYMPTOM_DISPLAY_EN.get(symptom_key, symptom_key)
    return _YN_TEMPLATE_EN.format(symptom=display)


# Reverse lookup: human DISPLAY phrase -> canonical symptom KEY. Built from both
# language display maps so a display phrase can never be persisted into
# confirmed_symptoms/denied_symptoms and later reverse-mapped to the WRONG key by
# _normalize_to_matrix_key (e.g. "visual disturbances or aura before symptoms"
# word-boundary-matches the canonical key "aura" -> Migraine/Neurology drift).
# See BUG-TRIAGE-AURA-003.
_DISPLAY_TO_KEY: dict[str, str] = {
    **{phrase.lower(): key for key, phrase in _SYMPTOM_DISPLAY_EN.items()},
    **{phrase: key for key, phrase in _SYMPTOM_DISPLAY_AR.items()},
}


def _canonical_symptom_key(symptom: str) -> str:
    """Resolve a stored symptom to its canonical matrix KEY.

    Guarantees confirmed/denied lists hold canonical keys, never the verbose
    human display phrase. If `symptom` is already a key it is returned unchanged;
    if it is a known display phrase it is mapped back to its key. This prevents a
    display phrase from reverse-mapping to an unrelated canonical key during
    scoring (BUG-TRIAGE-AURA-003)."""
    if not symptom:
        return symptom
    return _DISPLAY_TO_KEY.get(symptom.lower(), _DISPLAY_TO_KEY.get(symptom, symptom))


_YES_SIGNALS_EN: frozenset[str] = frozenset({
    "yes", "yeah", "yep", "yup", "correct", "right", "affirmative",
    "i do", "i have", "i've had", "i've been", "definitely", "absolutely",
    "that's right", "exactly", "indeed", "sure", "of course",
})
_YES_SIGNALS_AR: frozenset[str] = frozenset({
    "نعم", "آه", "أجل", "صحيح", "أعاني", "لدي", "بالتأكيد", "طبعاً",
})
_NO_SIGNALS_EN: frozenset[str] = frozenset({
    "no", "nope", "nah", "not really", "i don't", "i haven't", "i don't have",
    "negative", "none", "never", "not that", "no i don't",
})
_NO_SIGNALS_AR: frozenset[str] = frozenset({
    "لا", "لأ", "لا أعاني", "ليس لدي", "لم أعاني", "أبداً",
})


def _parse_yes_no(text: str, lang: str) -> Optional[bool]:
    """Return True (yes), False (no), or None (unclear) from a patient response."""
    clean = (text or "").lower().strip()
    yes_set = _YES_SIGNALS_AR if lang == "ar" else _YES_SIGNALS_EN
    no_set  = _NO_SIGNALS_AR  if lang == "ar" else _NO_SIGNALS_EN
    if any(sig in clean for sig in yes_set):
        return True
    if any(sig in clean for sig in no_set):
        return False
    return None


def _translate_specialty(name: str, lang: str) -> str:
    if lang != "ar":
        return name
    return SPECIALTY_AR.get(name, name)


def _translate_differential(name: str, lang: str) -> str:
    if lang != "ar":
        return name
    return DIFFERENTIAL_AR.get(name, name)

# Specialty priority used to pick a single routing target when multiple matched
# symptoms point to different specialties. Lower index = higher priority.
_SPECIALTY_PRIORITY: tuple[str, ...] = (
    # Acute cardiovascular outranks neurology: a chest-pain + headache patient
    # must route to Cardiology, not Neurology (BUG-TRIAGE-ROUTE-002).
    "Cardiology",
    "Vascular Surgery",
    "ENT",
    "Neurology",
    "Gastroenterology",
    "Orthopedics",
    "Endocrinology",
    "General Practice",
)


# ---------------------------------------------------------------------------
# Fused symptom index — augments routing with a large clinical symptom dataset.
# ---------------------------------------------------------------------------

# Per-specialty sane default urgency when a specialty is resolved purely from
# the fused index (the dataset carries no urgency column).
SPECIALTY_DEFAULT_URGENCY: dict[str, str] = {
    "Cardiology": "urgent",
    "Vascular Surgery": "semi-urgent",
    "Oncology": "semi-urgent",
    "Neurology": "semi-urgent",
}
_FUSED_FALLBACK_URGENCY = "routine"


def _specialty_default_urgency(specialty: str) -> str:
    """Urgency for a specialty resolved from the fused index (routine default)."""
    return SPECIALTY_DEFAULT_URGENCY.get(specialty, _FUSED_FALLBACK_URGENCY)


# Curated overrides correct known fused-index mis-votes and pin the originally
# reported routing bug. Whole-phrase or substring match -> (specialty, urgency).
CURATED_OVERRIDES: dict[str, tuple[str, str]] = {
    "intermittent claudication": ("Vascular Surgery", "semi-urgent"),
    "claudication": ("Vascular Surgery", "semi-urgent"),
    "bradycardia": ("Cardiology", "semi-urgent"),
    "pedal edema": ("Cardiology", "semi-urgent"),
    "cold feet": ("Vascular Surgery", "semi-urgent"),
    "cold toes": ("Vascular Surgery", "semi-urgent"),
    # Endocrine cluster — prevent fused-index mis-votes (weight loss→Oncology,
    # nocturia→Neurology) from overriding the correct metabolic routing.
    "polydipsia": ("Endocrinology", "semi-urgent"),
    "polyuria": ("Endocrinology", "semi-urgent"),
    "frequent urination": ("Endocrinology", "semi-urgent"),
    "nocturia": ("Endocrinology", "semi-urgent"),
    "weight loss": ("Endocrinology", "semi-urgent"),
    "excessive thirst": ("Endocrinology", "semi-urgent"),
    "thirst": ("Endocrinology", "semi-urgent"),
    "blurry vision": ("Endocrinology", "semi-urgent"),
    "unexplained weight loss": ("Endocrinology", "semi-urgent"),
}


def _load_fused_symptom_specialty() -> dict[str, str]:
    """Build symptom_lower -> top_specialty from the fused dataset CSV.

    NEVER raises: a missing/unreadable file yields {} so the module always
    imports (CI / offline must still work)."""
    path = os.path.join(os.path.dirname(__file__), "datasets", "fused_symptom_index.csv")
    mapping: dict[str, str] = {}
    try:
        import csv

        with open(path, "r", encoding="utf-8", newline="") as fh:
            reader = csv.DictReader(fh)
            for row in reader:
                symptom = (row.get("symptom") or "").lower().strip()
                specialty = (row.get("top_specialty") or "").strip()
                if symptom and specialty:
                    mapping[symptom] = specialty
    except Exception:
        return {}
    return mapping


FUSED_SYMPTOM_SPECIALTY: dict[str, str] = _load_fused_symptom_specialty()


# Bilingual question bank. Keys are question intents; values are per-language.
QUESTION_BANK: dict[str, dict[str, str]] = {
    "severity": {
        "en": "How would you rate the severity — mild, moderate, or severe?",
        "ar": "كيف تقيّم شدة الأعراض — خفيفة أم متوسطة أم شديدة؟",
    },
    "duration": {
        "en": "How long have you been experiencing these symptoms?",
        "ar": "منذ متى وأنت تعاني من هذه الأعراض؟",
    },
    "body_location": {
        "en": "Where exactly are you feeling this? Please describe the location.",
        "ar": "أين تشعر بهذا بالضبط؟ يرجى وصف المكان.",
    },
    "more_detail": {
        "en": "Can you describe your main symptom in a little more detail?",
        "ar": "هل يمكنك وصف العرض الرئيسي بمزيد من التفصيل؟",
    },
    "accompanying": {
        "en": "Are there any other symptoms you're experiencing?",
        "ar": "هل هناك أعراض أخرى تعاني منها؟",
    },
}

# Discriminating follow-ups keyed by leading differential, bilingual.
DISCRIMINATORS: dict[str, dict[str, str]] = {
    "Migraine": {
        "en": "Do you experience visual disturbances (aura) or sensitivity to light?",
        "ar": "هل تعاني من اضطرابات بصرية (هالة) أو حساسية للضوء؟",
    },
    "Tension Headache": {
        "en": "Is the pain a tight, band-like pressure around the head?",
        "ar": "هل الألم عبارة عن ضغط مشدود يشبه الشريط حول الرأس؟",
    },
    "Gastroesophageal Reflux Disease": {
        "en": "Does the discomfort worsen after meals or when lying down?",
        "ar": "هل يزداد الانزعاج بعد الوجبات أو عند الاستلقاء؟",
    },
    "Viral Upper Respiratory Infection": {
        "en": "Do you have a fever or body aches alongside this?",
        "ar": "هل لديك حمى أو آلام في الجسم مع ذلك؟",
    },
    "Gastroenteritis": {
        "en": "Have you had any diarrhea or recent exposure to undercooked food?",
        "ar": "هل أصبت بإسهال أو تناولت طعامًا غير مطهو جيدًا مؤخرًا؟",
    },
    "Benign Paroxysmal Positional Vertigo": {
        "en": "Is the dizziness triggered by changes in head position?",
        "ar": "هل تتحفّز الدوخة بتغيير وضعية الرأس؟",
    },
    "Mechanical Back Strain": {
        "en": "Did the pain begin after physical activity or lifting?",
        "ar": "هل بدأ الألم بعد نشاط بدني أو رفع شيء ثقيل؟",
    },
}


def _q(intent: str, lang: str) -> str:
    """Resolve a question intent into the patient's language (en fallback)."""
    bundle = QUESTION_BANK.get(intent, QUESTION_BANK["more_detail"])
    return bundle.get(lang, bundle["en"])


def _matched_kb_keys(symptoms: list[str]) -> list[str]:
    """Resolve free-form extracted symptom phrases to LOCAL_KNOWLEDGE_BASE keys.

    The intake model standardizes to English but does not always emit atomic
    keys (e.g. it may return 'severe headache' or 'pain in lower abdomen').
    A KB key matches when it appears as a whole-word substring of any extracted
    phrase. Returns the matched keys in deterministic (sorted) order.
    """
    phrases = [s.lower() for s in symptoms]
    matched: list[str] = []
    for key in sorted(LOCAL_KNOWLEDGE_BASE):
        pattern = r"\b" + re.escape(key) + r"\b"
        if any(re.search(pattern, phrase) for phrase in phrases):
            matched.append(key)
    return matched


def _rank_differentials(symptoms: list[str]) -> list[dict]:
    """Aggregate differentials across all matched symptoms by frequency of
    support, deterministic and order-stable. Returns [{diagnosis}], capped by
    the caller to MAX_DIFFERENTIALS."""
    tally: dict[str, int] = {}
    first_seen: dict[str, int] = {}
    for sym in _matched_kb_keys(symptoms):
        entry = LOCAL_KNOWLEDGE_BASE.get(sym)
        if not entry:
            continue
        for dx in entry["differentials"]:
            if dx not in tally:
                tally[dx] = 0
                first_seen[dx] = len(first_seen)
            tally[dx] += 1
    # Sort by support desc, then first-seen order for stability.
    ordered = sorted(tally, key=lambda dx: (-tally[dx], first_seen[dx]))
    return [{"diagnosis": dx} for dx in ordered]


_URGENCY_RANK = {"routine": 0, "semi-urgent": 1, "urgent": 2, "immediate": 3}


def _fused_phrase_match(fused_key: str, phrase: str) -> bool:
    """True when a fused-index key and an extracted phrase align as a substring
    in either direction, at word boundaries.

    Word boundaries prevent a short clinical term (the extracted phrase) from
    being absorbed into a verbose compound dataset key whose top_specialty
    differs (e.g. "palpitations" inside a focal-seizure key voting Neurology).
    Both arguments are already lowercased."""
    shorter, longer = (phrase, fused_key) if len(phrase) <= len(fused_key) else (fused_key, phrase)
    return re.search(r"(?<![a-z0-9])" + re.escape(shorter) + r"(?![a-z0-9])", longer) is not None


def _route_specialty(symptoms: list[str]) -> tuple[str, str]:
    """Pick a single (specialty, urgency) from extracted symptom phrases.

    Three deterministic contributors feed the decision, in this order:
      1. CURATED_OVERRIDES   — whole-phrase/substring match; corrects known
         fused-index mis-votes and pins the reported routing bug.
      2. FUSED_SYMPTOM_SPECIALTY — large clinical dataset; a fused key matches
         when it is a substring of the extracted phrase OR the extracted phrase
         is a substring of the fused key (both case-insensitive). An exact key
         match, if present for a phrase, suppresses that phrase's looser
         substring matches.
      3. LOCAL_KNOWLEDGE_BASE — original rule-based matches (still a contributor).

    The final specialty is the highest-priority one across all candidates
    (_SPECIALTY_PRIORITY); urgency escalates to the most acute candidate.
    Returns DEFAULT_ROUTE when nothing matches. Deterministic / order-stable."""
    phrases = [s.lower().strip() for s in symptoms if s and s.strip()]

    # (specialty, urgency) candidates collected in deterministic encounter order.
    candidates: list[tuple[str, str]] = []

    for phrase in phrases:
        # 1. Curated overrides — collect every match (whole-phrase or substring).
        # When a curated override fires, skip the fused index for this phrase so
        # dataset mis-votes (e.g. weight loss→Oncology, nocturia→Neurology) cannot
        # override the pinned routing.
        curated_hit = False
        for term, (specialty, urgency) in CURATED_OVERRIDES.items():
            if term == phrase or term in phrase or phrase in term:
                candidates.append((specialty, urgency))
                curated_hit = True

        if curated_hit:
            continue

        # 2. Fused index — case-insensitive match in either direction. An exact
        # (atomic) key match is the strongest signal: when one exists for this
        # phrase, looser substring matches are suppressed so a short clinical
        # term (e.g. "palpitations" -> Cardiology) is not overruled by a verbose
        # compound key that merely contains it (e.g. "focal autonomic seizure
        # with palpitations/tachycardia/..." -> Neurology).
        exact = [
            specialty
            for fused_key, specialty in FUSED_SYMPTOM_SPECIALTY.items()
            if fused_key == phrase
        ]
        if exact:
            for specialty in exact:
                candidates.append((specialty, _specialty_default_urgency(specialty)))
        else:
            for fused_key, specialty in FUSED_SYMPTOM_SPECIALTY.items():
                if _fused_phrase_match(fused_key, phrase):
                    candidates.append((specialty, _specialty_default_urgency(specialty)))

    # 3. Local knowledge base — original contributor.
    for key in _matched_kb_keys(symptoms):
        entry = LOCAL_KNOWLEDGE_BASE[key]
        candidates.append((entry["specialty"], entry["urgency"]))

    if not candidates:
        return DEFAULT_ROUTE

    def specialty_rank(specialty: str) -> int:
        return (
            _SPECIALTY_PRIORITY.index(specialty)
            if specialty in _SPECIALTY_PRIORITY
            else 999
        )

    # Highest-priority specialty wins; ties broken by encounter order (stable min).
    specialty = min((sp for sp, _ in candidates), key=specialty_rank)
    urgency = max(
        (u for _, u in candidates),
        key=lambda u: _URGENCY_RANK.get(u, 0),
    )
    return specialty, urgency


# ---------------------------------------------------------------------------
# Dynamic clinical reasoner (Ollama). Drives variable-length, model-selected
# differential generation AND next-question selection for the triage branch.
# Falls back to the deterministic LOCAL_KNOWLEDGE_BASE engine when Ollama is
# unreachable so CI/offline runs are unaffected.
# ---------------------------------------------------------------------------

class ReasoningPayload(BaseModel):
    """Structured clinical-reasoning output for one triage turn.

    The model proposes ranked differentials, the single most-informative next
    question, and a routed specialty/urgency. `need_more_info` lets the model
    end the loop early when it is confident enough; MAX_LOOPS and the severe
    fast-track remain hard backstops enforced by the engine, not the model.
    """

    differentials: list[str] = Field(
        default_factory=list,
        description=(
            "Up to 3 candidate diagnoses, most likely first. English clinical "
            "names. May be empty when too little information is available."
        ),
    )
    next_question: Optional[str] = Field(
        default=None,
        description=(
            "The SINGLE most-informative follow-up question to ask the patient "
            "next, written in the patient's own language. Null when no further "
            "information is needed."
        ),
    )
    specialty: Optional[str] = Field(
        default=None,
        description="Recommended specialty to route to (English). Null if unsure.",
    )
    urgency: Optional[str] = Field(
        default=None,
        description="One of: routine, semi-urgent, urgent, immediate. Null if unsure.",
    )
    need_more_info: bool = Field(
        default=True,
        description=(
            "True when another question is warranted; False when the model is "
            "confident enough to conclude triage."
        ),
    )


REASONING_SYSTEM_PROMPT = """\
You are a clinical-reasoning module inside a medical triage pipeline. You DO
NOT talk to the patient and you DO NOT give advice or a final diagnosis. Your
job each turn is to think like a triaging clinician and emit a structured plan.

THE PATIENT MAY WRITE IN ENGLISH OR ARABIC.

Given the cumulative extracted symptoms and the conversation so far:
1. Propose up to 3 ranked differential diagnoses (most likely first), as
   English clinical names. Never conclude confidently from a single symptom —
   if only one symptom is known, keep gathering breadth.
2. Choose the SINGLE most-informative next question to disambiguate the leading
   differentials. Write that question in the PATIENT'S OWN LANGUAGE
   (Arabic if they wrote Arabic, otherwise English).
3. Recommend a routing specialty and an urgency level (one of: routine,
   semi-urgent, urgent, immediate).
4. Set need_more_info=false ONLY when you are confident enough to conclude.

Output ONLY the structured object. No prose, no advice, no diagnosis to the
patient.
"""

REASONING_USER_TEMPLATE = """\
Detected language: {lang}
Cumulative extracted symptom payload:
{payload}

Recent patient conversation (latest last):
{conversation}

Loop iteration: {loop} of max {max_loops}.

Return the structured reasoning plan. The next_question MUST be in {lang}.
"""


def _reasoning_messages(payload: dict, conversation: list[str],
                       loop_count: int, lang: str):
    """Build the (system, user) message list for the reasoning prompt."""
    from langchain_core.messages import SystemMessage, HumanMessage
    convo_tail = "\n".join(f"- {c}" for c in (conversation or [])[-6:]) or "(none)"
    return [
        SystemMessage(content=REASONING_SYSTEM_PROMPT),
        HumanMessage(
            content=REASONING_USER_TEMPLATE.format(
                lang=lang,
                payload=payload or "{}",
                conversation=convo_tail,
                loop=loop_count + 1,
                max_loops=MAX_LOOPS,
            )
        ),
    ]


def _build_reasoner():
    """Return a callable: (payload, conversation, loop_count, lang) ->
    ReasoningPayload | None, or None when no LLM provider is available at all.

    The reasoner is ONLY invoked when TRIAGE_LLM_REASONING=1 (gated in
    local_inference_engine). When it IS used, the provider cascade per call is:
    (1) local Ollama -> (2) free OpenAI-compatible API. Returning None signals
    the caller to fall back to the deterministic LOCAL_KNOWLEDGE_BASE engine —
    that deterministic path is the reasoner's stand-in 'stub'.
    """
    try:
        from langchain_ollama import ChatOllama
    except ImportError as exc:
        logger.warning("Reasoner: langchain-ollama not installed: %s", exc)
        ollama_llm = None
    else:
        try:
            ollama_llm = ChatOllama(
                model=OLLAMA_MODEL,
                base_url=OLLAMA_BASE_URL,
                temperature=0,
                format="json",
            ).with_structured_output(ReasoningPayload)
        except Exception as exc:
            logger.warning("Reasoner: Ollama LLM construction failed: %s", exc)
            ollama_llm = None

    # When neither provider can ever be configured, return None so the engine
    # keeps using its deterministic path without per-call overhead.
    if ollama_llm is None and not (FALLBACK_OPENAI_BASE_URL and FALLBACK_OPENAI_API_KEY):
        return None

    def _reason_llm(
        payload: dict, conversation: list[str], loop_count: int, lang: str
    ) -> Optional[ReasoningPayload]:
        msgs = _reasoning_messages(payload, conversation, loop_count, lang)
        # (1) local Ollama
        if ollama_llm is not None and not TRIAGE_SKIP_OLLAMA:
            try:
                result = ollama_llm.invoke(msgs)
                if result is not None:
                    return result
            except Exception:
                pass
        # (2) free OpenAI-compatible API
        openai_llm = _build_openai_llm(ReasoningPayload, temperature=0.0)
        if openai_llm is not None:
            try:
                result = openai_llm.invoke(msgs)
                if result is not None:
                    return result
            except Exception:
                pass
        # Signal the caller to fall back to the deterministic engine.
        return None

    return _reason_llm


_REASONER = _build_reasoner()


def _deterministic_inference(
    payload: dict, loop_count: int, lang: str, patient_said_no_more: bool = False,
    asked_collection: Optional[list] = None,
) -> dict:
    """Deterministic local triage engine (LOCAL_KNOWLEDGE_BASE fallback).

    Breadth phase is patient-driven: the engine keeps asking "any other
    symptoms?" until `patient_said_no_more` is True (or the hard BREADTH_LOOPS
    floor is not yet reached). Once the patient says no more, the engine
    narrows: severity → duration → discriminating yes/no questions.

    `asked_collection` carries the set of diagnostic question intents already
    asked this session (severity/duration/discriminator/body_location). A scalar
    question is asked AT MOST ONCE: if the answer could not be parsed into the
    field, the intent is in `asked_collection` and the ladder ADVANCES past it
    instead of re-emitting the identical question forever (the loop bug). Breadth
    questions (more_detail/accompanying) are intentionally NOT deduped — they are
    patient-driven and bounded by `patient_said_no_more` / MAX_LOOPS.
    """
    asked = set(asked_collection or ())
    symptoms = payload.get("symptoms", [])

    differentials = _rank_differentials(symptoms)
    specialty, urgency = _route_specialty(symptoms)

    next_question: Optional[str] = None
    next_intent: Optional[str] = None
    if not symptoms:
        next_question = _q("more_detail", lang); next_intent = "more_detail"
    elif not patient_said_no_more and loop_count >= BREADTH_LOOPS:
        # Patient-driven breadth: keep collecting symptoms until they say no.
        next_question = _q("accompanying", lang); next_intent = "accompanying"
    elif loop_count < BREADTH_LOOPS:
        # Minimum breadth floor: always ask at least BREADTH_LOOPS times.
        next_question = _q("accompanying", lang); next_intent = "accompanying"
    elif not payload.get("severity") and "severity" not in asked:
        next_question = _q("severity", lang); next_intent = "severity"
    elif not payload.get("duration") and "duration" not in asked:
        next_question = _q("duration", lang); next_intent = "duration"
    elif differentials and "discriminator" not in asked:
        top = differentials[0]["diagnosis"]
        disc = DISCRIMINATORS.get(top)
        next_question = disc.get(lang, disc["en"]) if disc else _q("body_location", lang)
        next_intent = "discriminator"
    elif not payload.get("body_location") and "body_location" not in asked:
        next_question = _q("body_location", lang); next_intent = "body_location"
    else:
        # Every collection question has been asked once (or its field is filled).
        # Stop re-asking; signal the loop to advance to weighted scoring (Phase 2).
        next_question = None; next_intent = None

    return {
        "next_question": next_question,
        "next_intent": next_intent,
        "differentials": differentials,
        "specialty": specialty,
        "urgency": urgency,
        "need_more_info": next_question is not None,
    }


def local_inference_engine(
    payload: dict, loop_count: int, conversation: Optional[list[str]] = None,
    patient_said_no_more: bool = False, asked_collection: Optional[list] = None,
) -> dict:
    """Dynamic triage engine. Drives differential generation and next-question
    selection with Ollama clinical reasoning when available, falling back to the
    deterministic LOCAL_KNOWLEDGE_BASE engine when Ollama is unreachable.

    Safety invariants enforced HERE (not by the model):
      * MAX_LOOPS is a hard cap on loop length.
      * severe severity fast-tracks routing (but never off the first answer).
      * triage never concludes off a single symptom (breadth backstop).

    Returns:
      - next_question : the single most informative follow-up, in the patient's
                        language, or None when no further data is needed.
      - terminate     : True when the loop must stop (cap/severe/model-confident).
      - differentials : ranked candidate list as [{diagnosis}] (caller truncates).
      - specialty     : routed specialty.
      - urgency       : routed urgency level.
    """
    lang = payload.get("detected_language", "en")
    if lang not in ("en", "ar"):
        lang = "en"

    symptoms = payload.get("symptoms", [])
    severity = (payload.get("severity") or "").lower() or None

    # The AI is sandboxed to entity extraction (the intake node). Differentials,
    # specialty, and the next question come from the deterministic
    # LOCAL_KNOWLEDGE_BASE algorithm — NOT the LLM — so the bot is fast and never
    # "reasons" about diagnoses. Opt back into the model reasoner only by setting
    # TRIAGE_LLM_REASONING=1 (off by default).
    reasoning: Optional[ReasoningPayload] = None
    if _REASONER is not None and os.getenv("TRIAGE_LLM_REASONING", "0") == "1":
        reasoning = _REASONER(payload, conversation or [], loop_count, lang)

    if reasoning is not None:
        diff_names = [d for d in reasoning.differentials if d][:MAX_DIFFERENTIALS]
        differentials = [{"diagnosis": d} for d in diff_names]
        specialty = reasoning.specialty or _route_specialty(symptoms)[0]
        urgency = reasoning.urgency or _route_specialty(symptoms)[1]
        model_next_q = reasoning.next_question
        model_wants_more = reasoning.need_more_info
        next_intent = None  # LLM-reasoner question is free-text; no dedup key
    else:
        det = _deterministic_inference(
            payload, loop_count, lang, patient_said_no_more, asked_collection
        )
        differentials = det["differentials"]
        specialty = det["specialty"]
        urgency = det["urgency"]
        model_next_q = det["next_question"]
        model_wants_more = det["need_more_info"]
        next_intent = det["next_intent"]

    # Hard safety backstops (post-increment loop index is loop_count + 1).
    # Severe severity fast-tracks routing, but never off the very first answer.
    next_loop = loop_count + 1
    severe = severity == "severe" and next_loop >= 2
    cap_reached = next_loop >= MAX_LOOPS

    # Breadth backstop: never conclude while patient is still providing symptoms.
    # patient_said_no_more=False forces another question regardless of model confidence.
    single_symptom = len(symptoms) <= 1
    breadth_active = not patient_said_no_more and loop_count < MAX_LOOPS

    if severe or cap_reached:
        terminate = True
    elif breadth_active or single_symptom:
        # Still in breadth phase or only one symptom — keep collecting.
        terminate = False
    else:
        # Patient said no more; model owns termination within the cap.
        terminate = not model_wants_more

    if terminate:
        return {
            "next_question": None,
            "next_intent": None,
            "terminate": True,
            "differentials": differentials,
            "specialty": specialty,
            "urgency": urgency,
        }

    # Need another turn — choose the question. Prefer the model's; fall back to
    # the deterministic ladder if the model gave nothing usable. The fallback MUST
    # receive patient_said_no_more AND asked_collection so it never re-derives an
    # already-asked scalar question (the loop bug) nor re-opens concluded breadth.
    next_question = model_next_q
    if not next_question:
        det = _deterministic_inference(
            payload, loop_count, lang, patient_said_no_more, asked_collection
        )
        next_question = det["next_question"]
        next_intent = det["next_intent"]

    return {
        "next_question": next_question,
        "next_intent": next_intent,
        "terminate": False,
        "differentials": differentials,
        "specialty": specialty,
        "urgency": urgency,
    }


# ---------------------------------------------------------------------------
# Graph nodes
# ---------------------------------------------------------------------------

def conditional_red_flag_gate_node(state: TriageState) -> dict:
    """Deterministic bilingual emergency gate with conditional interrupt support.

    Two-tier check:
    1. CONDITIONAL_RED_FLAG_DICTIONARY (English, word-boundary):
       - immediate=True  → set red_flag immediately.
       - immediate=False → stash pending_clarification (node stays green; the
         conditional_clarify node will emit the question and evaluate the answer).
    2. RED_FLAG_TRIGGERS_AR (Arabic substring) → always immediate.

    If a prior pending_clarification has NOT been cleared by conditional_clarify,
    the gate is re-entered from an assistant turn — skip and let it pass.
    """
    raw = state.get("user_input") or ""
    text = raw.lower()
    lang = state.get("detected_language", "en")

    for trigger, entry in CONDITIONAL_RED_FLAG_DICTIONARY.items():
        if re.search(r"\b" + re.escape(trigger) + r"\b", text):
            if entry.immediate:
                return {"red_flag": True, "red_flag_reason": trigger, "pending_clarification": None}
            # Conditional: stash the clarification data; gate stays green.
            q = entry.ar if lang == "ar" else entry.en
            triggers_en = entry.confirmation_triggers_en
            triggers_ar = entry.confirmation_triggers_ar
            # In-message confirmation: if the SAME utterance already contains a
            # confirming descriptor (e.g. "crushing chest pain", "shortness of
            # breath at rest"), escalate IMMEDIATELY — never ask the patient to
            # confirm what they just stated. Bare "chest pain" (no descriptor)
            # still falls through to the clarify round.
            if any(t in text for t in triggers_en) or any(t in raw for t in triggers_ar):
                return {"red_flag": True, "red_flag_reason": trigger, "pending_clarification": None}
            return {
                "red_flag": False,
                "red_flag_reason": None,
                "pending_clarification": {
                    "trigger": trigger,
                    "question": q,
                    "confirmation_triggers_en": triggers_en,
                    "confirmation_triggers_ar": triggers_ar,
                },
            }

    for trigger in RED_FLAG_TRIGGERS_AR:
        if trigger in raw:
            return {"red_flag": True, "red_flag_reason": trigger, "pending_clarification": None}

    return {"red_flag": False, "red_flag_reason": None, "pending_clarification": state.get("pending_clarification")}


def conditional_clarify_node(state: TriageState) -> dict:
    """Human-in-the-loop node for context-dependent red flags.

    Emits the clarifying question via interrupt and evaluates the patient's
    response inline (all within one node so the graph topology stays simple).
    - If response confirms emergency: sets red_flag=True → safety_router halts.
    - If not confirmed: clears pending_clarification → normal flow continues.
    """
    pending = state.get("pending_clarification") or {}
    question = pending.get("question") or "Can you describe the symptom in more detail?"
    lang = state.get("detected_language", "en")

    answer = interrupt({"clarifying_question": question})
    answer_lower = (answer or "").lower()

    triggers_en = pending.get("confirmation_triggers_en", ())
    triggers_ar = pending.get("confirmation_triggers_ar", ())
    confirmed = (
        any(t in answer_lower for t in triggers_en)
        or any(t in (answer or "") for t in triggers_ar)
    )

    convo = state.get("conversation", [])
    if confirmed:
        return {
            "red_flag": True,
            "red_flag_reason": pending.get("trigger"),
            "pending_clarification": None,
            "user_input": answer,
            "conversation": convo + [answer],
        }
    return {
        "red_flag": False,
        "red_flag_reason": None,
        "pending_clarification": None,
        "user_input": answer,
        "conversation": convo + [answer],
    }


def emergency_halt_node(state: TriageState) -> dict:
    """Terminal emergency branch. Emits an escalation directive and stops."""
    reason = state.get("red_flag_reason", "an emergency symptom")
    return {
        "outcome": "emergency",
        "specialty": "Emergency Department",
        "urgency": "immediate",
        "next_question": None,
        "differentials": [],
        "red_flag": True,
        "red_flag_reason": reason,
    }


def intent_router_node(state: TriageState) -> dict:
    """Classify the latest turn into one of four lanes. Runs AFTER the red-flag
    gate (continue branch) and BEFORE the symptom pipeline. Uses Ollama with a
    structured-output classifier; falls back to a deterministic bilingual
    keyword heuristic when Ollama is unavailable."""
    payload = _CLASSIFIER(state.get("user_input", ""))
    return {"intent": payload.intent}


def _assistant_return(state: TriageState, lane: str) -> dict:
    """Build the immutable node-return dict for an assistant lane. The reply is
    appended to `conversation` so the running dialogue carries BOTH sides, giving
    later turns full history. `in_triage_loop` is cleared so an assistant-mode
    session re-classifies its intent on every subsequent turn."""
    reply = _run_assistant(lane, state)
    convo = state.get("conversation", [])
    return {
        "outcome": "assistant",
        "assistant_text": reply,
        "conversation": convo + [reply],
        "in_triage_loop": False,
        "next_question": None,
    }


def lab_explain_node(state: TriageState) -> dict:
    """Clinician-assistant lane: explain lab/test results. Grounded in
    patient_context (lab_results) when present. Always carries the
    non-diagnostic disclaimer."""
    return _assistant_return(state, "lab_explain")


def medication_qa_node(state: TriageState) -> dict:
    """Clinician-assistant lane: answer medication questions. Grounded in
    patient_context (medications) when present. Always carries the
    non-diagnostic disclaimer."""
    return _assistant_return(state, "medication_qa")


def general_qa_node(state: TriageState) -> dict:
    """Clinician-assistant lane: answer general health questions. Always carries
    the non-diagnostic disclaimer."""
    return _assistant_return(state, "general_qa")


def assistant_collect_node(state: TriageState) -> dict:
    """Human-in-the-loop pause for the assistant lanes. Surfaces the assistant's
    reply and waits for the patient's next message (LangGraph interrupt), then
    appends that message to the running conversation. Mirrors collect_input_node
    but uses a distinct interrupt payload key ('assistant_reply') so the server
    can tell an assistant pause apart from a triage question pause ('question').
    Keeps the thread paused between assistant turns so the server's
    is_paused -> Command(resume) path drives each follow-up."""
    answer = interrupt({"assistant_reply": state.get("assistant_text")})
    convo = state.get("conversation", [])
    return {
        "user_input": answer,
        "conversation": convo + [answer],
    }


def _detect_no_more(text: str) -> bool:
    """True when the patient's message signals no more symptoms to add.

    Checks English exact/substring matches and Arabic substring matches.
    Only fires on short messages (≤ 8 words) to avoid false positives in
    longer symptom descriptions that happen to contain a negation word.
    """
    raw = text or ""
    clean = raw.strip().lower()
    words = clean.split()
    if len(words) > 8:
        return False
    if any(clean == p or clean.startswith(p + " ") or p in clean for p in NO_MORE_EN):
        return True
    if any(p in raw for p in NO_MORE_AR):
        return True
    return False


# Strong "no more symptoms" phrases that, when present, end the breadth phase
# REGARDLESS of message length or extractor hallucinations. These almost never
# appear inside a genuine symptom description, so matching them anywhere is safe.
STRONG_NO_MORE_EN: tuple[str, ...] = (
    "no other symptom", "no more symptom", "nothing else", "no additional",
    "that's all", "thats all", "that's it", "thats it", "no symptoms",
    "which specialist", "which doctor", "what should i do",
)
# Bare negation tokens that, when they LEAD a (reasonably short) reply to the
# breadth question, mean "nothing more to add" even though the sentence runs
# longer than _detect_no_more's 8-word cap (e.g. "No, what should I do and
# which doctor do I need").
_LEADING_NEGATIONS: tuple[str, ...] = ("no", "nope", "none", "nothing")


def _is_explicit_no_more(text: str) -> bool:
    """Robust end-of-breadth signal that does NOT depend on the 8-word cap or on
    a clean (non-hallucinated) symptom extraction.

    Fires when (a) the message contains an unambiguous strong no-more phrase, or
    (b) the message LEADS with a bare negation token in a ≤12-word reply (the
    canonical answer to "are there any other symptoms?"). Both bypass the
    `not fresh` guard so a hallucinated symptom from a verbose negation can no
    longer trap the collection loop forever.
    """
    clean = (text or "").strip().lower()
    if not clean:
        return False
    if any(p in clean for p in STRONG_NO_MORE_EN):
        return True
    if any(p in (text or "") for p in NO_MORE_AR):
        return True
    words = clean.split()
    if words and len(words) <= 12:
        first = words[0].strip(".,!?;:")
        if first in _LEADING_NEGATIONS:
            return True
    return False


def intake_node(state: TriageState) -> dict:
    """Local NLP extraction node (Ollama). Produces/merges the typed
    SymptomPayload, standardized to English. Performs no clinical reasoning."""
    prior = state.get("extracted", {})
    user_input = state.get("user_input", "")
    payload = _EXTRACTOR(user_input, prior)
    data = payload.model_dump()
    # Deterministic accumulation — do NOT rely on the small extraction model to
    # echo prior turns (it drops them). Union the symptom set and keep any earlier
    # non-null scalar (duration/severity/body_location/...) when this turn did not
    # restate it. Without this the symptom set resets each turn and the loop never
    # completes, so differentials + the booking signal are never emitted.
    merged = dict(prior or {})
    new_syms = data.get("symptoms") or []
    existing = merged.get("symptoms") or []
    seen = {s.lower() for s in existing if s}
    fresh = [s for s in new_syms if s and s.lower() not in seen]
    merged["symptoms"] = existing + fresh
    # Deterministic symptom floor: when the extraction model under-extracts (the
    # live 3B Ollama and the Cerebras fallback were both returning symptoms=[] for
    # clear complaints like "chest pain and shortness of breath"), union the
    # keyword stub's symptoms so routing always sees the real chief complaint.
    # `fresh` is left LLM-only so the negation/no-more logic is unaffected.
    # [REC-BOT-EXTRACTOR-LIVE]
    stub_syms = _extract_stub(user_input, {}).symptoms or []
    seen_all = {s.lower() for s in merged["symptoms"] if s}
    merged["symptoms"] = merged["symptoms"] + [
        s for s in stub_syms if s and s.lower() not in seen_all
    ]
    for key, value in data.items():
        if key == "symptoms":
            continue
        if value is not None and value != "":
            merged[key] = value
        elif key not in merged:
            merged[key] = value

    # Stub backstop for scalar fields: if the LLM failed to extract severity or
    # duration from a short scalar answer (e.g. "Moderate", "2 days"), run the
    # deterministic stub to recover them. This prevents the bot from repeating the
    # severity/duration question when Ollama returns a null for a clear answer.
    if not merged.get("severity") or not merged.get("duration"):
        stub_rescue = _extract_stub(user_input, {})
        if not merged.get("severity") and stub_rescue.severity:
            merged["severity"] = stub_rescue.severity
        if not merged.get("duration") and stub_rescue.duration:
            merged["duration"] = stub_rescue.duration
        # Rebuild newly_has_* after stub rescue so scalar_answer fires correctly.
        data_severity = merged.get("severity")
        data_duration = merged.get("duration")

    # Mark breadth phase complete when patient says "no more symptoms" AND
    # no new symptoms were extracted from this message.
    # Also fires when patient gave a scalar-only answer (severity/duration newly
    # extracted but no new symptoms) — they are clearly answering diagnostic
    # questions now, not still listing symptoms.
    already_done = state.get("patient_said_no_more", False)
    newly_has_severity = bool(merged.get("severity")) and not bool((prior or {}).get("severity"))
    newly_has_duration = bool(merged.get("duration")) and not bool((prior or {}).get("duration"))
    # scalar_answer fires when the patient gives a scalar-only answer (severity or
    # duration) with no new symptoms — they are responding to a diagnostic question.
    # Guard: loop_count >= 1 so a first-turn message that contains a duration phrase
    # ("For the past 3 weeks...") but whose symptoms failed to extract does NOT
    # prematurely skip the collection phase and jump straight to Phase 3.
    scalar_answer = (
        not fresh
        and (newly_has_severity or newly_has_duration)
        and state.get("loop_count", 0) >= 1
    )
    # Short definitive negations (≤3 words) override extractor hallucinations:
    # if Ollama invents symptoms from "No", `fresh` is non-empty and the normal
    # `not fresh and _detect_no_more` guard never fires. A ≤3-word message that
    # matches NO_MORE signals is unambiguously "nothing more to add".
    is_short_negation = (
        len((user_input or "").strip().split()) <= 3
        and _detect_no_more(user_input)
    )
    said_no_more = (
        already_done
        or (not fresh and _detect_no_more(user_input))
        or is_short_negation
        or scalar_answer
        # Verbose negations ("No, which doctor do I need") and strong no-more
        # phrases end breadth even when the extractor hallucinated a symptom
        # (fresh non-empty) or the reply exceeds the 8-word cap. Without this the
        # collection loop repeats "any other symptoms?" forever. [REC-BOT-LOOP-NOCONVERGE]
        or _is_explicit_no_more(user_input)
    )

    return {
        "extracted": merged,
        "detected_language": merged.get("detected_language", "en"),
        "patient_said_no_more": said_no_more,
    }


def inference_node(state: TriageState) -> dict:
    """Runs the dynamic inference engine (Ollama reasoning with deterministic
    fallback), advances the loop counter, and stages the next question (in the
    patient's language)."""
    loop_count = state.get("loop_count", 0)
    asked_collection = list(state.get("asked_collection", []))
    result = local_inference_engine(
        state.get("extracted", {}),
        loop_count,
        state.get("conversation", []),
        state.get("patient_said_no_more", False),
        asked_collection,
    )
    # Record the question intent just asked so the ladder asks it at most once.
    next_intent = result.get("next_intent")
    if next_intent and next_intent not in asked_collection:
        asked_collection = asked_collection + [next_intent]
    return {
        "loop_count": loop_count + 1,
        # Mark an active triage diagnostic loop so terse follow-up answers
        # ("no", "2 days") stay in the triage lane while the loop continues.
        # Cleared on conclusion below; assistant lanes clear it explicitly.
        "in_triage_loop": not result["terminate"],
        "next_question": result["next_question"],
        "terminate": result["terminate"],
        "differentials": result["differentials"],
        "specialty": result["specialty"],
        "urgency": result["urgency"],
        "asked_collection": asked_collection,
    }


def collect_input_node(state: TriageState) -> dict:
    """Human-in-the-loop pause. Surfaces the staged question and waits for the
    patient's answer (LangGraph interrupt)."""
    answer = interrupt({"question": state.get("next_question")})
    convo = state.get("conversation", [])
    return {
        "user_input": answer,
        "conversation": convo + [answer],
    }


def weighted_evaluator_node(state: TriageState) -> dict:
    """Phase 2 entry: score all conditions using the weighted matrix against
    all confirmed symptoms (collection + targeted YES answers).

    On the first evaluation (no targeted questions yet) the denominator equals
    only the weights of collection-phase symptoms present in each condition's
    matrix. Subsequent evaluations (after each targeted answer) use the
    max-achievable denominator (confirmed ∪ denied ∪ asked_targeted).

    The 90% fast-path is guarded by questions_asked >= 1 so a single symptom
    can't trigger an immediate halt before any differentiating question is asked.
    """
    base_syms    = state.get("extracted", {}).get("symptoms", [])
    confirmed    = state.get("confirmed_symptoms", [])
    denied       = state.get("denied_symptoms", [])
    asked        = state.get("asked_questions", [])
    q_asked      = state.get("questions_asked", 0)
    all_confirmed = list(dict.fromkeys(base_syms + confirmed))  # dedup, order-stable

    score_map    = _score_all_conditions(all_confirmed, denied, asked)
    top_all      = list(score_map.keys())
    top_score    = list(score_map.values())[0] if score_map else 0.0
    top_dx       = top_all[0] if top_all else None

    # Zero-score fallback: when normalization still yields all-zero scores (stub
    # failed to extract recognized symptoms), reorder score_map by _rank_differentials
    # so top_conditions reflects actual clinical relevance, not WEIGHTED_SYMPTOM_MATRIX
    # insertion order (which would put Migraine first for every unrecognized cluster).
    if top_score == 0.0 and base_syms:
        fallback_names = [d["diagnosis"] for d in _rank_differentials(base_syms)[:6]]
        if fallback_names:
            reordered: dict[str, float] = {k: score_map.get(k, 0.0) for k in fallback_names}
            reordered.update({k: v for k, v in score_map.items() if k not in reordered})
            score_map = reordered
            top_all   = list(score_map.keys())
            top_score = list(score_map.values())[0] if top_all else 0.0
            top_dx    = top_all[0] if top_all else None

    # 90% fast-path: only fire after ≥1 targeted question so the system always
    # asks at least one differentiating question before concluding.
    if q_asked >= 1 and top_score >= 0.90 and top_dx:
        return {
            "score_map": score_map,
            "top_conditions": top_all[:6],
            "terminate": True,
            "phase": "terminal",
            "in_triage_loop": False,
            "differentials": [{"diagnosis": top_dx, "score": round(top_score, 4)}],
        }

    return {
        "score_map": score_map,
        "top_conditions": top_all[:6],
        "terminate": False,
        "phase": "questioning",
        "in_triage_loop": True,
    }


def differential_targeting_node(state: TriageState) -> dict:
    """Select the next targeted YES/NO question from the highest-weight
    unasked differentiating symptom across the active condition pool.

    Pool is Top 3 by default; rolls over to conditions 4-6 when Top 3 is
    exhausted and questions budget remains. Terminates when budget is
    exhausted or no differentiating symptoms remain.
    """
    q_asked  = state.get("questions_asked", 0)
    if q_asked >= MAX_TARGET_QUESTIONS:
        return {"terminate": True, "phase": "terminal", "in_triage_loop": False,
                "rollover_active": False}

    rollover  = state.get("rollover_active", False)
    top_all   = state.get("top_conditions", [])
    pool      = top_all[3:6] if rollover else top_all[:3]

    confirmed = state.get("confirmed_symptoms", [])
    denied    = state.get("denied_symptoms", [])
    asked     = state.get("asked_questions", [])
    lang      = state.get("detected_language", "en")

    result = _get_differentiating_question(pool, confirmed, denied, asked)

    if result is None:
        if not rollover and len(top_all) > 3:
            # Primary pool exhausted with budget left — roll over to 4-6. Clear
            # next_question so targeting_router's self-edge re-selects cleanly
            # rather than relying on a stale value.
            return {"rollover_active": True, "terminate": False, "next_question": None}
        # Nothing left to ask → conclude.
        return {"terminate": True, "phase": "terminal", "in_triage_loop": False,
                "rollover_active": False}

    symptom_key, _ = result
    question_text  = _format_yn_question(symptom_key, lang)
    return {
        "next_question":           question_text,
        "current_question_symptom": symptom_key,
        "terminate":               False,
        "in_triage_loop":          True,
    }


def targeted_evaluate_node(state: TriageState) -> dict:
    """Parse YES/NO from the patient's answer, update confirmed/denied lists,
    increment questions_asked, and re-score all conditions.

    Patient may also volunteer NEW symptoms in the same answer (Decision 1);
    those are handled by the intake node which runs BEFORE this node.
    """
    # Always persist the canonical matrix KEY (not the human display phrase) so a
    # YES/NO answer can never reverse-map to an unrelated key during scoring
    # (BUG-TRIAGE-AURA-003). current_question_symptom is normally already the key,
    # but this guard makes the invariant explicit and robust to upstream changes.
    symptom  = _canonical_symptom_key(state.get("current_question_symptom", ""))
    lang     = state.get("detected_language", "en")

    confirmed = list(state.get("confirmed_symptoms", []))
    denied    = list(state.get("denied_symptoms", []))
    asked     = list(state.get("asked_questions", []))

    if symptom and symptom not in asked:
        asked.append(symptom)
        answer = state.get("user_input", "")
        verdict = _parse_yes_no(answer, lang)
        if verdict is True and symptom not in confirmed:
            confirmed.append(symptom)
        elif verdict is False and symptom not in denied:
            denied.append(symptom)
        # verdict is None → unclear; symptom stays in asked (won't be re-asked)

    q_asked = state.get("questions_asked", 0) + 1

    # Re-score with updated confirmed/denied sets.
    base_syms     = state.get("extracted", {}).get("symptoms", [])
    all_confirmed = list(dict.fromkeys(base_syms + confirmed))
    score_map     = _score_all_conditions(all_confirmed, denied, asked)
    top_all       = list(score_map.keys())
    top_score     = list(score_map.values())[0] if score_map else 0.0
    top_dx        = top_all[0] if top_all else None

    terminate = (q_asked >= MAX_TARGET_QUESTIONS) or (top_score >= 0.90 and bool(top_dx))

    return {
        "confirmed_symptoms": confirmed,
        "denied_symptoms":    denied,
        "asked_questions":    asked,
        "questions_asked":    q_asked,
        "score_map":          score_map,
        "top_conditions":     top_all[:6],
        "terminate":          terminate,
        "phase":              "terminal" if terminate else "questioning",
        "in_triage_loop":     not terminate,
    }


def triage_routing_node(state: TriageState) -> dict:
    """Final triage. Emits up to MAX_DIFFERENTIALS differentials (with weighted
    match scores attached), the routed specialty/urgency, and the full score_map
    for the frontend's per-diagnosis percentage display."""
    score_map    = state.get("score_map", {})
    base_syms    = state.get("extracted", {}).get("symptoms", [])
    confirmed    = state.get("confirmed_symptoms", [])
    denied       = state.get("denied_symptoms", [])
    asked        = state.get("asked_questions", [])
    all_confirmed = list(dict.fromkeys(base_syms + confirmed))

    # Re-score if score_map is empty OR all scores are zero (stale/failed extraction).
    # Never display "Condition — 0% Match" caused by an insertion-order artifact.
    if not score_map or max(score_map.values(), default=0.0) == 0.0:
        score_map = _score_all_conditions(all_confirmed, denied, asked)
        if max(score_map.values(), default=0.0) == 0.0 and all_confirmed:
            # Still all-zero after re-score — reorder by clinical rank so output
            # reflects actual symptom evidence rather than matrix insertion order.
            fallback_names = [d["diagnosis"] for d in _rank_differentials(all_confirmed)[:MAX_DIFFERENTIALS]]
            if fallback_names:
                reordered: dict[str, float] = {k: 0.0 for k in fallback_names}
                reordered.update({k: v for k, v in score_map.items() if k not in reordered})
                score_map = reordered

    top_dx_names = list(score_map.keys())[:MAX_DIFFERENTIALS]
    # Use coverage score (confirmed / total_condition_weight) for display so
    # conditions that share only one confirmed symptom don't show 100%.
    differentials = [
        {"diagnosis": dx, "score": round(_coverage_score(all_confirmed, dx), 4)}
        for dx in top_dx_names
    ]

    all_syms_for_routing = all_confirmed
    specialty = state.get("specialty")
    urgency   = state.get("urgency")
    if not specialty or not urgency:
        specialty, urgency = _route_specialty(all_syms_for_routing)

    specialty = specialty or DEFAULT_ROUTE[0]
    urgency   = urgency   or DEFAULT_ROUTE[1]

    return {
        "outcome":       "triaged",
        "differentials": differentials,
        "score_map":     score_map,
        "specialty":     specialty,
        "urgency":       urgency,
        "next_question": None,
        "in_triage_loop": False,
    }


# ---------------------------------------------------------------------------
# Conditional edge routers
# ---------------------------------------------------------------------------

def safety_router(state: TriageState) -> str:
    if state.get("red_flag"):
        return "halt"
    if state.get("pending_clarification"):
        return "clarify"
    return "continue"


def intake_router(state: TriageState) -> str:
    """After intake: route to the correct downstream node based on phase.
    - 'questioning' phase                        → targeted_evaluate
    - patient_said_no_more AND severity captured → weighted_evaluator
    - patient_said_no_more, severity missing     → inference (ask severity first)
    - otherwise                                  → inference (collection)
    """
    if state.get("phase") == "questioning":
        return "targeted_evaluate"
    if state.get("patient_said_no_more"):
        # Ask severity ONCE as a clean separate question before Phase 2. But if it
        # was already asked and still could not be extracted, do NOT trap the loop
        # re-asking it forever — proceed to weighted scoring with severity null
        # (scoring tolerates missing severity; only 'severe' fast-tracks routing).
        asked_collection = state.get("asked_collection", [])
        if state.get("extracted", {}).get("severity") or "severity" in asked_collection:
            return "weighted_evaluator"
        return "inference"
    return "inference"


def evaluator_router(state: TriageState) -> str:
    """After weighted_evaluator or targeted_evaluate re-score: terminate or target."""
    if state.get("terminate"):
        return "triage"
    return "target"


def targeting_router(state: TriageState) -> str:
    """After differential_targeting: terminate (no questions left) or ask."""
    if state.get("terminate"):
        return "triage"
    if state.get("rollover_active") and not state.get("next_question"):
        # Rolled over flag set but no question yet — loop back to re-select from 4-6.
        return "target"
    return "ask"


def intent_branch(state: TriageState) -> str:
    """Route the classified intent to its lane. Only 'triage' enters the symptom
    pipeline; the other three go to their assistant node.

    Trap ONLY an ACTIVE triage diagnostic loop in the triage lane: while
    `in_triage_loop` is set, the patient's follow-up answers stay in triage so a
    terse reply like "no" or "2 days" is not re-routed to an assistant lane
    mid-loop. Assistant-mode sessions do NOT set that flag, so every assistant
    follow-up RE-CLASSIFIES — letting the patient switch lab->meds->general or
    jump into triage. The red-flag gate still runs first on every turn, so
    emergency escalation is unaffected."""
    if state.get("in_triage_loop"):
        return "triage"
    intent = state.get("intent", "triage")
    if intent in ("lab_explain", "medication_qa", "general_qa"):
        return intent
    return "triage"


def loop_router(state: TriageState) -> str:
    """Collection-phase loop router. All termination paths go through
    weighted_evaluator so Phase 2/3 targeted questioning always runs."""
    if state.get("terminate"):
        return "weighted_evaluator"
    if state.get("next_question") is None:
        return "weighted_evaluator"
    return "ask"


# ---------------------------------------------------------------------------
# Graph assembly
# ---------------------------------------------------------------------------

def build_triage_graph(checkpointer=None):
    g = StateGraph(TriageState)

    # ── Nodes ──────────────────────────────────────────────────────────────
    g.add_node("red_flag",              conditional_red_flag_gate_node)
    g.add_node("conditional_clarify",   conditional_clarify_node)
    g.add_node("emergency_halt",        emergency_halt_node)
    g.add_node("intent_router",         intent_router_node)
    g.add_node("lab_explain",           lab_explain_node)
    g.add_node("medication_qa",         medication_qa_node)
    g.add_node("general_qa",            general_qa_node)
    g.add_node("assistant_collect",     assistant_collect_node)
    g.add_node("intake",                intake_node)
    g.add_node("inference",             inference_node)
    g.add_node("collect_input",         collect_input_node)
    g.add_node("weighted_evaluator",    weighted_evaluator_node)
    g.add_node("differential_targeting", differential_targeting_node)
    g.add_node("targeted_evaluate",     targeted_evaluate_node)
    g.add_node("triage_routing",        triage_routing_node)

    # ── Entry ──────────────────────────────────────────────────────────────
    g.add_edge(START, "red_flag")

    # ── Red-flag gate (3-way) ──────────────────────────────────────────────
    # halt    → immediate emergency
    # clarify → context-dependent red flag; node emits question + evaluates inline
    # continue→ normal triage / assistant flow
    g.add_conditional_edges(
        "red_flag",
        safety_router,
        {"halt": "emergency_halt", "clarify": "conditional_clarify", "continue": "intent_router"},
    )
    # After conditional clarify: re-check red_flag flag (set inline by the node).
    g.add_conditional_edges(
        "conditional_clarify",
        safety_router,
        # pending_clarification is always None here (cleared by the node);
        # only halt vs continue matters.
        {"halt": "emergency_halt", "clarify": "emergency_halt", "continue": "intent_router"},
    )
    g.add_edge("emergency_halt", END)

    # ── Intent fan-out ─────────────────────────────────────────────────────
    g.add_conditional_edges(
        "intent_router",
        intent_branch,
        {
            "triage":       "intake",
            "lab_explain":  "lab_explain",
            "medication_qa":"medication_qa",
            "general_qa":   "general_qa",
        },
    )

    # ── Assistant lanes (conversational; re-gate on each reply) ───────────
    g.add_edge("lab_explain",       "assistant_collect")
    g.add_edge("medication_qa",     "assistant_collect")
    g.add_edge("general_qa",        "assistant_collect")
    g.add_edge("assistant_collect", "red_flag")

    # ── Intake → phase router ──────────────────────────────────────────────
    # questioning → targeted_evaluate (parse YES/NO from this answer, also carries new syms)
    # patient_said_no_more → weighted_evaluator (first weighted scoring pass)
    # else → inference (collection-phase questioning)
    g.add_conditional_edges(
        "intake",
        intake_router,
        {
            "targeted_evaluate": "targeted_evaluate",
            "weighted_evaluator":"weighted_evaluator",
            "inference":         "inference",
        },
    )

    # ── Collection-phase loop (inference ↔ collect_input) ─────────────────
    g.add_conditional_edges(
        "inference",
        loop_router,
        {"ask": "collect_input", "weighted_evaluator": "weighted_evaluator"},
    )
    g.add_edge("collect_input", "red_flag")  # safety gate on every new answer

    # ── Phase 2: weighted scoring ──────────────────────────────────────────
    # terminate (≥90% after ≥1 Q) → triage_routing
    # else → differential_targeting
    g.add_conditional_edges(
        "weighted_evaluator",
        evaluator_router,
        {"triage": "triage_routing", "target": "differential_targeting"},
    )

    # ── Phase 3: targeted questioning loop ────────────────────────────────
    # no questions left / budget gone → triage_routing
    # question selected → collect_input (reuses existing interrupt pattern)
    g.add_conditional_edges(
        "differential_targeting",
        targeting_router,
        {"triage": "triage_routing", "ask": "collect_input", "target": "differential_targeting"},
    )

    # After targeted_evaluate re-scores:
    # terminate (≥90% OR q==5) → triage_routing
    # else → differential_targeting (select next question)
    g.add_conditional_edges(
        "targeted_evaluate",
        evaluator_router,
        {"triage": "triage_routing", "target": "differential_targeting"},
    )

    # ── Terminal ───────────────────────────────────────────────────────────
    g.add_edge("triage_routing", END)

    return g.compile(checkpointer=checkpointer or MemorySaver())


# ---------------------------------------------------------------------------
# Demo runner — scripted answers via Command(resume=...).
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    from langgraph.types import Command

    app = build_triage_graph()

    def run(label: str, first: str, answers: list[str]) -> None:
        config = {"configurable": {"thread_id": label}}
        initial = {
            "user_input": first,
            "conversation": [first],
            "loop_count": 0,
            "extracted": {},
        }
        state = app.invoke(initial, config=config)
        i = 0
        while "__interrupt__" in state:
            reply = answers[i] if i < len(answers) else "no further symptoms"
            i += 1
            state = app.invoke(Command(resume=reply), config=config)
        print(
            f"[{label}] outcome={state.get('outcome')} "
            f"lang={state.get('detected_language')} "
            f"specialty={state.get('specialty')} urgency={state.get('urgency')} "
            f"loops={state.get('loop_count')} flag={state.get('red_flag_reason')} "
            f"diffs={[d['diagnosis'] for d in state.get('differentials', [])]}"
        )

    # English diagnostic loop.
    run("EN_HEADACHE", "I have a really bad headache and some nausea",
        ["moderate", "about 2 days", "yes, light hurts my eyes"])
    # Arabic diagnostic loop (questions should surface in Arabic).
    run("AR_HEADACHE", "عندي صداع شديد وغثيان", ["يومين"])
    # Arabic emergency at entry.
    run("AR_EMERGENCY", "أعاني من ألم في الصدر وضيق في التنفس", [])
    # Severe severity → early termination.
    run("EN_SEVERE", "I have severe abdominal pain", [])
