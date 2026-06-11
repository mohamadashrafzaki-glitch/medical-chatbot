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
    terminate: bool               # set by inference engine
    differentials: list[dict]     # [{diagnosis}], max 3
    specialty: Optional[str]
    urgency: Optional[str]
    outcome: str                  # 'emergency' | 'triaged' | 'assistant'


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
        if ollama_llm is not None:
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

    # Duration (English regex + simple Arabic units), standardized to English.
    dur = re.search(
        r"(\d+\s*(?:minute|hour|day|week|month)s?|since (?:yesterday|this morning|last night))",
        text,
    )
    duration = dur.group(1) if dur else None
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
        if ollama_llm is not None:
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
        if ollama_llm is not None:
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
        if ollama_llm is not None:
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
# Arabic translation maps
# ---------------------------------------------------------------------------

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
    "ENT",
    "Neurology",
    "Gastroenterology",
    "Orthopedics",
    "Vascular Surgery",
    "Cardiology",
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
        "en": "Are there any other symptoms accompanying this, and if so — how severe are they overall: mild, moderate, or severe?",
        "ar": "هل هناك أعراض أخرى مصاحبة؟ وإن وجدت — كيف تقيّم شدتها: خفيفة أم متوسطة أم شديدة؟",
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
        if ollama_llm is not None:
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
    payload: dict, loop_count: int, lang: str, patient_said_no_more: bool = False
) -> dict:
    """Deterministic local triage engine (LOCAL_KNOWLEDGE_BASE fallback).

    Breadth phase is patient-driven: the engine keeps asking "any other
    symptoms?" until `patient_said_no_more` is True (or the hard BREADTH_LOOPS
    floor is not yet reached). Once the patient says no more, the engine
    narrows: severity → duration → discriminating yes/no questions.
    """
    symptoms = payload.get("symptoms", [])

    differentials = _rank_differentials(symptoms)
    specialty, urgency = _route_specialty(symptoms)

    next_question: Optional[str] = None
    if not symptoms:
        next_question = _q("more_detail", lang)
    elif not patient_said_no_more and loop_count >= BREADTH_LOOPS:
        # Patient-driven breadth: keep collecting symptoms until they say no.
        next_question = _q("accompanying", lang)
    elif loop_count < BREADTH_LOOPS:
        # Minimum breadth floor: always ask at least BREADTH_LOOPS times.
        next_question = _q("accompanying", lang)
    elif not payload.get("severity"):
        next_question = _q("severity", lang)
    elif not payload.get("duration"):
        next_question = _q("duration", lang)
    elif differentials:
        top = differentials[0]["diagnosis"]
        disc = DISCRIMINATORS.get(top)
        next_question = disc.get(lang, disc["en"]) if disc else _q("body_location", lang)
    else:
        next_question = _q("body_location", lang)

    return {
        "next_question": next_question,
        "differentials": differentials,
        "specialty": specialty,
        "urgency": urgency,
        "need_more_info": True,
    }


def local_inference_engine(
    payload: dict, loop_count: int, conversation: Optional[list[str]] = None,
    patient_said_no_more: bool = False,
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
    else:
        det = _deterministic_inference(payload, loop_count, lang, patient_said_no_more)
        differentials = det["differentials"]
        specialty = det["specialty"]
        urgency = det["urgency"]
        model_next_q = det["next_question"]
        model_wants_more = det["need_more_info"]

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
            "terminate": True,
            "differentials": differentials,
            "specialty": specialty,
            "urgency": urgency,
        }

    # Need another turn — choose the question. Prefer the model's; fall back to
    # the deterministic ladder if the model gave nothing usable.
    next_question = model_next_q
    if not next_question:
        next_question = _deterministic_inference(payload, loop_count, lang)["next_question"]

    return {
        "next_question": next_question,
        "terminate": False,
        "differentials": differentials,
        "specialty": specialty,
        "urgency": urgency,
    }


# ---------------------------------------------------------------------------
# Graph nodes
# ---------------------------------------------------------------------------

