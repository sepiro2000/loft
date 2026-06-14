---
name: loft-module-design
description: Produces a Loft module/feature design spec — scope, file-by-file plan, data flow, safety story, design-token usage, and test plan — before any code is written. Use when designing a new Loft module (Process Manager, Git Lens, Network Inspector, etc.) or scoping a non-trivial change to an existing one.
---

# Loft Module Design

Turn a request into a concrete spec the implementer builds from. A tight spec is cheaper than a reshaped PR.

## Read first (non-negotiable)

Read `docs/MODULES.md` (module model + "how to add a module" + roadmap) and `docs/ARCHITECTURE.md` (current shape, conventions, safety). These are canonical. Your spec conforms to them; if you must deviate, say why in the spec.

## Module anatomy you design toward

A new module lives under `Loft/Modules/<Name>/`:

```
Modules/<Name>/
├── Models/        value types, Sendable where crossing actors
├── Services/      actors wrapping I/O; errors caught → returned as data
├── ViewModels/    @MainActor ObservableObject holding state
└── Views/         SwiftUI root view + rows, using Theme.swift tokens
```

Plus the three wiring points in `Loft/Views/AppShell.swift`: an `AppShell.Module` enum case, a sidebar `ModuleIcon`, and a `content` branch. (Storage currently lives at the top of `Loft/`, not nested — match that only when editing Storage itself.)

## Spec format

Write to `_workspace/01_architect_<slug>_spec.md` with these sections:

1. **Goal** — one paragraph: the single focused workflow this module/feature delivers.
2. **Scope** — in-scope bullets and explicit out-of-scope bullets.
3. **File-by-file plan** — table: `path | type (model/actor/VM/view) | responsibility | concurrency notes (actor? Sendable? @MainActor?)`.
4. **Data flow** — how state moves: trigger → service/actor → view model `@Published` → view. Name the async mechanism (`TaskGroup`, `AsyncStream`, plain `async`).
5. **Safety story** — what it can destroy/change; the confirmation flow; where it logs; what stays read-only. Default read-only for ambiguous data; destructive → Trash-first + confirmation + `OperationLogger`.
6. **Design tokens** — which `Theme.swift` tokens it uses; any new gradient/tint to add and why.
7. **States** — empty, loading, failure (permission denied, I/O error) — Loft cares about polish here.
8. **Test plan** — what `LoftTests/<Module>/` covers; the boundaries QA should cross-check.
9. **Open questions** — assumptions made and anything needing confirmation.

## Design principles

- **One focused workflow per module.** Don't bundle three tools into one.
- **Failure-isolated.** A module's errors never bring the shell down; services swallow I/O errors and surface them as data.
- **Every module has a "Reveal in Finder"-equivalent escape hatch** into the user's native tools.
- **Consider "Ask AI"** — if the module shows opaque names (process names, kext IDs), plan to wire `PromptBuilder` + `AskAIMenu`.
- **Never plan a `/System` walk** — firmlinks cause uninterruptible hangs; it's banned.

## Why a spec, not just code

The implementer, QA, and reviewer all read this spec to know what "correct" means. Ambiguity here multiplies downstream. Pin scope and the safety story now.
