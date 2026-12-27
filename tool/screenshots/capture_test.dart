// Captures the application's screens, in both themes and three window sizes,
// as PNG files: the before-and-after record of the Bifrost redesign.
//
//   flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=before
//   flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=after \
//     --plain-name workbench-project
//
// On the DevOps Server, through the container wrapper
// (`/home/dev/repositories/.superpowers/pilot/maestro/in-container.sh`),
// since `flutter test` builds native code against GTK, sqlite3 and libsecret
// there. The files are written to
// `build/screenshots/<SHOTS>/<state>_<light|dark>_<width>.png` (see
// `capture`). Each state is one test per theme and size, named after its
// file, so `--plain-name <state>` draws one state six times.
//
// What the framework reports while a screen is drawn never fails the run: a
// layout overflow is drawn in its capture and listed in `overflows.txt`, and
// anything else is listed in `exceptions.txt` (see `screenshot_support.dart`).
// Every run ends by saying, and writing to `faults.txt`, how many captures it
// wrote, how many states it did not reach and how many overflows and
// exceptions it listed, zeros included. A run clears the set's three lists
// when it starts, so a `--plain-name` run replaces the lists of an earlier
// full run of the same set with its own: run the whole set again (or into
// another set) before reading them as the set's.
// What does fail a capture, and leaves no picture, is a state the harness did
// not reach: a step of its own that failed, or a window that does not show
// the texts the state is known by, whose picture would be mistaken for it.
//
// The windows: 900 x 640 (the smallest the application allows, the medium
// layout with the inspector in a drawer), 1280 x 800 and 1920 x 1080 (the
// wide layout). Every screen is drawn as Linux, at one pixel per logical
// pixel, with reduced motion. The theme is the one a user chose: the stored
// appearance preference says light or dark, and the platform says the other.
//
// What the pictures cannot show:
// - The fonts are the application's own (Bifrost's Geist and JetBrains Mono,
//   Meslo for the terminal), except `monospace`, which the recovery codes,
//   the run output and the terminal's fallback still name and a desktop
//   resolves through fontconfig: Meslo stands in for it (see
//   `loadScreenshotFonts`).
// - A real shell: the terminal's sessions are fakes that write ANSI text.
// - Hover and pressed states, and the narrow layout (under 720 pixels, which
//   no window of the application reaches).
//
// The harness lives outside `test/` on purpose: `tooling/test_bundles.dart`
// reads `test/` only, so the suite never runs it, and it asserts nothing
// about the look.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'screens.dart';
import 'screenshot_support.dart';

const List<Size> _sizes = <Size>[
  Size(900, 640),
  Size(1280, 800),
  Size(1920, 1080),
];

const List<(ThemeMode, Brightness)> _themes = <(ThemeMode, Brightness)>[
  (ThemeMode.light, Brightness.light),
  (ThemeMode.dark, Brightness.dark),
];

void main() {
  setUpAll(() async {
    requireRepositoryRoot();
    await loadScreenshotFonts();
    clearRecordedFaults();
  });
  tearDownAll(reportRecordedFaults);

  for (final screen in screens) {
    for (final (mode, brightness) in _themes) {
      for (final size in _sizes) {
        _shoot(screen, mode, brightness, size);
      }
    }
  }
}

/// Draws [screen] in the theme [mode] and window [size], and writes it to the
/// set's folder.
void _shoot(Screen screen, ThemeMode mode, Brightness brightness, Size size) {
  final width = size.width.round();
  final shot = captureName(screen.name, brightness, width);

  testWidgets(shot, (tester) async {
    // flutter_test paints every elevation shadow as a solid black outline;
    // the application draws a soft one. Put back before the framework checks
    // its debug variables.
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    // The platform says the other brightness, so the theme drawn is the one
    // the stored preference chose and nothing else; except for a screen drawn
    // before the preference is read (the startup failure), whose theme is
    // the platform's.
    tester.platformDispatcher.platformBrightnessTestValue =
        screen.platformTheme == (brightness == Brightness.dark)
        ? Brightness.dark
        : Brightness.light;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    // Reduced motion: transitions come to rest at once, so every screen is
    // drawn the same way every run.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    // The application ships for Linux and Windows only; a widget test's
    // default platform is Android.
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    // A release build draws no "DEBUG" ribbon.
    WidgetsApp.debugAllowBannerOverride = false;
    addTearDown(() => WidgetsApp.debugAllowBannerOverride = true);

    discardCapture(screen.name, brightness, width);

    // What the framework reports while the screen is drawn is kept here and
    // sorted below, rather than failing the test at the first overflow.
    final reported = <FlutterErrorDetails>[];
    final unreached = <String>[];
    final handler = FlutterError.onError;
    FlutterError.onError = reported.add;

    try {
      await openScreen(tester, screen, mode);
      // Looked for in the window as it is about to be drawn: a text built
      // below the fold, or under a clip, is not in the picture.
      for (final text in missingFromWindow(tester, screen)) {
        unreached.add('the window does not show "$text"');
      }
      if (unreached.isEmpty) {
        await capture(tester, screen.name, brightness);
      }
    } on Object catch (error) {
      // The harness's own step failed (a tap found nothing, a capture could
      // not be written): the state was not reached.
      unreached.add(describeFault(error));
    } finally {
      FlutterError.onError = handler;
    }

    // Sorted and described while the tree they name is still there.
    recordOverflows(shot, [
      for (final details in reported)
        if (isOverflow(details)) details,
    ]);
    for (final details in reported) {
      if (!isOverflow(details)) {
        recordException(
          shot,
          describeFault(details.exception, details: details),
        );
      }
    }

    // The tree goes before the test ends, and with it what the screens keep
    // (an open dialog, a terminal, a pending load).
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));

    if (unreached.isNotEmpty) {
      recordUnreached();
      discardCapture(screen.name, brightness, width);
      fail('$shot was not reached: ${unreached.join('; ')}');
    }
  });
}
