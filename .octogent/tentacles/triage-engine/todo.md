# Todo

- [x] [DEPLOY-ENGINE-001] Containerize engine so it is always-on (replaces dead home-GPU ngrok tunnel triage.medime.dev=530). Added `triage-engine/Dockerfile` (python:3.12-slim, pip install requirements.txt, uvicorn server:app :8000, TRIAGE_CHECKPOINT_DB=/data). Graph already emits <=3 differentials + specialty + book_specialty (FEAT-BOT-001). DEPENDS_ON: infrastructure DEPLOY-ENGINE-002 wires it into compose + pulls llama3.1:8b.

- [x] [BOT-003] Add POST /summarize (Ollama llama3.1) in server.py: transcript + optional patient context -> structured bilingual {title, key_topics, advice_given, red_flags}, non-diagnostic. Heuristic fallback when Ollama down. Summary prompt helper may live in triage_graph.py.

- [x] [BOT-002] Assistant lanes stuck + no memory. `triage_graph.py` + `server.py`. Route assistant lanes through assistant_collect interrupt then back to red_flag (stop terminating at END) so sessions persist + resume per turn. Thread full conversation history into assistant prompt for memory. Re-classify intent each turn in assistant mode (flag-gated triage trap, not blanket loop_count>0). server.py: return status=assistant+assistant_text on paused assistant turn.

- [x] [FEAT-BOT-001] Medical assistant upgrade (PREREQUISITE). `triage_graph.py` + `server.py`.
  Add `intent_router` node after `red_flag`: classify turn → triage|lab_explain|medication_qa|general_qa.
  Replace deterministic LOCAL_KNOWLEDGE_BASE + fixed question ladder with Ollama differential reasoning + dynamic next-question (variable loop, no fixed breadth→severity→duration). Add lab/med/general assistant nodes using clinician-assistant prompt (lift extraction-only gag for these branches) consuming new optional `TriageRequest.context` (patient meds + released labs). Non-diagnostic disclaimer on lab/med replies. KEEP red_flag deterministic gate first/untouched — LLM never owns emergencies.
