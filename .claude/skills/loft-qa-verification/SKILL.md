---
name: loft-qa-verification
description: How to verify a Loft change — build and test via xcodegen + xcodebuild, then cross-check boundaries (view model ↔ service/scanner shapes, AppShell wiring, design-token usage, safety/permission paths). Use after implementing any Loft change, incrementally per module, before review.
---

# Loft QA Verification

Prove the change works by running it, then comparing the seams. Verification is empirical — command output before claims. Invoke `superpowers:verification-before-completion`.

## 1. Build and test for real

```bash
xcodegen generate                                                   # if files were added/removed
xcodebuild -scheme Loft -destination 'platform=macOS' build
xcodebuild -scheme Loft -destination 'platform=macOS' test
```

Read the output. A warning-free build + all `LoftTests` passing is the floor. Retry once on a flaky failure; if the toolchain/signing itself is broken, report an **environment blocker** — distinct from a code defect.

## 2. Cross-boundary checks (where the real bugs are)

Existence checks are low value. **Compare both sides of each seam** by reading them together:

- **VM ↔ service/scanner shape.** Does the view model consume exactly the type the service/scanner returns? A renamed/added field on one side and not the other is the classic bug.
- **`AppShell` wiring (3 points).** A new module must appear in (a) the `AppShell.Module` enum, (b) a sidebar `ModuleIcon`, **and** (c) the `content` switch branch. Missing any one = dead module. Grep all three.
- **Aggregation registration.** A new scanner/service must be registered wherever the analyzer/aggregator iterates (e.g. the `TaskGroup` in `StorageAnalyzer`), or it silently never runs.
- **Navigation destinations.** New `navigationDestination(for:)` types must be registered on the stack and actually pushed.

## 3. Safety verification

- Destructive paths go through Trash-first + a confirmation at the size/count threshold + an `OperationLogger` append. Confirm all three exist on the path.
- Read-only categories/modules (`allowsDirectCleanup == false` / `isReadOnly`) expose **no** delete affordance (no checkbox, Reveal-only).
- Permission failures **fail soft**: surfaced as data/banner, no crash, no launch gate.
- Confirm there is **no `/System` enumeration** anywhere in the change.

## 4. Incremental, not end-of-line

Verify each module/feature the moment it's implemented. Tight loops surface regressions while context is fresh, instead of one giant pass at the end.

## Output

A verdict to `_workspace/03_qa_<slug>_report.md`: **PASS** / **FAIL**, with the build/test output, each boundary checked (file:line, both sides), the safety checks, and — on FAIL — a concrete bug list (file:line + repro + expected vs. actual). Route real fixes back to the implementer; never edit production code beyond trivial test-harness fixes.
