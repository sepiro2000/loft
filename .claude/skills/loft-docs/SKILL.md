---
name: loft-docs
description: How to update Loft's documentation after a change ships — which doc owns what, the house voice, and keeping ARCHITECTURE.md, MODULES.md, CHANGELOG.md, and the bilingual READMEs in lockstep with the code. Use as the final step once a change is approved.
---

# Loft Docs

Loft's docs are the canonical conventions the rest of the team reads — keep them matching the code, never lagging it. Reflect what actually shipped (read the diff + build note + review), not the original plan if it drifted.

## Which doc owns what

- **`docs/ARCHITECTURE.md`** — snapshot of how Loft is built *today*: top-level shape, data flow, and the Models / Scanners / Services / ViewModel / Views / Design / Safety / Navigation tables. When a file or responsibility changes, update the relevant table row and any prose that references it.
- **`docs/MODULES.md`** — the module model + the roadmap table. Flip a module's **Status** when it ships; add anatomy/notes for a new module.
- **`docs/CHANGELOG.md`** — the evolution narrative. **Append** an entry describing the change and the *why*; never delete history.
- **`README.md`** and **`README.ko.md`** — keep the roadmap tables in sync across **both** languages. A change to one usually needs the mirror edit in the other.

## House voice

Loft docs are precise, lightly opinionated, and explain *why* (e.g. "`/System` is deliberately never scanned — firmlinks create non-terminating loops"). Mirror that register. Tables stay terse; prose carries the rationale. Match the Korean README's tone to the English one — translate intent, not word-for-word.

## Method

1. Read `_workspace/02_implementer_*` (what changed), `_workspace/04_reviewer_*` (what shipped), and the diff.
2. For each doc above, decide if the change touches it; edit only what's now stale.
3. If a doc and the code disagree and you can't tell which is right, ask the reviewer/implementer — don't document a guess.
4. Write a one-line summary of docs changed to `_workspace/05_docs_<slug>_summary.md`.

## Don't

- Don't duplicate convention text into many places — `ARCHITECTURE.md`/`MODULES.md` are the single source; other docs link to them.
- Don't add a second CHANGELOG entry for the same change on a re-run; update the existing one.
