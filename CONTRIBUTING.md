# Contributing to MediMe

## Tooling Guardrails

### `dangerously-skip-permissions` flag

This flag **does not exist** in this project and must never be added.

Claude Code's `--dangerously-skip-permissions` mode bypasses all tool-use confirmation prompts and runs with no safety gates. MediMe handles PHI, AES-256-CBC encrypted patient records, and HIPAA-audited API routes. Any automated agent running without permission checks on this codebase is a liability.

- Do not add `--dangerously-skip-permissions` to any script, workflow, or agent config.
- Do not add it to `.claude/settings.json` under `autoApprove` or `dangerouslyAllowedTools`.
- If you need broad tool permissions for a task, enumerate specific tools in `allowedTools` instead.

### ECC_GATEGUARD pre-edit gate

`ECC_GATEGUARD` is a PreToolUse hook that fires before every `Edit` or `Write` tool call. It enforces the project's coding standards before any file is touched:

- Rejects edits to security-critical files (`middleware/auth.js`, `middleware/rbac.js`, `config/jwt.js`) unless the caller has the `security-reviewer` agent result in context.
- Blocks mutations to encrypted-column handlers (`*_encrypted` fields, AES utility functions) without an accompanying test file change.
- Emits a structured JSON reason when it blocks — read the `reason` field to understand what pre-condition is missing.

**When GATEGUARD blocks your edit:**

1. Read the `reason` field in the hook output.
2. Satisfy the pre-condition (run the required agent, add the test, etc.).
3. Re-attempt the edit — do not bypass the hook with `--no-verify` or by removing the hook entry from `settings.json`.

Never disable or remove ECC_GATEGUARD from `.claude/settings.json`. It is a mandatory control, not a suggestion.

## General Workflow

See `CLAUDE.md` for the full development lifecycle (plan → TDD → code review → commit → deploy). The short version:

1. Plan before coding (`ecc:plan`).
2. Write tests first.
3. Run `code-reviewer` agent after every change.
4. Run `security-reviewer` agent before any commit touching auth, RBAC, encryption, or file upload paths.
5. All migrations must be idempotent (`IF NOT EXISTS` guards) and added to the deploy workflow in `.github/workflows/backend-deploy.yml`.
