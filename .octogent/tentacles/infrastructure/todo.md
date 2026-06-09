# Infrastructure — Open Items

- [x] Fix ios-build.yml plist step: strip whitespace before base64 --decode (macOS BSD strict) + empty-file guard. Root cause: corrupt/wrapped secret — re-uploaded clean.
- [x] Fix ios-build.yml: pin macos-15 (Xcode 16, pods need Swift 6) + archive via xcodebuild directly with CODE_SIGNING_ALLOWED=NO to bypass Flutter's Dev-Team gate. (macos-14/Xcode15 too old: Swift 6 syntax errors.)
- [x] DoctorBot down (Kuma) + patient chat "unable to run a structured triage". Root cause: docker-compose.yml backend `environment:` never forwarded the LLM router keys (CEREBRAS/GROQ/GOOGLE_AI/SAMBANOVA/OPENROUTER_API_KEYS) — present in server .env but not passed to container → LLMRouter built 0 buckets → throws → llm=null → /api/chat/ai-health 503.
      Fix: added the 5 *_API_KEYS + OLLAMA_ORACLE_* to backend (+ backend-staging) env block; recreated backend. ai-health=200, 6 buckets healthy.
- [ ] FOLLOW-UP: on-prem GPU triage engine tunnel triage.medime.dev returns HTTP 530 (Cloudflare origin down — home RTX box offline). PHI-aware tier-3 only; non-blocking now that cloud router tier is live. Restore cloudflared on home host when available. Also OLLAMA_ORACLE_URL=http://ollama:11434 points at a non-existent compose service (dead bucket) — repoint or drop.