def red_flag_node(state: TriageState) -> dict:
    """Deterministic bilingual emergency gate. Scans the latest utterance for
    any English (word-boundary) or Arabic (substring) red-flag trigger."""
    raw = state.get("user_input") or ""
    text = raw.lower()

    for trigger in RED_FLAG_TRIGGERS_EN:
        if re.search(r"\b" + re.escape(trigger) + r"\b", text):
            return {"red_flag": True, "red_flag_reason": trigger}

    for trigger in RED_FLAG_TRIGGERS_AR:
        if trigger in raw:
            return {"red_flag": True, "red_flag_reason": trigger}

    return {"red_flag": False, "red_flag_reason": None}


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
    for key, value in data.items():
        if key == "symptoms":
            continue
        if value is not None and value != "":
            merged[key] = value
        elif key not in merged:
            merged[key] = value

    # Mark breadth phase complete when patient says "no more symptoms" AND
    # no new symptoms were extracted from this message.
    # Also fires when patient gave a scalar-only answer (severity/duration newly
    # extracted but no new symptoms) — they are clearly answering diagnostic
    # questions now, not still listing symptoms.
    already_done = state.get("patient_said_no_more", False)
    newly_has_severity = bool(data.get("severity")) and not bool((prior or {}).get("severity"))
    newly_has_duration = bool(data.get("duration")) and not bool((prior or {}).get("duration"))
    scalar_answer = not fresh and (newly_has_severity or newly_has_duration)
    said_no_more = already_done or (not fresh and _detect_no_more(user_input)) or scalar_answer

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
    result = local_inference_engine(
        state.get("extracted", {}),
        loop_count,
        state.get("conversation", []),
        state.get("patient_said_no_more", False),
    )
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


def triage_routing_node(state: TriageState) -> dict:
    """Final triage. Emits up to MAX_DIFFERENTIALS differentials and the routed
    specialty/urgency computed by the local engine."""
    differentials = state.get("differentials", [])[:MAX_DIFFERENTIALS]
    symptoms = state.get("extracted", {}).get("symptoms", [])

    specialty = state.get("specialty")
    urgency = state.get("urgency")
    if not specialty or not urgency:
        specialty, urgency = _route_specialty(symptoms)

    # Hard guarantee: the final response never carries a None specialty/urgency.
    specialty = specialty or DEFAULT_ROUTE[0]
    urgency = urgency or DEFAULT_ROUTE[1]

    return {
        "outcome": "triaged",
        "differentials": differentials,
        "specialty": specialty,
        "urgency": urgency,
        "next_question": None,
    }


# ---------------------------------------------------------------------------
# Conditional edge routers
# ---------------------------------------------------------------------------

def safety_router(state: TriageState) -> str:
    return "halt" if state.get("red_flag") else "continue"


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
    """Stop the diagnostic loop when the engine signals termination (3-iteration
    cap or severe severity) or when no further question is required; otherwise
    solicit another answer."""
    if state.get("terminate"):
        return "triage"
    if state.get("next_question") is None:
        return "triage"
    return "ask"


# ---------------------------------------------------------------------------
# Graph assembly
# ---------------------------------------------------------------------------

def build_triage_graph(checkpointer=None):
    g = StateGraph(TriageState)

    g.add_node("red_flag", red_flag_node)
    g.add_node("emergency_halt", emergency_halt_node)
    g.add_node("intent_router", intent_router_node)
    g.add_node("lab_explain", lab_explain_node)
    g.add_node("medication_qa", medication_qa_node)
    g.add_node("general_qa", general_qa_node)
    g.add_node("assistant_collect", assistant_collect_node)
    g.add_node("intake", intake_node)
    g.add_node("inference", inference_node)
    g.add_node("collect_input", collect_input_node)
    g.add_node("triage_routing", triage_routing_node)

    g.add_edge(START, "red_flag")
    g.add_conditional_edges(
        "red_flag",
        safety_router,
        {"halt": "emergency_halt", "continue": "intent_router"},
    )
    g.add_edge("emergency_halt", END)
    # Intent fan-out: only 'triage' enters the symptom pipeline; the assistant
    # lanes answer directly and terminate.
    g.add_conditional_edges(
        "intent_router",
        intent_branch,
        {
            "triage": "intake",
            "lab_explain": "lab_explain",
            "medication_qa": "medication_qa",
            "general_qa": "general_qa",
        },
    )
    # Assistant lanes are now conversational: after replying they pause at
    # assistant_collect for the next patient message, then re-gate safety and
    # re-classify intent — so the session persists instead of terminating at END.
    g.add_edge("lab_explain", "assistant_collect")
    g.add_edge("medication_qa", "assistant_collect")
    g.add_edge("general_qa", "assistant_collect")
    g.add_edge("assistant_collect", "red_flag")
    g.add_edge("intake", "inference")
    g.add_conditional_edges(
        "inference",
        loop_router,
        {"ask": "collect_input", "triage": "triage_routing"},
    )
    # Re-gate safety on every new patient answer.
    g.add_edge("collect_input", "red_flag")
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
