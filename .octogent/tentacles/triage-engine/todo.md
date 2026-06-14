# Todo

- [x] [BOT-NLP-CASCADE-001] Engine NLP provider cascade so Tier 2 == Tier 1 workflow. triage_graph.py: each _build_* node (extractor, classifier, reasoner, assistant, summarizer) tries providers in order — (1) local Ollama (existing), (2) OpenAI-compatible API via langchain_openai.ChatOpenAI (NEW, env FALLBACK_OPENAI_BASE_URL/API_KEY/MODEL; skip tier if unset), (3) deterministic stub (existing). Keep .with_structured_output schema + deterministic graph (red_flag, differentials, routing) UNCHANGED. requirements.txt: add langchain-openai. Populate CONTEXT.md.
- [x] [BOT-REDFLAG-002] Add hematemesis/hemoptysis to RED_FLAG_TRIGGERS_EN (vomiting/puking/coughing blood, blood in vomit/stool) + RED_FLAG_TRIGGERS_AR (قيء دم، تقيؤ دم، دم في القيء، سعال مصحوب بدم) in triage_graph.py. Deterministic gate must catch "puking blood".

- [x] [DEPLOY-ENGINE-001] Containerize engine so it is always-on (replaces dead home-GPU ngrok tunnel triage.medime.dev=530). Added `triage-engine/Dockerfile` (python:3.12-slim, pip install requirements.txt, uvicorn server:app :8000, TRIAGE_CHECKPOINT_DB=/data). Graph already emits <=3 differentials + specialty + book_specialty (FEAT-BOT-001). DEPENDS_ON: infrastructure DEPLOY-ENGINE-002 wires it into compose + pulls llama3.1:8b.

- [x] [BOT-003] Add POST /summarize (Ollama llama3.1) in server.py: transcript + optional patient context -> structured bilingual {title, key_topics, advice_given, red_flags}, non-diagnostic. Heuristic fallback when Ollama down. Summary prompt helper may live in triage_graph.py.

- [x] [BOT-002] Assistant lanes stuck + no memory. `triage_graph.py` + `server.py`. Route assistant lanes through assistant_collect interrupt then back to red_flag (stop terminating at END) so sessions persist + resume per turn. Thread full conversation history into assistant prompt for memory. Re-classify intent each turn in assistant mode (flag-gated triage trap, not blanket loop_count>0). server.py: return status=assistant+assistant_text on paused assistant turn.

- [x] [FEAT-BOT-001] Medical assistant upgrade (PREREQUISITE). `triage_graph.py` + `server.py`.
  Add `intent_router` node after `red_flag`: classify turn → triage|lab_explain|medication_qa|general_qa.
  Replace deterministic LOCAL_KNOWLEDGE_BASE + fixed question ladder with Ollama differential reasoning + dynamic next-question (variable loop, no fixed breadth→severity→duration). Add lab/med/general assistant nodes using clinician-assistant prompt (lift extraction-only gag for these branches) consuming new optional `TriageRequest.context` (patient meds + released labs). Non-diagnostic disclaimer on lab/med replies. KEEP red_flag deterministic gate first/untouched — LLM never owns emergencies.

- [x] [BUG-BOT-REPEAT-001] Chatbot repeats same questions — triage_graph.py two changes: (1) intake_node: extend said_no_more condition to also fire when `not fresh` AND (severity OR duration newly extracted this turn) — stops breadth loop when patient answers scalar diagnostic questions. (2) QUESTION_BANK["accompanying"]: merge severity into breadth question — en: "Are there any other symptoms accompanying this, and if so — how severe are they overall: mild, moderate, or severe?" / ar: "هل هناك أعراض أخرى مصاحبة؟ وإن وجدت — كيف تقيّم شدتها: خفيفة أم متوسطة أم شديدة؟"

- [x] [BOT-FUSED-005]

- [x] [BUG-TRIAGE-ONCOLOGY-001] Weight-loss / nocturia fused-index mis-routes to Oncology/Neurology.
  triage_graph.py THREE changes:
  (1) CURATED_OVERRIDES: add "polydipsia","polyuria","frequent urination","nocturia","weight loss",
      "excessive thirst" -> ("Endocrinology","semi-urgent").
  (2) _route_specialty: set curated_hit=False per phrase; when any CURATED_OVERRIDE matches, append
      candidate and `continue` (skip fused loop for that phrase).
  (3) _SPECIALTY_PRIORITY: insert "Endocrinology" before "General Practice".

