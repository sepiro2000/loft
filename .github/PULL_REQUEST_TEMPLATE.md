## Summary

What does this PR do? Keep it to a few sentences.

## Motivation

Linked issue: closes #

Why this change?

## What changed

Concrete list of changes — files, behaviors, user-visible surfaces.

-
-

## Screenshots / recordings

For UI changes, before/after screenshots or a short screen recording.

| Before | After |
| --- | --- |
|  |  |

## Testing

How did you verify this works?

- [ ] `xcodebuild -project Loft.xcodeproj -scheme Loft test` passes locally
- [ ] Launched the Release build and exercised the change end-to-end
- [ ] Added / updated unit tests for new logic
- [ ] Manually tested edge cases (permission denied, empty state, large folders)

## Checklist

- [ ] I read [CONTRIBUTING.md](../CONTRIBUTING.md)
- [ ] My change follows the [code conventions](../CONTRIBUTING.md#code-conventions)
- [ ] No new `print` statements left behind
- [ ] No force-unwraps (`!`) outside tests, or each is annotated with why it's safe
- [ ] If adding files, ran `xcodegen generate` and committed the regenerated `project.pbxproj`
- [ ] Updated docs ([README](../README.md), [ARCHITECTURE](../docs/ARCHITECTURE.md), [MODULES](../docs/MODULES.md), [CHANGELOG](../docs/CHANGELOG.md)) if the change is user-visible or architectural

## Notes for reviewers

Anything specific you'd like feedback on, alternative approaches you considered, or follow-up work for later PRs.
