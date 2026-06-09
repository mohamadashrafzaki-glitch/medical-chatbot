# MediMe Triage Engine — LangGraph symptom-triage state machine served by FastAPI.
# AI (Ollama) is sandboxed to entity extraction; the deterministic graph decides
# the <=3 differentials, specialty, and booking signal. No cloud LLM.
FROM python:3.12-slim

WORKDIR /app

# Build deps for any wheels lacking a manylinux build; stripped after install.
RUN apt-get update \
    && apt-get install -y --no-install-recommends gcc \
    && rm -rf /var/lib/apt/lists/*

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY . .

# Durable LangGraph checkpoint store lives on a mounted volume (see compose).
ENV TRIAGE_CHECKPOINT_DB=/data/triage_sessions.sqlite3

EXPOSE 8000
CMD ["uvicorn", "server:app", "--host", "0.0.0.0", "--port", "8000"]
