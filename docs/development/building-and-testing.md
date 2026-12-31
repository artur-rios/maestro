# Building and Testing

Maestro pins Flutter 3.50.4 in `.fvmrc`; that Flutter release bundles Dart 3.14.4, while `pubspec.yaml` declares the compatible Dart 3.x range. Use the pinned Flutter toolchain for local commands and CI parity.

## Windows prerequisites

- Windows 10 or newer.
- Flutter 3.50.4 on `PATH`, with Windows desktop enabled.
- Visual Studio Build Tools with Desktop development with C++, MSVC, CMake, Ninja, and a Windows SDK.
- Git and PowerShell.

The repository supplies the two UTF conversion helpers required by the Windows secure-storage plugin, so a minimal Build Tools installation does not need the full ATL SDK.

## Ubuntu prerequisites

The supported CI baseline is Ubuntu 24.04. Install Flutter 3.50.4 plus:

```bash
sudo apt-get update
sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev \
  libx11-dev libxi-dev libsecret-1-dev libsqlite3-dev libjsoncpp-dev \
  libayatana-appindicator3-dev dbus-x11 gnome-keyring xvfb file
```

The production startup integration test needs a Secret Service. Run it inside a
D-Bus session with an unlocked keyring, as CI does:

```bash
dbus-run-session -- bash -euc '
  printf "\n" | gnome-keyring-daemon --unlock
  xvfb-run -a flutter test integration_test/foundation_startup_integration_test.dart -d linux
'
```

## Clean-clone setup

```bash
git clone https://git.techcraftsmen.net/artur-rios/maestro.git
cd maestro
flutter pub get
dart run build_runner build
```

## Local gates

```bash
dart format --output=none --set-exit-if-changed lib test integration_test test_support tooling
dart run tooling/verify_architecture.dart
dart run tooling/verify_workflows.dart
flutter analyze
flutter test
```

`flutter test` runs one test file per process, one after the other (`dart_test.yaml`), which is the reliable loop on
Windows. The `analyze-test` check runs the same suite as four bundles side by side instead, each compiled once:

```bash
dart run tooling/test_bundles.dart build/test-bundles 4
flutter test --coverage --concurrency 4 build/test-bundles
```

A bundle runs its share of the test files in one isolate, so a test that leaks state into the next file fails there
and not under plain `flutter test`. Files that use the widget binding (`testWidgets`) are bundled apart from the rest,
because the binding, once created, answers every `HttpClient` request in its isolate with HTTP 400.

On Windows, use the repository wrapper when running Flutter tests from a
long worktree path. It gives Sodium native assets a short same-drive temporary
directory without changing your global environment:

```powershell
pwsh -File tooling/test_windows.ps1
```

Run desktop tests separately because each command owns one native application lifecycle:

```powershell
flutter test integration_test/platform/process_tree_integration_test.dart -d windows
flutter test integration_test/platform/windows_argument_passing_integration_test.dart -d windows --dart-define=MAESTRO_TEST_DART="$env:FLUTTER_ROOT\bin\cache\dart-sdk\bin\dart.exe"
flutter test integration_test/foundation_startup_integration_test.dart -d windows
flutter test integration_test/performance/concurrent_streams_integration_test.dart -d windows
flutter build windows --release
```

Use `-d linux` under `xvfb-run -a` for the matching Ubuntu commands, followed by `flutter build linux --release`.

Generated Drift code must remain deterministic. After regeneration, `git status --porcelain` must print nothing — CI fails on modified and on new, uncommitted generated files — unless the schema change is intentional and includes a migration fixture.
