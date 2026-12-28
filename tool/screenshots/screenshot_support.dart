import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bifrost_ui/testing.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Which set of screenshots a run writes: `--dart-define=SHOTS=<set>`, and
/// `after` when the flag is absent.
const String screenshotSet = String.fromEnvironment(
  'SHOTS',
  defaultValue: 'after',
);

/// The name a theme goes by in a capture's file and in a recorded fault.
String themeName(Brightness brightness) =>
    brightness == Brightness.dark ? 'dark' : 'light';

/// The name a capture's file and its faults go by: `<name>_<theme>_<width>`.
String captureName(String name, Brightness brightness, int width) =>
    '${name}_${themeName(brightness)}_$width';

// --- Fonts ------------------------------------------------------------------

Future<void>? _fontsLoading;

/// What a run's text and icons are drawn with, said at the end of the run so
/// a capture is never read as drawn in a font the application does not ship.
final List<String> fontsUsed = <String>[];

/// Loads the fonts a capture is drawn with, so text is drawn with letters and
/// icons with glyphs instead of the test engine's boxes.
///
/// The test engine answers any family it does not know with its own box
/// font, and the first family a style names wins: a `fontFamilyFallback` is
/// never reached. So every family the application names is registered here:
///
/// - the interface fonts ([_loadInterfaceFont], the one place they are
///   chosen): Bifrost's Geist and JetBrains Mono;
/// - the Material icons, from the Flutter SDK's cache (the file the
///   application bundles through `uses-material-design: true`);
/// - Meslo (`MesloLGM Nerd Font`), the terminal's font, from the
///   application's own `FontManifest.json`;
/// - `monospace`, the family the recovery codes still name, which a Linux
///   desktop resolves through fontconfig (to DejaVu Sans Mono, usually).
///   Meslo stands in for it: it is drawn from the same Bitstream Vera
///   outlines. Keep it only while something in `lib/` still asks for the
///   family `monospace` first (the recovery codes do until Task 5 of the
///   Bifrost redesign; the terminal names it only as Meslo's fallback, which
///   is never reached); then take it out, with its note in
///   `capture_test.dart`.
///
/// Fails unless every font is found. Call it once, before the first frame;
/// calling it again does nothing more.
Future<void> loadScreenshotFonts() => _fontsLoading ??= _loadFonts();

