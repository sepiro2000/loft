---
name: loft-dev
description: Orchestrates the Loft dev team (architect → implementer ⇄ qa → reviewer → docs) to build new Loft modules and maintain existing ones. Use for ANY Loft engineering work — "add a module", "build the Process Manager / Git Lens / Network Inspector module", "implement a feature", "fix a bug in Storage", "refactor the scanner", "add a setting", and follow-ups like "redo", "update", "revise", "improve the last change", "only redo the QA step", "continue from the previous result". Simple questions about the codebase can be answered directly without the team.
---

# Loft Dev Orchestrator

Coordinates a five-member agent team that ships Loft work the way Loft is built: convention-aligned, safe-by-default, tested, reviewed, and documented. Loft is a multi-module SwiftUI macOS developer toolbox (xcodegen build). The repo's own `docs/ARCHITECTURE.md` and `docs/MODULES.md` are the canonical conventions — the team reads them, this skill does not duplicate them.

## When to run the team vs. answer directly

- **Run the team** for any change to code: new module, feature, bug fix, refactor, setting.
- **Answer directly** (no team) for pure questions ("where is X handled?", "what does Y do?").

## Phase 1: Context check (initial vs. follow-up vs. partial re-run)

Before creating the team, determine the run mode:

1. Check whether `_workspace/` exists with prior artifacts (`0?_*_*.md`).
2. Decide:
   - **No `_workspace/`** → **initial run**. Create it.
   - **`_workspace/` exists + user asks to redo a *part*** ("only redo QA", "fix the review findings") → **partial re-run**: re-invoke only the relevant agent(s) with the existing artifacts as input.
   - **`_workspace/` exists + user gives a *new* task** → **new run**: move existing `_workspace/` to `_workspace_prev/`, then create a fresh one.
3. Confirm the scope in one line to the user, then proceed.

## Phase 2: Team setup (execution mode: agent team)

Create the team with `TeamCreate` and these members (all `model: "opus"`):

| Member | Agent type | Role |
| --- | --- | --- |
| Leader (you) | — | Orchestrate, monitor, synthesize, report. |
| `loft-module-architect` | `loft-module-architect` | Design spec. |
| `loft-swift-implementer` | `loft-swift-implementer` | Build + tests. |
| `loft-qa-verifier` | `loft-qa-verifier` | Build/test/boundary verification. |
| `loft-swift-reviewer` | `loft-swift-reviewer` | Final quality gate. |
| `loft-docs-scribe` | `loft-docs-scribe` | Doc updates. |

Scale to the task: a one-line bug fix may skip the architect (implementer → qa → reviewer); a new module uses the full pipeline. Don't spin up agents a trivial change doesn't need.

## Pipeline & data flow

```
architect ──spec──▶ implementer ◀──bugs/findings──┐
                        │                          │
                     ready for QA                  │
                        ▼                          │
                    qa-verifier ──FAIL──────────────┘
                        │ PASS
                        ▼
                    reviewer ──REQUEST-CHANGES──▶ implementer (loop)
                        │ APPROVE
                        ▼
                    docs-scribe ──▶ leader: report to user
```

- **Task-based** (`TaskCreate`/`TaskUpdate`): one task per stage, with dependencies; track progress.
- **File-based** (`_workspace/`): artifacts named `{phase}_{agent}_{slug}.md` (`01_architect_*`, `02_implementer_*`, `03_qa_*`, `04_reviewer_*`, `05_docs_*`). Source code lands in the real tree (`Loft/`, `LoftTests/`).
- **Message-based** (`SendMessage`): handoffs and the generate-verify loop between implementer ⇄ qa ⇄ reviewer.

The implementer↔qa↔reviewer **generate-verify loop** is the heart of the pipeline — iterate until QA passes and review approves, then move on.

## Error handling

- **Agent fails once** → retry once. Still failing → proceed without that stage's output and note the gap in the final report.
- **QA finds a design flaw** → escalate to the architect; amend the spec, re-implement.
- **Build environment broken** (toolchain/signing) → report as a blocker, distinct from a code defect; don't fake a green result.
- **Conflicting guidance** → surface both sources; don't silently pick one.
- Preserve `_workspace/` artifacts for audit; only final code + docs land in the tree.

## Test scenarios

**Normal flow (new module):** User: "Build the Process Manager module." → architect writes spec → implementer builds `Loft/Modules/ProcessManager/...` + tests (TDD) → qa runs `xcodegen generate` + build + test, checks AppShell wiring + safety → reviewer approves → docs-scribe updates ARCHITECTURE/MODULES/CHANGELOG/READMEs → leader reports.

**Error flow (QA fails):** Implementer hands off → qa build fails (new `Module` case not added to the sidebar branch) → qa sends file:line bug to implementer → implementer fixes, re-notifies → qa re-verifies → PASS → continues. If the same failure recurs after one retry, leader reports the blocker rather than looping forever.

## After completion

Report what shipped (files, test status, docs updated) and invite feedback: "Anything to adjust in the result or the team/workflow?" Route feedback per the harness evolution rules (quality → the agent's skill; role → the agent def; order → this orchestrator) and log it in `CLAUDE.md`'s change history.
