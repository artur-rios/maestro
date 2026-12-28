# Maestro on Bifrost Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebuild Maestro's look, logo and icons on Bifrost without changing a flow, a text or a Key, and end with a pull request that shows before and after in both themes at three window sizes.

**Architecture:** Maestro takes `bifrost_ui` as a git dependency. `maestroTheme` becomes Bifrost's theme in Maestro's indigo accent, with `MaestroThemeTokens` kept beside Bifrost's colours as the one place that names the frame's own measures and the terminal's colours. Maestro keeps its frameless window, its own title bar and its three-pane workbench: they are restyled as Bifrost draws a window (a ground, floating panels, a flat footer strip), not replaced by Bifrost's shell. The terminal dock and the run output stay dark in both themes. Dialogs open through Bifrost's dialog. The icons are copied from Bifrost's rendered set and pinned by fingerprint.

**Tech Stack:** Flutter 3.50.1 desktop (Linux, Windows), `material_ui`, Riverpod, drift, `xterm`, `bifrost_ui` 0.3.0, Node for Bifrost's icon renderer.

**Spec:** `docs/superpowers/specs/2026-12-24-bifrost-design.md` in the bifrost repository: "Breakpoints and how layouts adapt" (a desktop-only app adapts down to its minimum window and keeps the boundaries its tests pin), "Components", "Theme switch", "Logo family", "Icon pipeline", "Rollout after the pilot" (Maestro's row). How an app adopts Bifrost: `docs/adopting.md`, `docs/components.md`, `docs/layout.md`, `docs/tokens.md` and `docs/logos.md` there, read at the commit this plan pins. **The survey of this app** (rules, every screen and state, every typed value, every finder the tests use, the icon files, with `path:line` references) is kept with the redesign's working files, outside this repository; each task's dispatch names its path and the sections to read first.

Work happens on branch `feature/bifrost-redesign` from `develop` (head `ca538e3` when this plan was written).

## Decisions this plan makes

1. **Maestro keeps its own frame, restyled.** The frameless window, `MaestroWindowChrome`, the three panes (navigator, workspace, inspector), the workspace toolbar, the status strip, the drawers and the narrow layout's bottom bar all stay the widgets they are. Bifrost's shell is not used: it has no place for a right-hand inspector or its end drawer, about forty size and position assertions hold this frame, a Tab order is pinned across it, and `classifyWorkbench`'s 720 and 1200 px steps are behaviour with tests. What the frame takes from Bifrost: the ground, floating panels with Bifrost's gap and radius, the colours, the type, the controls, the tones.
2. **The frame's measures are Maestro's artwork and stay**, named once in `MaestroThemeTokens`: title bar 36, toolbars 36, status strip 24, navigator 280, inspector 320, the strips' icon buttons 36 square. Tests pin every one. The buttons in those strips keep an explicit 36 px size, given by one frame piece (Task 3), never typed at a call site. The navigator's rows keep one compact height (36 px, as today), given by one `ListTileTheme` around the sidebar in the same piece.
3. **Everything else takes Bifrost's pointer sizes**: the theme is built with `touchTargets: false` (Maestro ships for Linux and Windows only, and a widget test's default platform is Android), so buttons, fields, dropdowns and menu rows in the content are 44 px. `VisualDensity.compact` goes.
4. **The three panes float on the ground** with Bifrost's panel gap (8 px) between them and at the window's sides, under the title bar and above the status strip, both of which sit on the ground. As built, there is no gap above or below the panes: with one, the workflow editor overflowed by 5 px at 800 × 600 with the terminal open, in a test that already existed. A pane's content keeps its distance from the window: where the content was 24 px from a pane's edge it is now 16 px (`BifrostSpace.s16`) inside a panel that is 8 px in, so every width an existing test pins (452, 652, 640, 280, 320) holds unedited. If a pinned measure cannot hold with a gap, the gap gives way there, not the test.
5. **The status strip is a flat strip on the ground** with muted text in the text face, 24 px high: Bifrost keeps the accent for the primary action, selection and focus, and has no accent-filled bars. This is the likeliest thing the owner may want back, and the pull request says so.
6. **The terminal dock and the run output stay dark in both themes**, as today. The dock's subtree is drawn under Maestro's dark theme (one `Theme(data:)` in the dock, a named exception), which also repairs its toolbar in the light theme, where today the session count, the icons and the unselected tabs take the page's dark text colour on a near-black strip. `TerminalView` gets a `TerminalTheme` of Maestro's own (`lib/app/maestro_terminal_theme.dart`): Bifrost's dark background and text, and an ANSI palette whose fifteen colours other than black each reach 4.5:1 on that background, and whose black is proved as a fill under them and as text on the coloured fills, all by tests. The terminal keeps Meslo (a Nerd Font, pinned by a test). The run output's three colours (`#F2F0F7`, `#FFB4AB`, `#B9C3FF`) stay as they are: the one existing contrast test pins them.
7. **Code and data are set in Bifrost's mono** (`BifrostTextStyles.mono`): the recovery codes, the run output, paths, branches, identifiers, the evidence's JSON and logs. `recovery_code_dialog_test.dart:30` asserts the family `'monospace'`: its expected value changes to Bifrost's mono family, an intended change named in the pull request. The status strip leaves monospace (Decision 5).
8. **Dialogs are Bifrost's**: the three project dialogs open through its dialog route and layout. The recovery codes, as built, stay the layer inside the page that they were, drawn with the same layout under the same cap (`MaestroDialogFrame`): a route's barrier would cover the title bar, and the window could not be moved, minimised or closed while they are read. The window is never under 900 px, so they are always centred. Their 440 px cap stays (three tests assert it) as one named constant; the recovery codes dialog still cannot be left except by acknowledging (`canClose: false`, `barrierDismissible: false`). Keys, titles, texts and button types are unchanged. The authentication page's own barrier under the recovery codes keeps its place and takes its colour from the theme.
9. **A message is drawn one way**: an icon beside the words, in one of Bifrost's tones, through one shared piece (`MaestroFeedback`, Task 3). It replaces the boxes with a 3 px coloured left edge (authentication error, project lifecycle and error messages, workflow feedback, terminal messages) and the inspector's coloured values, so a state is never told by colour alone. As built, a message whose Key an existing test reads a border on keeps a thin even box around the same icon and words: the sign-in error, the project lifecycle and registration messages and the workflow feedback, all in `MaestroMessageBox`. The recovery offer keeps an even edge of its own, without a fill. Keys, live regions and texts stay on the same elements.
10. **The appearance choice stays the menu it is** (`PopupMenuButton` with three checked items in the title bar; eight tests find them), restyled by the theme. System is already the default and already stored: theming adds no behaviour.
11. **The destructive look stays where it is**: the permanent-delete confirmation's filled button, whose colour a test compares with `tokens.destructive`. The token is Bifrost's error colour. It is the one `styleFrom` left outside the theme.
12. **Icons**: Bifrost's Maestro mark (the scored M) replaces today's icon on Linux and Windows and wherever packaging names one. The Bifrost part happens first, on a new branch `feature/maestro` cut from `feature/chimera` (Task 0). The files keep their present names where a script or a test reads them (`maestro.svg`, `maestro-{16…512}.png`, `assets/icons/maestro.png`, `app_icon.ico`); the MSIX logo becomes Bifrost's `msix-logo.png`, copied as `tooling/packaging/icons/maestro-msix-logo.png`, and `msix_config.logo_path` names it (`maestro-1024.png` goes). `tooling/packaging/icons/generate_icons.py` is removed. The icon assertions of `test/tooling/update_helper_assets_test.dart` are rewritten around the new set, with the files pinned by length and FNV-1a fingerprint as in the sibling apps: an intended change, named in the pull request. Application id, binary name, MSIX identity, window titles and the desktop entry do not change.
13. **The mark shows in the app** in two places: at the head of the authentication page's identity panel, in place of the Material icon there, and before the name in the title bar, inside the drag area so that the title bar's row keeps its six children. Excluded from semantics.
14. **Three guard tests** are added under `test/app/theme/`, as the sibling desktop apps have: no colour literal outside `lib/app/maestro_theme*.dart` and `lib/app/maestro_terminal_theme.dart`; no local restyling (`styleFrom`, `ButtonStyle(`, `Theme(data:`, `ThemeData(`, `TextStyle(`, `FontWeight.`, `VisualDensity`, `OutlineInputBorder(`, `BorderRadius.circular(`) outside the theme files and the named exceptions of Decisions 2, 6 and 11 (as built, also a typed `fontSize:`, `letterSpacing:` or `wordSpacing:` and a `WidgetStateProperty`); every colour pair the app composes at AA in both themes.
15. **No goldens are added.** Maestro has none, and Windows runs no widget tests. The screenshot sets are the visual record.
16. **The screenshot harness** lives in `tool/screenshots/`, outside `test/` and never run by the suite, ported from the sibling desktop apps': about sixty states, light and dark, at **900 × 640** (the minimum window), **1280 × 800** and **1920 × 1080**, on the untouched app for "before" and on the branch for "after", files named `<state>_<light|dark>_<width>.png`, with overflows and exceptions recorded per state. The "before" set draws its text in Roboto from the Flutter SDK's cache (Maestro bundles no interface font today), and says so. `tool/` is outside CI's format paths: it is formatted by hand.
17. **The dependency** is Bifrost's GitHub mirror, `https://github.com/artur-rios/bifrost.git`, path `packages/bifrost_ui`, `ref: 0.3.0`, the release's tag (the work was done on commit `234118b`, whose package differs from it only in its version). `docs/development/dependency-inventory.md` gains its row.
18. **How tests run**: `flutter test` cannot run on the development server itself (its build needs GTK, libsecret and sqlite headers). Every test command runs in a container through the wrapper Task 1 writes. Task 1 establishes **the gate** and records the baseline on the untouched app. The repository's own checks (`analyze-test`, `linux-platform`) are run by the controller, not by a task; Windows is built by the mirror once the branch is pushed. Never two runs at once. The wrapper (`in-container.sh`), its image (`dev-image/Dockerfile`), the gate's script (`gate.sh`), the development server and "the controller" (the session that handed out the tasks and checked them) were the working tools of the session that carried this plan out: they are outside this repository.

