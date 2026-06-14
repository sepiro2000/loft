# Contributing to Loft

Thanks for thinking about contributing. Loft is built as a long-running toolbox; every contribution — code, docs, design, ideas — is welcome.

## What you can contribute

- **New modules.** Loft is designed to host many. Process manager, network inspector, git lens, dev-server runner, etc. — see [docs/MODULES.md](docs/MODULES.md).
- **New scanners / categories** within Storage Explainer.
- **Design / UX** — polishing existing surfaces, proposing new patterns, accessibility, localization.
- **Bug fixes, refactors, tests.**
- **Documentation, translations** — Loft already ships [English](README.md) and [한국어](README.ko.md); other languages welcome.

## Before you build

For anything non-trivial (new module, new scanner, structural refactor), please open a discussion or issue first. It's much cheaper to align on direction than to revise a finished PR.

- New module: open a [New module proposal](.github/ISSUE_TEMPLATE/new_module.md).
- New feature inside Storage Explainer: open a [Feature request](.github/ISSUE_TEMPLATE/feature_request.md).
- Bug: open a [Bug report](.github/ISSUE_TEMPLATE/bug_report.md).

Small fixes (typos, comments, isolated bug fixes) can skip the issue and go straight to a PR.

## Development setup

### Requirements

- macOS 14 (Sonoma) or later
- Xcode 26+ (latest stable strongly recommended)
- Homebrew with [`xcodegen`](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

### One-time setup

```bash
git clone https://github.com/<your-username>/loft.git
cd loft
xcodegen generate
```

That writes `Loft.xcodeproj` from `project.yml`. Don't edit the `.xcodeproj` directly — it's regenerated. Add files to `project.yml` source paths instead.

### Build & test

```bash
# Debug build (fast iteration, but SwiftUI runs slow in Debug)
xcodebuild -project Loft.xcodeproj -scheme Loft build

# Release build (use this to evaluate performance / UX)
xcodebuild -project Loft.xcodeproj -scheme Loft -configuration Release build

# Run tests
xcodebuild -project Loft.xcodeproj -scheme Loft test

# Launch the built app
open ~/Library/Developer/Xcode/DerivedData/Loft-*/Build/Products/Release/Loft.app
```

You can also open `Loft.xcodeproj` in Xcode and use ⌘B / ⌘R / ⌘U as normal.

### Signing

`project.yml` ships with the original maintainer's Apple Development team (`CFYT3V5Z38`). For your own fork:

1. **Easiest** — change the team ID to your own. In `project.yml`:

   ```yaml
   settings:
     base:
       DEVELOPMENT_TEAM: YOUR_TEAM_ID
   ```

   Your team ID is in Xcode → Settings → Accounts → (your Apple ID) → Manage Certificates. Free personal teams work fine.

2. **Quickest** — remove signing entirely (ad-hoc):

   ```yaml
   settings:
     base:
       CODE_SIGN_IDENTITY: "-"
       # remove DEVELOPMENT_TEAM
   ```

   The app will build, but macOS treats every rebuild as a new app, so Full Disk Access has to be re-granted every time.

After changing `project.yml`, rerun `xcodegen generate`.

### First run

Grant Full Disk Access when prompted (one-time per build with proper signing). Loft will then scan and present the dashboard. You can also use the app without FDA — categories needing it will fail soft with a banner.

## Code conventions

### Swift

- **Swift 5.9+**, SwiftUI, async/await throughout. No Combine, no GCD.
- **Actors** for shared mutable state with I/O (scanners, services).
- **`@MainActor`** on ViewModels and view bindings.
- **No force unwraps** in non-test code (`!`) unless followed by a comment explaining why it's safe.
- **No `try!`** outside tests.
- **Sendable** wherever feasible; types crossing concurrency boundaries should be `Sendable`.
- **Tests** colocated under `LoftTests/`, named `<Type>Tests`.

### Files and structure

- One main type per file. Helper types belong with the type they support.
- New source files must be reachable from `project.yml` (usually automatic if they live in `Loft/<group>/`). Always run `xcodegen generate` after adding files.
- See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for where things belong.

### UI

- Use design tokens from `Design/Theme.swift` — don't hard-code colors, gradients, or shadows.
- New surfaces should respect the Verdant palette (light theme, green-anchored brand) unless the change explicitly proposes a new system.
- Every destructive action goes through a confirmation when above a meaningful threshold.

### Commit messages

We follow a relaxed conventional-commits style:

```
feat(storage): add Time Machine scanner
fix(ui): bottom scroll cut off by action bar
docs(architecture): explain Other synthesis
refactor(scanners): extract ScannerHelpers
```

Common scopes: `storage`, `ui`, `theme`, `scanners`, `vm`, `services`, `docs`, `build`. Use what fits.

### Tests

- Models and pure logic: unit tests required.
- Scanners: temp-directory integration tests are the norm (see existing scanner tests).
- Services with side effects (Trash, OperationLogger): real-FS integration tests are fine — just clean up.
- UI: SwiftUI previews are accepted; full UI tests are not required.

Run `xcodebuild ... test` before opening a PR.

## Pull request process

1. Fork, branch from `main`, push.
2. Open a PR using the [PR template](.github/PULL_REQUEST_TEMPLATE.md).
3. Mention the related issue (e.g. "Closes #42").
4. Make sure tests pass and the app launches with your change.
5. For UI changes, include before/after screenshots (or a short screen recording).
6. A maintainer will review, ask questions, and merge.

Small PRs land faster than big ones. If a change naturally splits into "refactor" + "feature", consider two PRs.

## Adding a new module

See [docs/MODULES.md](docs/MODULES.md) for the long version. Short version:

1. Open a [new module proposal](.github/ISSUE_TEMPLATE/new_module.md), get alignment on scope.
2. Add a case to `AppShell.Module`.
3. Add a sidebar icon row in `AppShell.Sidebar`.
4. Add a content branch in `AppShell.content`.
5. Build out your module under `Loft/Modules/<YourModule>/` with its own models / services / views.
6. Update [docs/MODULES.md](docs/MODULES.md) roadmap.
7. PR.

The shell + design system are module-agnostic on purpose. You shouldn't have to touch them.

## Code of Conduct

By participating, you agree to abide by the [Code of Conduct](CODE_OF_CONDUCT.md).

## Security

For security-sensitive issues — particularly anything that could cause unintended deletion or trust-boundary problems — see [SECURITY.md](SECURITY.md) instead of opening a public issue.

## License

By contributing, you agree your contributions are licensed under the project's [MIT license](LICENSE).
