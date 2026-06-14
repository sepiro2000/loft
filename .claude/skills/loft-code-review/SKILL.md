---
name: loft-code-review
description: Checklist and method for reviewing Loft Swift changes — correctness, concurrency safety, convention adherence, safety story, and design-system fidelity. Use as the final quality gate after QA passes and before a change is called merge-ready.
---

# Loft Code Review

Last gate before merge-ready. Read the diff critically against Loft's canon (`docs/ARCHITECTURE.md`, `docs/MODULES.md`). Approve only when it genuinely meets the bar; push back, with specifics, when it doesn't. Bring the mindset of `superpowers:requesting-code-review` — verify claims, don't perform agreement.

## Review checklist

**Correctness**
- Logic does what the spec says; edge cases (empty, huge, missing, permission-denied) handled.
- No off-by-one / wrong-unit (bytes vs. KB) / sign errors in size math.

**Concurrency (top concern — these hide)**
- I/O is inside an `actor`; services are `Sendable`.
- View models are `@MainActor`; no cross-actor access to mutable state without isolation.
- `AsyncStream` / `TaskGroup` lifetimes are bounded and honor cancellation; no leaked tasks.
- No data race across the view-model ↔ service seam.

**Conventions**
- Module under `Loft/Modules/<Name>/{Models,Services,ViewModels,Views}`; wired into `AppShell` at all three points (enum + sidebar + content branch).
- Errors caught at the service boundary and surfaced as data — nothing throws into the UI.
- Naming/idiom/comment-density matches surrounding code.

**Safety (blocking if violated)**
- Destructive path is Trash-first + confirmed at threshold + logged via `OperationLogger`.
- Ambiguous data defaults read-only.
- No `/System` enumeration anywhere.

**Design fidelity**
- Styling via `Theme.swift` tokens — flag inline colors/shadows/fonts.
- Empty / loading / failure states exist and are polished.

**Tests**
- New logic has `LoftTests/` coverage; tests assert behavior, not implementation trivia.

## How to report

Write to `_workspace/04_reviewer_<slug>_review.md`: **APPROVE** or **REQUEST-CHANGES**, findings grouped by severity:

- **Blocking** — correctness, concurrency hazard, safety gap, broken wiring.
- **Important** — convention violation, missing state, weak test.
- **Minor** — naming, polish, nice-to-have.

Every finding: `file:line` + *why it's wrong* + a suggested fix. Don't invent findings to look thorough — a clean change earns a clean approval. Mark genuine uncertainty as a question, not a blocker.