- [ ] [BUG-TRIAGE-SCORE-001] Fix weighted scoring phrase normalization + zero-score fallback (Migraine 0% bug).
  triage_graph.py FOUR changes:
  (1) _extract_stub: add stem_triggers dict for endocrine symptoms — maps "thirst*","urinat*","blurry",
      "tired","weight loss","losing weight","lost.*kg","nocturia","polydipsia","polyuria" to canonical
      matrix keys. Also fix "fatigue" miss ("tired" → "fatigue").
  (2) Add _ALL_MATRIX_KEYS + _normalize_to_matrix_key(phrase) after WEIGHTED_SYMPTOM_MATRIX: word-boundary
      substring match of extracted phrase against all matrix keys → returns matching canonical keys.
      Modify _weighted_score to normalize confirmed/denied/asked_targeted through this helper before
      scoring — fixes 0% when LLM outputs "excessive thirst" instead of "thirst".
  (3) intake_node scalar_answer: guard with state.get("loop_count",0) >= 1 so a first-message
      containing duration ("3 weeks") with no extracted symptoms does not prematurely jump to Phase 3.
  (4) weighted_evaluator_node: when top_score==0.0, reorder score_map keys by _rank_differentials(base_syms)
      so top_conditions reflects clinical relevance not WEIGHTED_SYMPTOM_MATRIX insertion order.
      triage_routing_node: re-score when max(score_map.values())==0.0 (not just empty); apply same
      _rank_differentials reorder fallback so patient never sees "Migraine — 0% Match".

- [x] [BUG-TRIAGE-DX-001] No differentials + wrong intent fallback for endocrine symptom cluster.
  triage_graph.py TWO changes:
  (1) LOCAL_KNOWLEDGE_BASE: add entries for "polydipsia", "polyuria", "thirst", "frequent urination",
      "nocturia", "blurry vision", "unexplained weight loss" — each mapping to
      differentials: ["Type 2 Diabetes Mellitus", "Diabetes Insipidus"], specialty: "Endocrinology",
      urgency: "semi-urgent". Augment existing "fatigue" entry to include "Type 2 Diabetes Mellitus"
      and "Hypothyroidism" in its differentials list.
  (2) _INTENT_KEYWORDS_TRIAGE_EN: add "thirst", "thirsty", "urinat", "tired", "vision",
      "weight loss", "losing weight". _INTENT_KEYWORDS_TRIAGE_AR: add "عطش", "تبول",
      "إرهاق", "رؤية", "فقدان الوزن". Ensures deterministic stub correctly routes
      endocrine symptom descriptions into the triage lane instead of general_qa. Integrate fused triage tables into deterministic routing. triage_graph.py ONLY. Load datasets/fused_symptom_index.csv at startup -> {symptom_lower: specialty}; overlay CURATED_OVERRIDES (intermittent claudication->Vascular Surgery/semi-urgent, bradycardia->Cardiology/semi-urgent, pedal edema->Cardiology/semi-urgent). Add Cardiology + Vascular Surgery to _SPECIALTY_PRIORITY. _route_specialty matches extracted phrases vs index (substring, case-insensitive), override wins, else DEFAULT_ROUTE. Graceful: CSV missing -> keep legacy LOCAL_KNOWLEDGE_BASE + overrides (never crash). red_flag gate + LLM reasoner UNCHANGED. Add test_cardiology_routing.py.

- [ ] [BUG-TRIAGE-REDFLAG-001] CRITICAL clinical safety: chest pain + diaphoresis NOT escalated. triage_graph.py CONDITIONAL_RED_FLAG_DICTIONARY chest-pain entry: confirmation_triggers_en (~2768) lacks diaphoresis. Add 'diaphoresis','sweating','cold sweat','clammy','perspiration' (EN) + 'تعرق','عرق بارد','تعرق غزير' (AR) to chest-pain confirmation triggers so an ACS presentation (chest pain + diaphoresis) fires emergency_halt → outcome=emergency, specialty='Emergency Department', urgency='immediate' ('Call now'). Add test: chest pain + diaphoresis → outcome=emergency.

- [ ] [BUG-TRIAGE-ROUTE-002] Specialty priority inverted: _SPECIALTY_PRIORITY (~2092) ranks Neurology(idx 1) above Cardiology(idx 4), so min()-by-rank routes chest pain + headache → Neurology. Reorder so high-acuity Cardiology + Vascular Surgery outrank Neurology (or weight by symptom acuity). Test: chest pain + headache → Cardiology. DEPENDS_ON: BUG-TRIAGE-REDFLAG-001 (same file).

- [ ] [BUG-TRIAGE-AURA-003] Self-contamination → Neurology drift. collect_input_node (~3143) stores the follow-up DISPLAY phrase ("visual disturbances or aura before symptoms") into confirmed_symptoms, then _normalize_to_matrix_key (~1693) word-boundary re-maps it to canonical key 'aura' → LOCAL_KNOWLEDGE_BASE hardcodes Neurology. FIX: store the canonical current_question_symptom KEY (not the display phrase) when appending YES answers to confirmed_symptoms. Test: aura-question YES with chest-pain present does NOT force Neurology. DEPENDS_ON: BUG-TRIAGE-ROUTE-002 (same file).
