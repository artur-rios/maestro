# Contributing

Maestro's repository lives at <https://git.techcraftsmen.net/artur-rios/maestro>. Open pull requests there: GitHub
(<https://github.com/artur-rios/maestro>) is a read-only mirror. Its checks run on yggdrasil's Jenkins; only the
Windows job runs on GitHub Actions, on the mirror.

## Prerequisites and building

Operational prerequisites and clean-clone commands are documented in
[Building and Testing](docs/development/building-and-testing.md). The exact technology and version policy is defined
in the [Technology Stack Document](docs/requirements/Technology%20Stack%20Document.md).

## Testing

Run the complete default suite described in the
[Testing Specification Document](docs/requirements/Testing%20Specification%20Document.md):

```bash
flutter test
```

The testing strategy covers unit, widget, persistence integration, platform contract, desktop integration,
and concurrency/performance evidence. Every unit of work ships with tests for its main flow, applicable
alternative flows, traced requirements, and meaningful resilience boundaries before delivery.

The formatting, architecture, workflow and analyzer gates CI runs, the Windows test wrapper, and the desktop
integration suites are listed under *Local gates* in [Building and Testing](docs/development/building-and-testing.md).

## The look

Maestro is drawn with Bifrost, the design system of its family of applications: `bifrost_ui` in `pubspec.yaml`. One
rule holds it together. Colour, type, spacing, radii and component styles come from the theme and the tokens, never
from a value written where it is used:

- colours from `Theme.of(context)`, `BifrostColors.of(context)` and `MaestroThemeTokens.of(context)`;
- spacing, radii and sizes from `BifrostSpace`, `BifrostRadius` and `BifrostSizes`;
- code and data (paths, branches, ids, logs) in `maestroMono(context)`, Bifrost's mono.

Dart code imports `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`, and only `lib/app/` and
the features' `presentation/` import `bifrost_ui`: both are conventions that no check enforces.

The theme files, `lib/app/maestro_theme*.dart` and `lib/app/maestro_terminal_theme.dart`, are where the look is built,
so they may name colours and styles. Outside them, three files restyle a widget, each for one reason:

- `lib/app/maestro_frame.dart` gives the frame its own measures: the 36 px strips and their buttons, the navigator's
  compact rows and the dialogs' 440 px cap. Bifrost has one desktop size, 44 px, for everything else.
- The terminal dock is drawn under Maestro's dark theme in both themes, because a terminal is dark in both.
- The permanent-delete confirmation's button takes the error colour, because Bifrost has no style for a destructive
  action.

### The shared pieces

Before drawing something by hand, look for it here, in `lib/app/`:

| File | What it is for |
| --- | --- |
| `maestro_theme.dart` | `maestroTheme(brightness)`: Bifrost's theme in Maestro's accent, with Maestro's tokens beside it |
| `maestro_theme_tokens.dart` | `MaestroThemeTokens`: the frame's fixed measures, its surfaces and the run output's colours |
| `maestro_terminal_theme.dart` | The embedded terminal's font and colours, dark in both themes |
| `maestro_frame.dart` | `MaestroPane` (a floating pane), `MaestroStrip`, `MaestroSectionBar` and `MaestroStripButton` (the 36 px bars and their buttons), `MaestroCompactRows` (the navigator's rows), `showMaestroDialog` (every dialog that is a route) and `MaestroDialogFrame` (one a page holds itself, as the recovery codes) |
| `maestro_feedback.dart` | `MaestroFeedback`: a message told by an icon and words. `MaestroMessageBox`: the same in a box, for a message that stands on its own |
| `maestro_empty_note.dart` | `MaestroEmptyNote`: an empty state that is one sentence |
| `maestro_menu_button_face.dart` | `MaestroMenuButtonFace`: the face of a labelled button that opens a menu |
| `maestro_form_spacing.dart` | `MaestroFormSpacing`: the vertical gaps of a form, between its fields, its actions and its messages |
| `maestro_mark.dart` | `MaestroMark`: the application's mark, in the title bar and on the sign-in page |

A state is never told by colour alone: give it a `MaestroFeedback`, or an icon beside its words. A look problem that
every application on Bifrost would have is fixed in Bifrost, not here.

### The guard tests

Three tests in `test/app/theme/` hold the rule, and `flutter test test/app/theme` runs them:

- `no_color_literal_test.dart` fails when a file outside the theme names or derives a colour. Take the colour from the
  theme; if it is a new one of Maestro's own, name it in a theme file.
- `one_rule_test.dart` fails when a file outside the theme restyles a widget: a `styleFrom`, a `TextStyle`, a component
  theme, a style's `WidgetStateProperty`, a typed radius, a typed `fontSize`, `letterSpacing` or `wordSpacing`. Use the
  theme's style or one of the pieces above. A `copyWith` that only gives a style of the theme another of the theme's
  colours is fine.
- `contrast_test.dart` measures each pair of colours Maestro puts together itself, in both themes: 4.5:1 for text, 3:1
  for an icon or a control's edge. It measures only the pairs in its `_pairs` list, so add a new pair there. If a pair
  falls short, choose other colours of the theme.

Each test keeps a list of named exceptions with their reasons, and the first two also pin how often each may be used:
an exception that is no longer needed fails the test too. A new one needs a reason that holds for good. Their
`pending` lists were for the move onto Bifrost and stay empty.

### Screenshots

`tool/screenshots/` draws the real application over fakes, about sixty states in light and dark at 900 × 640 (the
smallest window), 1280 × 800 and 1920 × 1080:

```bash
flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=after
flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=after --plain-name workbench-project_
```

The second command draws one state, in its six pictures. `--plain-name` matches any part of a name, so keep the `_`
after the state: without it, `workbench-project` would draw `workbench-projects` too. The pictures land in
`build/screenshots/<SHOTS>/`, which Git ignores, as `<state>_<light|dark>_<width>.png`, and `faults.txt` beside them
counts the layout overflows and errors met while drawing. The harness runs wherever `flutter test` does, with the same
prerequisites. Use another `SHOTS` name for each side of a before-and-after comparison. They are for looking at, not
goldens: nothing compares them, and neither `flutter test` nor CI runs the harness. A new screen or state gets an entry
in `screens.dart`. The format gate does not cover `tool/`, so run `dart format tool` yourself.

### Moving Bifrost, and the icons

Bifrost is pinned to a release tag, the `ref` under `bifrost_ui` in `pubspec.yaml`. To move it, change the tag, run
`flutter pub get`, commit `pubspec.lock` with it (it records the tag's commit), and update its row in the
[Dependency inventory](docs/development/dependency-inventory.md). Then run the local gates and capture the screens
before and after: a new Bifrost can change the look without failing a test.

The icons are copies of the files Bifrost renders into `logos/maestro/dist/`, pinned by
`test_support/icon_fingerprints.dart`. That folder was added to Bifrost after its 0.3.0 release (commit `a0642fd`), so
the tag `0.3.0` does not hold it: take the files from a Bifrost checkout that contains that commit. Which file goes
where, and how to refresh them, is under *Application icon* in
[Releases and Signing](docs/development/releases-and-signing.md#application-icon).

## Developing Google sign-in

A mock Heimdall endpoint for development must implement `POST /api/auth/google` and return the standard
successful `DataOutput` envelope with `token`, future `expiresAt`, and `emailVerified`. The Heimdall API base is set
at build time with `--dart-define=HEIMDALL_API_BASE_URL=...` and defaults to `http://localhost:8080`, as described
under [Authentication and recovery](README.md#authentication-and-recovery) in the README.

## Branching and pull requests

```
feature/<name> ─┐
fix/<name> ─────┴─▶ develop ──▶ release/x.y.z ──▶ main  (tag vx.y.z)
```

| Branch | Cut from | Merges into | How |
| --- | --- | --- | --- |
| `feature/<name>`, `fix/<name>` | `develop` | `develop` | Pull request, squash or merge. The branch is deleted on merge. |
| `release/x.y.z` | `develop` | `main` | Pull request, merge commit. Carries no commits of its own. |
| `develop`, `main` | — | — | Protected: no direct pushes, no force pushes, no deletion. |

`develop` is the default branch. One unit of work equals one branch, one GitHub issue when issue tracking applies,
and one pull request into `develop`. Branches are created from an up-to-date `develop` and named `feature/<name>`,
or `fix/<name>` for a defect; names are lowercase: letters, digits, `.`, `_` and `-`. Renovate's own
`renovate/` branches are accepted as well. A `release/` branch is a snapshot of `develop`: a fix for a release
lands on `develop` through a `fix/` branch and a new release branch is cut.

The branch policy (yggdrasil's, run by Jenkins as the `branch-policy` check) checks all of this on every pull request
into `develop` or `main`. It and the three CI checks — `analyze-test` and `linux-platform` (Jenkins) and
`windows-platform` (a GitHub Actions job on the mirror) — are required checks on both branches. The repository owner
can bypass these rules; that is for emergencies, not for routine work.

The [Development Workflow Document](docs/requirements/Development%20Workflow%20Document.md) specifies how a Maestro
run delivers a unit of work — its supervised and autonomous modes, issue status, testing gate and Definition of
Done — and its last section records how that applies to this repository.

No pull request may be opened as ready for delivery while required tests fail. The CI checks run on every pull
request into `develop` or `main`; `windows-platform` runs on every push to the mirror, any branch.

Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/) with a lowercase subject, e.g.
`feat: manage concurrent terminals` or `fix: kill a linux terminal's whole session`.

Record every change a user would notice under `## [Unreleased]` in [CHANGELOG.md](./CHANGELOG.md), in the same
pull request that makes it.

## Versioning

Maestro follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html). For an application, what a version
number promises is about the person who installed it: the workflows, runs and delivery behaviour they rely on, the
data Maestro keeps — its application-data root (settings, workflows, run history, audit evidence) and the secrets in
the system's protected storage — its configuration, and what it works with — the supported AI CLIs, Git and GitHub, and the Heimdall
API behind Google sign-in.

- **Major** — a release that breaks something a user relies on. A capability is removed, or works so differently
  that it has to be relearned; data a previous version wrote is no longer read, or an upgrade cannot migrate it; a
  setting or build-time `--dart-define` is renamed, removed or becomes required; support for an AI CLI, a platform
  or a Heimdall API release the previous version worked with is dropped; or an installed copy can no longer update
  itself to it. Its entry in [CHANGELOG.md](./CHANGELOG.md) carries an `### Upgrading from <X>.x to <Y>.0` section
  saying what to do.
- **Minor** — new capabilities that leave existing ones working as before: a new feature or use case, a newly
  supported AI CLI, a new setting whose default keeps the previous behaviour.
- **Patch** — fixes with no new capability.

While a version is `0.x`, SemVer itself allows anything to change at any time; the rules above still say which
number to move.

Release tags take the Semantic Versioning forms `tooling/release/validate_release_tag.dart` accepts:
`v<major>.<minor>.<patch>`, or a pre-release suffixed `-alpha.<sequence>`, `-beta.<sequence>` or `-rc.<sequence>` —
SemVer pre-release identifiers, ordered `alpha < beta < rc <` the release itself. The tag, not `pubspec.yaml`, sets
the version a release is built with: the workflow passes it to Flutter as the build name, to the MSIX and the
installer as the Windows version, and into the application as its installed version, so the `version:` in
`pubspec.yaml` (`0.1.0+1`) is not bumped for a release. The complete tag ranges and the native version mappings are
in [Releases and Signing](docs/development/releases-and-signing.md).

## Releasing

A release branch carries no commits of its own, so the changelog for a release is finalized on `develop` first,
through a normal `feature/` or `fix/` pull request: rename `## [Unreleased]` in [CHANGELOG.md](./CHANGELOG.md) to
`## [<version>] - <yyyy-mm-dd>` above a fresh, empty `## [Unreleased]`, and update the compare links at the bottom.
There is no version to bump in the source — the tag sets it.

1. Cut the release branch from `develop` and push it:

   ```bash
   git switch develop && git pull
   git switch -c release/1.0.0
   git push -u origin release/1.0.0
   ```

2. Open a pull request `release/1.0.0 → main`. The Branch Policy check refuses it if the branch carries a commit that
   is not on `develop`, or if `v1.0.0` is already tagged.
3. When the checks pass, merge it with a merge commit, and delete the release branch.
4. Tag the merge commit on `main` and push the tag — only the repository owner can create a `v*` tag:

   ```bash
   git switch main && git pull
   git tag v1.0.0 && git push origin v1.0.0
   ```

A pre-release goes the same way and is tagged `v1.0.0-rc.1` (or `-alpha.<n>`, `-beta.<n>`) on the merge commit
instead; the release that follows it is tagged on the same commit, or on the merge of a later `release/1.0.0` cut
after fixes have landed on `develop`.

Pushing a supported `v<major>.<minor>.<patch>` stable, `-alpha.<sequence>`,
`-beta.<sequence>`, or `-rc.<sequence>` tag publishes the five release
packages (Windows ZIP, MSIX, and setup EXE; Linux AppImage and DEB). Jenkins
first refuses a tag whose commit is not on `main`, runs the same
analyze-and-test gate as CI before anything is packaged, and publishes the
release on the git server and, as a copy, on GitHub, with notes from the
changelog. The Windows packages are built by the `release-windows.yml`
GitHub Actions workflow, which Jenkins dispatches on the tag. The complete tag
ranges, native version mappings, local packaging commands, and signing policy
are in [Releases and Signing](docs/development/releases-and-signing.md), and the
release signing key is generated following the
[Release Signing Key Procedure](docs/development/release-key-procedure.md).