## Global Constraints

- Look only: no data, flow or behaviour change. No new screen, setting, destination, shortcut or route. Nothing under `lib/**/domain`, `lib/**/application`, `lib/**/data`, `lib/core` or `lib/platform` is touched, and `lib/main.dart` only for the startup-failure screen's look (Task 5).
- Every user-facing string stays byte for byte (there is no catalog: tests find 313 literals). No string is added except what Bifrost's or Material's own widgets carry.
- Every Key stays, on the same kind of widget (66 literal and 19 built keys). Semantics labels, live regions, tooltips, focus order numbers, shortcuts and the framework types a test finds or casts (`FilledButton`, `OutlinedButton`, `TextButton`, `IconButton`, `TextField`, `TextFormField`, `DropdownButtonFormField`, `CheckboxListTile`, `CheckedPopupMenuItem`, `SegmentedButton`, `ListTile`, `NavigationDestination`, `Scaffold`, `TerminalView`, `DecoratedBox` where a test reads its border) stay where a test finds them. No `Card` and no `AppBar` appears (tests assert none).
- An existing test changes only where it asserted the old look and a Decision says so: `test/app/maestro_theme_test.dart` (rewritten for the new theme), the dark scaffold colour in `test/app/maestro_app_test.dart`, the mono family in `recovery_code_dialog_test.dart`, the icon assertions in `test/tooling/update_helper_assets_test.dart`. Anything else that fails is fixed in the code, or stopped on and reported.
- The one rule (Bifrost's `docs/adopting.md`): colours from `Theme.of(context)` and `BifrostColors.of(context)`; spacing, radii and sizes from `BifrostSpace`, `BifrostRadius`, `BifrostSizes`; mono text is `BifrostTextStyles.mono`; no local restyling outside the named exceptions (Decision 14). A look problem every app would have is reported for Bifrost, not patched here.
- Every colour pair the app itself composes reaches WCAG AA in both themes (4.5:1 for text, 3:1 for an icon or a control's edge); the contrast guard lists them and each task that composes a new pair adds it there.
- A state is never told by colour alone. Every strip and row this plan touches is tried with text at one and a half and at twice its size at 900 × 640: what does not fit is reached by scrolling or cut with an ellipsis, never an overflow.
- The repository's rules hold: `always_use_package_imports`, strict casts and inference, the architecture gate, `package:bifrost_ui` only in `presentation/` and `lib/app/` (a convention: `tooling/verify_architecture.dart` does not check it), generated code untouched, Given-When-Then test names, tests put back what they change (window size, text scale, platform overrides). Dart imports `package:material_ui/material_ui.dart`, never `package:flutter/material.dart`.
- Not touched: `yggdrasil.yml`, `ci/`, `.github/`, `renovate.json`, `analysis_options.yaml`, `integration_test/`, the Linux and Windows runners' code, the packaging scripts (the icon files they read are replaced under their present names), `pubspec.yaml`'s `version` and `environment`, and `msix_config` apart from `logo_path` (Decision 12).
- Tests first. Every test command runs through the wrapper; **the gate** is the script Task 1 writes. `flutter analyze`, `dart format` and `flutter pub get` also run on the machine itself. `dart format` is run on the files a task touched. Never two runs at once.
- The changelog is written by the last task only, and claims only what a capture or a test shows.
- Commits: lowercase Conventional Commits, subject at most 50 characters, body wrapped at 72 saying why, authored as the owner, no trailer. No release, no merge, no push by a task.

## Review Focus

1. The minimum window, 900 × 640, with a project selected, a run going and the terminal open, at text sizes 1, 1.5 and 2: nothing overflows, the toolbar's and the dock's actions stay hit-testable, and the workspace keeps at least the height it had. Tests in Tasks 3, 4 and 7.
2. The light theme with the terminal open: the dock's session count, icons and tabs reach 4.5:1 on its strip (they are near 1:1 today), and the terminal and the run output are as dark as in the dark theme. Tests in Task 4.
3. Dark chosen in the app on a light system, and the reverse: the ground, the three panes, both drawers, the menus, every dialog and the snack bar follow the app's choice. Tests in Tasks 2, 3 and 6.
4. A window dragged across 1200 and 720 px with a terminal session running and the inspector's drawer open: the terminal's State is kept (no session restarts), the Tab order title bar, navigator, workspace, inspector, terminal, status holds at 980 and 1500 px, and Ctrl+` still toggles the dock. Tests in Tasks 3 and 4.
5. Every way out of every dialog: a project confirmation left by the barrier or Escape still answers *no*; the recovery codes can be left only by acknowledging them. Tests in Tasks 5 and 6.
6. A project list long enough to scroll at 900 × 640, with one unavailable project and the deleted list open: rows keep one height, the search field and "Register project" stay in view, and nothing is cut. Test in Task 6.

---

### Task 0: Bifrost renders Maestro's icons

**Files (bifrost repository, new branch `feature/maestro` from `feature/chimera`, in its own worktree):** `logos/logos.json` (Maestro: `"render": true, "msix": true`), `logos/maestro/dist/**` (generated), `logos/maestro/symbol-small.svg` (only if Step 2 says so), `logos/family.png` (regenerated if the renderer draws it), `tools/test/logos.test.mjs` (the list of rendered apps), `docs/logos.md` and `CHANGELOG.md` (`[Unreleased]`).

**Interfaces:** Produces `logos/maestro/dist/linux/icon-{16,24,32,48,64,128,256,512}.png` and `icon.svg`, `windows/app_icon.ico`, `windows/msix-logo.png`, `flutter/mark.png` (+ `2.0x`, `3.0x`), `contact-sheet.png`. Task 9 copies from them and records this branch's commit.

- [ ] **Step 1:** Write the failing test change (Maestro in the rendered list), run the renderer as `docs/logos.md` says, and commit what it generates.
- [ ] **Step 2:** Open `contact-sheet.png`. If the three dots and the M close up at 16 and 24 px, draw `symbol-small.svg` (the M alone, or the M with one dot, in the family's stroke rules) and render again; say which and why in the report.
- [ ] **Step 3:** `ci/tools.sh` passes (tool tests, the contrast gate, "generated files are up to date"). Commit: `feat: render maestro's icon set`.

### Task 1: The wrapper, the gate, the screenshot harness and the "before" set

**Files:** outside the repository, with the redesign's working files: a `dev-image/Dockerfile` (CI's Flutter image plus the packages `ci/analyze-test.sh` installs), `in-container.sh`, and `gate.sh` in the plan's workspace. In the repository: `tool/screenshots/capture_test.dart`, `tool/screenshots/screens.dart`, `tool/screenshots/screenshot_support.dart`.

**Interfaces:** Produces `in-container.sh <command…>` (4 CPUs, 6 GB, the checkout, the SDK and the pub cache mounted at their own paths); **the gate** `in-container.sh bash <workspace>/gate.sh` (format on the CI paths, `dart run tooling/verify_architecture.dart`, `flutter analyze`, the whole `test/` suite the way CI bundles it, PowerShell provided as `ci/pwsh.sh` does); the harness `in-container.sh flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=<before|after> [--plain-name <state>]`, writing `build/screenshots/<set>/<state>_<light|dark>_<width>.png`, `overflows.txt`, `exceptions.txt`.

- [ ] **Step 1:** Build the image and the wrapper; run the gate on the untouched branch; record what it runs, how long it takes and the counts (the baseline).
- [ ] **Step 2:** Port the harness from the sibling desktop apps (Decision 16), building each state through `MaestroApp`'s constructor with fakes (the widget tests show how each state is reached; the terminal needs no PTY: write ANSI text to an `xterm` `Terminal`). States: the survey's section 10 list, sixty, each named `<area>-<state>`. A state that cannot be built says why in the report and is left out.
- [ ] **Step 3:** Capture `SHOTS=before`; copy the set beside the survey; open twelve pictures across areas and themes and say what they show, including whether the light theme's terminal toolbar is unreadable (the survey inferred it).
- [ ] **Step 4:** The gate passes with the harness in the tree. Commit: `test: add a screenshot capture harness`.

### Task 2: Depend on Bifrost, swap the theme and the tokens, add the guards

**Files:** `pubspec.yaml`, `pubspec.lock`, `lib/app/maestro_theme.dart`, `lib/app/maestro_theme_tokens.dart`, `lib/app/maestro_form_spacing.dart`, `lib/app/maestro_app.dart` (theme wiring only), `test/app/maestro_theme_test.dart` (rewritten), `test/app/maestro_app_test.dart` (the one colour), `test/app/theme/no_color_literal_test.dart`, `test/app/theme/one_rule_test.dart`, `test/app/theme/contrast_test.dart`, `docs/development/dependency-inventory.md`.

**Interfaces:**
- Produces `ThemeData maestroTheme(Brightness brightness)`: `BifrostTheme.light/dark(accent: BifrostAccents.maestro, touchTargets: false)` with `MaestroThemeTokens` added by one `copyWith(extensions:)` that changes nothing Bifrost built.
- `MaestroThemeTokens` keeps its measures (Decision 2) and these colours, filled from Bifrost's: `titleBarSurface` and `statusBarSurface` (the ground), `navigatorSurface`, `workspaceSurface`, `inspectorSurface` (the panel colour), `terminalSurface`, `terminalForeground`, `terminalError`, `terminalAccent` (Decision 6), `hoverSurface`, `subtleBorder`, `destructive`. `strongBorder`, `warning` and `selectedSurface` (unused) go, and so did `focus` and `success` after the final review: nothing drew with them. `MaestroThemeTokens.of(context)` keeps its signature.
- `MaestroFormSpacing`'s four values stay (tests measure them), expressed with `BifrostSpace` tokens of the same value.

- [ ] **Step 1:** Rewrite `maestro_theme_test.dart` first: the frame's measures unchanged; the theme is Bifrost's in Maestro's accent in both brightnesses; pointer sizes (a filled button's minimum height is 44); the tokens' colours equal the Bifrost colours named above; `destructive` is Bifrost's error; the focused input border is at least 2 px in the accent. Write the three guards (Decision 14) with allow-lists holding the files later tasks move; each later task shrinks them.
- [ ] **Step 2:** Add the dependency (Decision 17), swap the theme, retarget the tokens. Material's leftovers in the theme file (card, list tile, dialog, popup, snack bar, navigation bar, buttons, inputs) go: Bifrost's component themes replace them.
- [ ] **Step 3:** Run the gate. A test that fails because a layout overflows under the new sizes is fixed in the layout (a `Flexible`, an ellipsis, a wrap), not in the test; a test that asserted the old look and is not named by a Decision is stopped on and reported. Capture the whole set once and list the overflows for the tasks that own them.
- [ ] **Step 4:** Commits: `build: depend on bifrost`, `feat: draw maestro with bifrost's theme`, `test: guard the theme's one rule`.

### Task 3: The window chrome and the workbench's frame

**Files:** `lib/app/maestro_window_chrome.dart`, `lib/app/maestro_frame.dart` (new: the frame's shared pieces), `lib/app/maestro_feedback.dart` (new), `lib/app/workbench_inspector.dart`, `lib/app/workbench_status_bar.dart`, `lib/features/projects/presentation/project_workspace_page.dart` (the frame only: `Scaffold`, panes, toolbar, drawers, bottom bar), their tests, the contrast guard.

**Interfaces (produced, used by Tasks 4 to 8):**
- `MaestroPane({required Widget child})`: a floating panel in the panel colour with Bifrost's card radius and edge.
- `MaestroStripButton({required IconData icon, required String tooltip, required VoidCallback? onPressed, Key? key})`: an `IconButton` of exactly `tokens.controlHeight` square for the 36 px strips.
- `MaestroSectionBar({required Widget title, List<Widget> actions = const []})`: a section's 36 px toolbar.
- `MaestroFeedback({required BifrostTone tone, required Widget child})`: the tone's icon (excluded from semantics) beside the child, which keeps its own Key and `Semantics`; one widget chain for every tone, so a change of tone updates the same element.
- `maestroMono(BuildContext context)`: `BifrostTextStyles.mono` in the text colour.
- `const double maestroDialogMax = 440` and `Future<T?> showMaestroDialog<T>({required BuildContext context, required WidgetBuilder builder, bool dismissible = true})`: Bifrost's dialog route and layout under that cap (Decision 8), with its own tests (width, the barrier and Escape answer `null`, `dismissible: false` leaves only the dialog's own buttons).

- [ ] **Step 1: Tests first**, at 900 × 640, 980 × 900 and 1500 × 900: the panes sit 8 px from the window's sides and from each other, the title bar and the status strip on the ground; navigator 280, inspector 320, title bar 36, status 24 as before; the status strip's text reaches 4.5:1 and is not in the accent; the inspector's success, warning and error values each carry an icon; the window controls' hover and the close hover as the existing test pins them; Review Focus 1, 3 and 4.
- [ ] **Step 2:** Restyle the chrome (Bifrost's colours, the title in the title style, the mark's place kept empty for Task 9), the frame (Decision 4), the workspace toolbar, the inspector (tones through `MaestroFeedback`), the status strip (Decision 5), the drawers and the bottom bar (from the theme).
- [ ] **Step 3:** The gate; capture the `workbench-*` states and open six in both themes. Commits per piece (`feat: float the workbench's panes`, …).

### Task 4: The terminal dock and the run output

**Files:** `lib/app/maestro_terminal_theme.dart` (new), `lib/features/terminal/presentation/workbench_terminal_dock.dart`, `lib/features/runs/presentation/active_runs_panel.dart` (the output box only), their tests, the contrast guard.

**Interfaces:** Consumes `MaestroStripButton`, `maestroMono`. Produces `TerminalTheme maestroTerminalTheme(BuildContext context)`.

- [ ] **Step 1: Tests first:** each of the fifteen ANSI colours other than black, the foreground and the cursor reach 4.5:1 on the terminal's background (black is proved as Decision 6 says); in the light theme the dock's session count, toolbar icons, selected and unselected tabs reach 4.5:1 on the strip (fails today); the dock's colour is `tokens.terminalSurface` in both themes; the existing geometry (toolbar 36, actions 36 square, heights 300 and 180, Meslo) holds unedited; Review Focus 2 and 4.
- [ ] **Step 2:** The dock under the dark theme (Decision 6), the tab strip's `styleFrom` replaced by the theme's text button with the selected tab told by weight and an underline in the accent, the terminal's theme, the output box in mono with its three colours.
- [ ] **Step 3:** The gate; capture `terminal-*` and `runs-running`; open them in both themes. Commit: `feat: keep the terminal dark and legible`.

### Task 5: Authentication, the recovery codes and the startup failure

**Files:** `lib/features/authentication/presentation/authentication_page.dart`, `recovery_code_dialog.dart`, `lib/features/appearance/presentation/appearance_selector.dart`, `lib/main.dart` (`_InitializationFailureApp`'s look only), their tests.

**Interfaces:** Consumes `MaestroPane`, `MaestroFeedback`, `maestroMono`, `showMaestroDialog`.

- [ ] **Step 1: Tests first:** the identity panel and the form panel as two panes from 760 px; the eight fields draw the theme's input (no local border); the error feedback is a `MaestroFeedback` in the error tone with its key and live region on the same element, 8 px above the first field as the existing test measures; "New passwords do not match." carries an icon; the recovery codes are in Bifrost's mono and the dialog can be left only by its button (Review Focus 5); the appearance menu's three checked items are found as before.
- [ ] **Step 2:** Move the page onto the theme and the shared pieces; the recovery codes through Bifrost's dialog (Decision 8); the startup failure screen on the ground with its text in a pane.
- [ ] **Step 3:** The gate; capture `auth-*` and `startup-failure`. Commit: `feat: draw sign-in with bifrost's pieces`.

### Task 6: Projects: the sidebar, a selected project, its messages and its dialogs

**Files:** `lib/features/projects/presentation/project_workspace_page.dart` (everything Task 3 left), `project_tools_layout.dart`, their tests.

**Interfaces:** Consumes Task 3's pieces, `showMaestroDialog` among them.

- [ ] **Step 1: Tests first:** the sidebar's rows one height with the list scrolled, an unavailable project and the deleted list open at 900 × 640 (Review Focus 6); the search field is the theme's; lifecycle and error messages are `MaestroFeedback`s with their keys; the three dialogs are at most 440 px wide, keep their keys and button types, the permanent delete's button is the destructive colour, and each is left by the barrier or Escape as *no* (Review Focus 5); the pinned widths 452, 652 and 640 hold.
- [ ] **Step 2:** Move them; chips, menus and the empty state from the theme and Bifrost's empty-state piece where today's texts fit it without a new string (as built, the empty workspace's one sentence does not fit that piece's heading: `MaestroEmptyNote` draws it as plain text under an icon).
- [ ] **Step 3:** The gate; capture `workbench-*` and `dialog-*`. Commit per piece.

### Task 7: Runs: starting one, watching them, delivery

**Files:** `lib/features/runs/presentation/run_start_panel.dart`, `active_runs_panel.dart` (all but the output box), `lib/features/delivery/presentation/delivery_panel.dart`, their tests.

- [ ] **Step 1: Tests first:** section bars are `MaestroSectionBar`s of 36 px; the recovery offers, the control failure, the incomplete cancellation and the degraded output are `MaestroFeedback`s in their tones with their keys; a run's status carries an icon as well as a colour for each of the ten statuses; the current step is told by weight and the selection colour, at AA; branch, worktree, identifiers and the merge commit are in mono; Review Focus 1.
- [ ] **Step 2:** Move them. **Step 3:** The gate; capture `run-*`, `runs-*`, `delivery-*`. Commit per panel.

### Task 8: Automations, health, history and updates

**Files:** `lib/features/workflows/presentation/workflow_editor_page.dart`, `lib/features/foundation/presentation/foundation_page.dart`, `lib/features/history/presentation/history_panel.dart`, `lib/features/updates/presentation/update_panel.dart`, their tests.

- [ ] **Step 1: Tests first:** the workflow editor's list and editor as two panes; "Save workflow" is the theme's filled button (its `styleFrom` goes); the success and error feedback keep their two keys on a `MaestroFeedback`; a health check's state carries an icon; the evidence's JSON and logs are in mono inside a pane; the pinned widths (640, 500, the 16 px gap) hold; the update panel's actions stay at least 44 px.
- [ ] **Step 2:** Move them. With this task the guards' allow-lists are empty apart from the named exceptions. **Step 3:** The gate; capture the four areas. Commit per page.

### Task 9: Logo, icons and the mark in the app

**Files:** `windows/runner/resources/app_icon.ico`, `tooling/packaging/maestro.svg`, `tooling/packaging/icons/maestro-{16,24,32,48,64,128,256,512}.png`, `tooling/packaging/icons/maestro-msix-logo.png` (new), `tooling/packaging/icons/maestro-1024.png` and `generate_icons.py` (removed), `assets/icons/maestro.png`, `assets/brand/mark.png` (+ `2.0x`, `3.0x`), `pubspec.yaml` (the asset and `logo_path`), `test_support/icon_fingerprints.dart` (new), `test/tooling/update_helper_assets_test.dart` (the icon test), `lib/app/maestro_window_chrome.dart` and `authentication_page.dart` (the mark), any document that names the removed script.

- [ ] **Step 1: Tests first:** every copied file by length and fingerprint, byte for byte where a Bifrost checkout holds the set; the old icon's fingerprints forbidden; the `.ico` holds eight images; `package_linux.sh`, the desktop entry and the runner still name the files they read; `logo_path` names the new logo and the file is square and at least 1024 px; the mark is 32 px in the identity panel and 20 px in the title bar, excluded from semantics, and the title bar's row still has six children.
- [ ] **Step 2:** Copy by the map of Decision 12 from Task 0's `dist/`; record its commit in the fingerprints file; place the mark.
- [ ] **Step 3:** The gate; capture `auth-sign-in` and `workbench-project`. Commits: `feat: take bifrost's icons`, `feat: show the mark in the title bar and sign-in`.

### Task 10: Documents, changelog and the final capture

**Files:** `CHANGELOG.md`, `CONTRIBUTING.md` (a short "The look" section: the one rule, the frame's pieces, the guards, the wrapper and the harness, how icons are refreshed), `docs/development/` (what the redesign made false), `README.md` only if a sentence became false.

- [ ] **Step 1:** Write them, the changelog under `[Unreleased]` in the file's voice: Changed for the look, Fixed only for a fault of the released app that a test now pins (the terminal's toolbar in the light theme, if Task 1 confirmed it).
- [ ] **Step 2: Final capture** (`SHOTS=after`), copied beside the "before" set; compare the lists of overflows.
- [ ] **Step 3: The report for the pull request:** existing tests changed and why; states with no "before"; what is listed for the owner; Bifrost's backlog; what was not run (Windows, a real desktop).
- [ ] **Step 4:** Commit: `docs: record the redesign`.

## Listed for the owner (not done by this plan)

- "Sign in with Windows" and "Use Windows credentials" are shown on Linux too (a text and behaviour matter; an integration test expects it).
- The narrow layout (drawers, bottom bar) cannot be reached at the 900 px minimum window, but is kept and tested.
- The navigator, the inspector and the terminal cannot be resized.
- The status strip repeats the project's name; "PROJECTS" is in capitals where the family's headings are sentence case.
- A destructive and a non-destructive confirmation differ only by button colour and wording.
- Density: Bifrost has one desktop size (44 px controls). The frame's strips keep 36 px as Maestro's own measure; a compact desktop density for tool-like apps is a question for the design system.
- The status strip is no longer filled with the accent (Decision 5).
