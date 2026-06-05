# Feature Strategist

Product intelligence tentacle: analyze MediMe's current capabilities, identify market gaps, and propose high-value features that would meaningfully differentiate the platform.

## Mandate

Analyze the application's codebase, core purpose, and existing capabilities. Brainstorm and propose innovative features that are currently missing but would serve as a major value-add to patients, providers, and administrators.

## Scope

**Read-only analysis targets:**
- `medime_app/lib/` — Flutter patient app: what can patients currently do?
- `backend/routes/` — API surface: what endpoints exist today?
- `website/dashboard/` — Admin/provider portals: what do staff see and do?
- `database/schema.sql` — Data model: what entities are tracked?
- `docs/` — Any existing roadmap or feature documentation

**Output targets (this tentacle writes here only):**
- `.octogent/tentacles/feature-strategist/todo.md` — task tracking
- `.octogent/tentacles/feature-strategist/feature_proposals.md` — final output document

## Analysis Framework

For each proposed feature, evaluate against:
1. **Patient Value** — Does this improve patient health outcomes or experience?
2. **Provider Value** — Does this reduce clinical burden or improve care coordination?
3. **Platform Stickiness** — Does this increase retention and reduce churn?
4. **Technical Feasibility** — Can it be built on the existing stack (Node.js/Flutter/PostgreSQL) without major rearchitecting?
5. **Revenue Potential** — Is this a premium/subscription feature or a free retention feature?

## Key Decisions
- Feature proposals are advisory only — no source code is written by this tentacle
- Every proposal must map to a specific gap in the current API surface or UI
- Features must be realistic for a medical management platform (HIPAA/GDPR compliance considered)
- Proposals are grouped by platform layer: Flutter App / Admin Portal / Provider Portal / Backend API

<!-- octogent:suggested-skills:start -->
## Suggested Skills

- `ecc:plan-prd`
- `ecc:product-capability`
- `ecc:product-lens`
- `ecc:blueprint`
<!-- octogent:suggested-skills:end -->
