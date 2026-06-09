# triage-engine

Server-deployed **LangGraph symptom-triage state machine** — the DoctorBot brain.
A safety-first, bilingual (EN/AR) conversational triage graph exposed over HTTP.

## Purpose
`triage_graph.py` builds a LangGraph state machine: a deterministic red-flag
emergency gate runs on every turn, then an intent router fans out into four
lanes (`triage`, `lab_explain`, `medication_qa`, `general_qa`). Only the triage
lane runs the symptom diagnostic loop (breadth-then-depth, `MAX_LOOPS`,
`LOCAL_KNOWLEDGE_BASE` differentials, specialty routing). `server.py` (FastAPI,
`:8000`) wraps the compiled graph; the Node backend proxies patient chat to it
via `POST /chat/triage` authenticated with the `X-Triage-Key` header.

## NLP provider cascade
Each NLP node (extractor, classifier, assistant, summarizer, optional reasoner)
resolves a provider PER CALL in this order:
1. **Local Ollama** (`langchain_ollama.ChatOllama`)
2. **Free OpenAI-compatible API** (e.g. Cerebras/Groq via `langchain_openai`)
3. **Deterministic stub** (keyword/regex/heuristic) — final fallback, always present

Any provider failure (ImportError at build time, or invoke exception at call
time) cascades to the next; the graph runs with **zero LLM providers configured**.
The **deterministic graph logic is never LLM-owned**: the red-flag gate,
differentials, specialty routing, and `MAX_LOOPS` are pure Python and immune to
model hallucination/refusal.

## Key files
- `triage_graph.py` — graph, nodes, NLP provider cascade, knowledge base
- `server.py` — FastAPI app (`:8000`), `/chat/triage`, session checkpointing
- `Dockerfile` — container image
- `requirements.txt` — Python deps (LangGraph, langchain-ollama, langchain-openai)

## Environment variables
- `OLLAMA_BASE_URL`, `OLLAMA_MODEL` — local Ollama (Tier-1)
- `FALLBACK_OPENAI_BASE_URL`, `FALLBACK_OPENAI_API_KEY`, `FALLBACK_OPENAI_MODEL` — Tier-2 OpenAI-compatible fallback
- `TRIAGE_SHARED_KEY` — shared secret for the `X-Triage-Key` backend proxy auth
- `TRIAGE_CHECKPOINT_DB` — SQLite path for LangGraph session checkpoints
- `TRIAGE_LLM_REASONING` — `1` opts the triage loop into the LLM reasoner (off by default; deterministic engine otherwise)

## Deploy model
In-stack `docker-compose` `triage-engine` + `ollama` services run on the droplet
(primary). The home-PC named Cloudflare tunnel `triage.medime.dev` is the
emergency Tier-3 fallback endpoint.