Future<void> _loadFonts() async {
  await _loadInterfaceFont();

  final materialFonts = _flutterMaterialFonts();
  final icons = FontLoader('MaterialIcons')
    ..addFont(_fileBytes('${materialFonts.path}/MaterialIcons-Regular.otf'));
  await icons.load();
  fontsUsed.add('icons: MaterialIcons (the Flutter SDK cache)');

  final manifest = json.decode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<Object?>;
  final meslo = manifest.cast<Map<String, Object?>>().where(
    (entry) => entry['family'] == 'MesloLGM Nerd Font',
  );
  if (meslo.isEmpty) {
    throw StateError(
      'Meslo is not in the FontManifest.json: is the `MesloLGM Nerd Font` '
      'family still under `fonts:` in pubspec.yaml?',
    );
  }
  for (final family in <String>['MesloLGM Nerd Font', 'monospace']) {
    final loader = FontLoader(family);
    for (final font in meslo.single['fonts']! as List<Object?>) {
      final asset = (font! as Map<String, Object?>)['asset']! as String;
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
  fontsUsed.add(
    'terminal: MesloLGM Nerd Font (the application bundle); `monospace`: '
    'Meslo standing in for the desktop monospace font',
  );
}

/// The interface fonts: Bifrost's Geist and JetBrains Mono, which every
/// text style of Bifrost's theme names, as the application ships them
/// (bundled by `bifrost_ui`). `loadBifrostFonts` registers every family of
/// the application's `FontManifest.json` (Meslo among them) under the names
/// the theme asks for.
Future<void> _loadInterfaceFont() async {
  await loadBifrostFonts();
  fontsUsed.add(
    'text: Geist and JetBrains Mono (bifrost_ui, as the application ships '
    'them)',
  );
}

/// The Flutter SDK's `bin/cache/artifacts/material_fonts`, found above the
/// test engine that runs this (`bin/cache/artifacts/engine/.../flutter_tester`).
Directory _flutterMaterialFonts() {
  final roots = <String?>[
    Platform.environment['FLUTTER_ROOT'],
    for (
      var directory = File(Platform.resolvedExecutable).parent;
      directory.parent.path != directory.path;
      directory = directory.parent
    )
      directory.path,
  ];
  for (final root in roots.nonNulls) {
    for (final candidate in <String>[
      '$root/bin/cache/artifacts/material_fonts',
      '$root/artifacts/material_fonts',
      '$root/material_fonts',
    ]) {
      final directory = Directory(candidate);
      if (directory.existsSync()) return directory;
    }
  }
  throw StateError(
    'The Flutter SDK cache (bin/cache/artifacts/material_fonts) was not '
    'found above ${Platform.resolvedExecutable}.',
  );
}

Future<ByteData> _fileBytes(String path) async {
  final bytes = await File(path).readAsBytes();
  return ByteData.sublistView(bytes);
}

// --- Captures ---------------------------------------------------------------

File _captureFile(String name, Brightness brightness, int width) => File(
  'build/screenshots/$screenshotSet/'
  '${captureName(name, brightness, width)}.png',
);

/// Deletes the file the capture [name] would be written to, so that a capture
/// that fails leaves no image of an earlier run behind it. Call it before the
/// screen is pumped.
void discardCapture(String name, Brightness brightness, int width) {
  final file = _captureFile(name, brightness, width);
  if (file.existsSync()) file.deleteSync();
}

/// Fails at once unless the run started at the repository's root: the
/// captures and the lists of faults are written to `build/screenshots/`,
/// relative to the directory the run started in.
void requireRepositoryRoot() {
  final pubspec = File('pubspec.yaml');
  if (!pubspec.existsSync() ||
      !pubspec.readAsStringSync().contains(
        RegExp(r'^name: maestro$', multiLine: true),
      ) ||
      !File('tool/screenshots/capture_test.dart').existsSync()) {
    throw StateError(
      'Run the screenshot harness from the root of maestro (where '
      'pubspec.yaml is), not from ${Directory.current.path}: '
      'flutter test tool/screenshots/capture_test.dart --dart-define=SHOTS=<set>',
    );
  }
}

/// Whether [element] is drawn in the window as it stands: laid out, its
/// middle inside the window and inside every clip above it (a scrolled list's
/// viewport, a dialog's rounded shape), and under no opacity of nought. A row
/// a list builds below the fold, ready to scroll in, is not drawn.
bool isInWindow(WidgetTester tester, Element element) {
  final object = element.renderObject;
  if (object is! RenderBox || !object.attached || !object.hasSize) {
    return false;
  }
  // Global coordinates are the window's physical pixels (the ratio is 1).
  var shown = Offset.zero & tester.view.physicalSize;
  RenderObject child = object;
  for (var parent = child.parent; parent != null; parent = parent.parent) {
    if (parent is RenderOpacity && parent.opacity == 0) return false;
    if (parent is RenderAnimatedOpacity && parent.opacity.value == 0) {
      return false;
    }
    if (parent.describeApproximatePaintClip(child) case final clip?) {
      shown = shown.intersect(
        MatrixUtils.transformRect(parent.getTransformTo(null), clip),
      );
    }
    child = parent;
  }
  final box = MatrixUtils.transformRect(
    object.getTransformTo(null),
    Offset.zero & object.size,
  );
  return shown.contains(box.center);
}

/// The element at the end of the tree's first-child chain: under the app's
/// Theme whatever the widgets in between are.
Element _leaf(WidgetTester tester) {
  Element leaf = tester.binding.rootElement!;
  var more = true;
  while (more) {
    more = false;
    leaf.visitChildren((child) {
      if (!more) {
        leaf = child;
        more = true;
      }
    });
  }
  return leaf;
}

/// Has the pictures on screen (the mark) decoded and drawn: decoding is real
/// work, which the test's clock does not run, and an [Image] not yet decoded
/// is captured as an empty box of its size.
Future<void> _decodeImages(WidgetTester tester) async {
  final images = find.byType(Image).evaluate().toList();
  await tester.runAsync(() async {
    for (final element in images) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump();
}

/// Writes what the pumped window shows to
/// `build/screenshots/<set>/<name>_<theme>_<width>.png`, at one pixel per
/// logical pixel. Fails unless the app resolved the [brightness] asked for:
/// the capture would be written under the wrong name.
Future<void> capture(
  WidgetTester tester,
  String name,
  Brightness brightness,
) async {
  final view = tester.view;
  final size = view.physicalSize / view.devicePixelRatio;
  final resolved = Theme.of(_leaf(tester)).brightness;
  if (resolved != brightness) {
    throw StateError(
      'The capture "$name" asked for the ${themeName(brightness)} theme (the '
      "stored appearance preference), but the app's tree resolved the "
      '${themeName(resolved)} one.',
    );
  }
  await _decodeImages(tester);
  final file = _captureFile(name, resolved, size.width.round());
  final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;

  await tester.runAsync(() async {
    final image = await layer.toImage(Offset.zero & size, pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();

    if (bytes == null) {
      throw StateError('Encoding ${file.path} as a PNG gave no bytes.');
    }
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes.buffer.asUint8List());
    _captured++;
  });
}

// --- Faults -----------------------------------------------------------------
//
// Two lists, kept apart on purpose, and neither fails the run. A layout
// overflow is a fault of the look, and the image shows where it is: the
// capture is written with the overflow's stripes in it and listed in
// `overflows.txt` (once, with every distinct overflow it had). Anything else
// the framework reports while a screen is drawn is listed in
// `exceptions.txt`, and the capture is still written: it shows the
// application as it stood. Neither file exists unless something was listed
// in it. What every run recorded, nothing included, is said at its end and
// written to `faults.txt`: how many captures were written, how many states
// were not reached, how many captures overflowed and how many exceptions
// were listed, so that a folder with no list in it is never the only
// evidence that a run found nothing.

File _faultFile(String name) => File('build/screenshots/$screenshotSet/$name');

final File _exceptionsFile = _faultFile('exceptions.txt');
final File _overflowsFile = _faultFile('overflows.txt');
final File _countsFile = _faultFile('faults.txt');

int _captured = 0;
int _unreached = 0;
int _exceptions = 0;
int _overflows = 0;

/// Deletes the set's `exceptions.txt`, `overflows.txt` and `faults.txt`, so
/// an old run's are never mistaken for this one's. Call it at the start of a
/// run.
void clearRecordedFaults() {
  _captured = 0;
  _unreached = 0;
  _exceptions = 0;
  _overflows = 0;
  for (final file in <File>[_exceptionsFile, _overflowsFile, _countsFile]) {
    if (file.existsSync()) file.deleteSync();
  }
}

/// Counts a state the harness did not reach: its test fails, and no
/// capture is written for it.
void recordUnreached() => _unreached++;

void _append(File file, String line) {
  file.parent.createSync(recursive: true);
  file.writeAsStringSync('$line\n', mode: FileMode.append);
}

/// Whether [details] is a layout overflow: the report a render object makes
/// when it is laid out larger than the room it was given ("A RenderFlex
/// overflowed by 98 pixels on the right."), and nothing else that happens to
/// use the word.
bool isOverflow(FlutterErrorDetails details) {
  final exception = details.exception;
  return exception is FlutterError &&
      RegExp(r'^A Render\w+ overflowed by ').hasMatch(exception.message);
}

/// The first line of [error] and, for an error the framework reports, the
/// widget that caused it, with the package and file it was created in when
/// the report says.
String describeFault(Object error, {FlutterErrorDetails? details}) {
  final lines = (details?.toString() ?? error.toString()).split('\n');
  final first = (details?.exceptionAsString() ?? error.toString())
      .split('\n')
      .first;
  final buffer = StringBuffer(first);
  final marker = lines.indexWhere(
    (line) => line.contains('error-causing widget was'),
  );

  if (marker >= 0 && marker + 1 < lines.length) {
    buffer.write(' | ${lines[marker + 1].trim()}');
    final created = lines
        .skip(marker + 1)
        .take(3)
        .map(
          (line) =>
              RegExp(r'[\w.-]+/lib/\S+:\d+:\d+').firstMatch(line)?.group(0),
        )
        .nonNulls;
    if (created.isNotEmpty) buffer.write(' at ${created.first}');
  }
  return buffer.toString();
}

/// Lists the layout overflows of the capture [capture] in `overflows.txt`, on
/// one line: the same message at the same place is said once.
void recordOverflows(String capture, List<FlutterErrorDetails> overflows) {
  if (overflows.isEmpty) return;
  final described = <String>{
    for (final details in overflows)
      describeFault(details.exception, details: details),
  };
  _append(_overflowsFile, '$capture: ${described.join(' ;; ')}');
  _overflows++;
}

/// Lists a fault of the capture [capture] in `exceptions.txt`.
void recordException(String capture, String description) {
  _append(_exceptionsFile, '$capture: $description');
  _exceptions++;
}

/// Says loudly, at the end of a run, which fonts drew it and what it
/// recorded, nothing included: the captures written, the states not
/// reached, the captures that overflowed and the exceptions listed, with
/// where each list is. The same counts go to `faults.txt`.
void reportRecordedFaults() {
  final counts =
      '$_captured captures written, $_unreached not reached, '
      '$_overflows with a layout overflow, $_exceptions exceptions';
  _countsFile.parent.createSync(recursive: true);
  _countsFile.writeAsStringSync(
    'set $screenshotSet: $counts\n'
    'drawn with ${fontsUsed.join('; ')}\n',
  );
  // ignore: avoid_print
  print('--- drawn with ${fontsUsed.join('; ')}');
  // ignore: avoid_print
  print('--- set $screenshotSet: $counts (${_countsFile.absolute.path})');
  if (_overflows > 0) {
    // ignore: avoid_print
    print(
      '--- $_overflows capture(s) with a layout overflow, drawn in their '
      'captures: ${_overflowsFile.absolute.path}',
    );
  }
  if (_exceptions > 0) {
    // ignore: avoid_print
    print(
      '!!! $_exceptions exception(s) while capturing: '
      '${_exceptionsFile.absolute.path}',
    );
  }
}
