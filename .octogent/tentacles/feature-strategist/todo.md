# Feature Strategist — Open Items

- [x] [FEAT-STRAT-001] Capability mapping — read all backend routes, Flutter pages, and DB schema to build a complete map of what MediMe currently does. Output: capabilities inventory section in feature_proposals.md

- [x] [FEAT-STRAT-002] Gap analysis — compare MediMe's capabilities against competing medical platforms (patient portals, telemedicine apps, EHR systems). Identify the top 10 missing capabilities by patient and provider value.

- [x] [FEAT-STRAT-003] Feature proposals — for each identified gap, write a structured proposal: feature name, problem it solves, user story, API changes needed, UI surface, effort estimate (S/M/L), and revenue model (free/premium/enterprise). Minimum 10 proposals. Output: feature_proposals.md

- [x] [FEAT-STRAT-004] Prioritization matrix — rank all proposals by (patient value × feasibility) score. Produce a top-5 "build this sprint" shortlist with rationale. Append to feature_proposals.md

- [x] [FEAT-STRAT-005] Dispatch ready — for each top-5 feature, draft the Triage dispatch plan: which tentacle owns it, dependency chain, and atomic todo.md entry text. These are proposals only — Triage confirms before injection.

---

## Round 2 — Re-task (post-audit refresh, dispatched 2026-06-07)

Mandate: "Analyze the current application's codebase, core purpose, and existing capabilities. Brainstorm and propose high-value, innovative features that are currently missing but would serve as a major value-add to the platform." Round 1 proposals (feature_proposals.md, 44KB) are PRESERVED — append Round 2, do not overwrite.

- [x] [FEAT-STRAT-006] Re-scan capabilities — codebase changed since Round 1 (structural audit + 39 fixes applied: triage-engine dead Bayesian KB removed, file-service auth/path-traversal hardened, reschedule double-book guard, email-OTP rate-limit, web XSS escaping). Refresh the capabilities inventory to current `HEAD` state.

- [x] [FEAT-STRAT-007] Delta gap analysis — diff Round-1 proposals against what now exists; mark any proposal already shipped, then identify NEW gaps surfaced by the audit (e.g. staff has no subscription-tier endpoint; file-service download/delete have no backend proxy; triage now uses hardcoded LOCAL_KNOWLEDGE_BASE — opportunity for a data-driven clinical KB).

- [x] [FEAT-STRAT-008] Round-2 proposals — minimum 8 NEW high-value features not in Round 1. Same structured format (name, problem, user story, API/UI surface, S/M/L effort, revenue model). Append to feature_proposals.md under a `## Round 2` heading.

- [x] [FEAT-STRAT-009] Prioritization + dispatch-ready — re-rank combined Round 1+2 backlog by (value × feasibility); produce top-5 "next sprint" shortlist with Triage dispatch plan per feature. Proposals only — Triage confirms before any injection.
