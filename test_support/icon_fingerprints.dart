/// Maestro's icon set, pinned by length and fingerprint, so a test that needs
/// nothing outside this repository can tell Bifrost's mark from the icon
/// Maestro's own script drew before it (or from any other file put in its
/// place). The fingerprint is 64-bit FNV-1a, written out below: it tells files
/// apart, it is no security check, and it needs no package.
///
/// The files come from the design system: Bifrost renders them into
/// `logos/maestro/dist/` and this repository keeps a byte-for-byte copy of
/// each ([iconSources] says which file goes where; the application does not
/// fetch them at build time). The table below was generated from that
/// `dist/`, not from the copies, at the Bifrost commit [iconSetCommit] names,
/// so the tests show each copy is still Bifrost's file. The set was added
/// after Bifrost's 0.3.0 release, by commit `a0642fd`: the tag `0.3.0` does
/// not hold it.
///
/// When Bifrost renders the set again: copy the files of its
/// `logos/maestro/dist/` here as [iconSources] maps them, then refresh the
/// table (between the markers below) with, from this repository's root and
/// with Bifrost's checkout beside it:
///
///     dart test_support/icon_fingerprints.dart --write [<dist>]
///     dart format test_support/icon_fingerprints.dart
///
/// (`dart`, not `dart run`, which would first run the build hooks of the
/// application's native dependencies.)
/// `<dist>` defaults to [bifrostDist]. Without `--write` it prints the table
/// instead of rewriting this file.
library;

import 'dart:io';

void main(List<String> arguments) {
  final paths = arguments.where((a) => !a.startsWith('--')).toList();
  final dist = paths.isEmpty ? bifrostDist : paths.first;
  final commit = Process.runSync('git', [
    '-C',
    dist,
    'log',
    '-1',
    '--format=%h',
    '--abbrev=7',
    '--',
    '.',
  ]).stdout.toString().trim();

  final table = StringBuffer()
    ..writeln(
      '/// The Bifrost commit whose `logos/maestro/dist/` the table was',
    )
    ..writeln('/// generated from.')
    ..writeln("const iconSetCommit = '$commit';")
    ..writeln()
    ..writeln(
      "/// Each file's path here to the length and fingerprint of Bifrost's.",
    )
    ..writeln('const iconFingerprints = <String, ({int length, String fnv})>{');
  for (final MapEntry(key: path, value: source) in iconSources.entries) {
    final bytes = File('$dist/$source').readAsBytesSync();
    table.writeln(
      "  '$path': (length: ${bytes.length}, fnv: '${fingerprint(bytes)}'),",
    );
  }
  table.writeln('};');

  if (!arguments.contains('--write')) {
    stdout.write(table);
    return;
  }
  final file = File('test_support/icon_fingerprints.dart');
  final source = file.readAsStringSync();
  const begin = '// BEGIN TABLE\n';
  const end = '// END TABLE';
  final start = source.lastIndexOf(begin);
  final stop = source.lastIndexOf(end);
  file.writeAsStringSync(
    '${source.substring(0, start + begin.length)}$table'
    '${source.substring(stop)}',
  );
}

/// Bifrost's set in a checkout beside this repository.
const bifrostDist = '../bifrost/logos/maestro/dist';

/// The Windows executable's, taskbar's and installer's icon.
const windowsIcon = 'windows/runner/resources/app_icon.ico';

/// The Linux packages' scalable icon.
const linuxScalableIcon = 'tooling/packaging/maestro.svg';

/// The MSIX packager's square source.
const msixLogo = 'tooling/packaging/icons/maestro-msix-logo.png';

/// The window icon the Linux runner falls back to, shipped in the bundle.
const bundledIcon = 'assets/icons/maestro.png';

/// The sizes of the hicolor set the Linux packages install.
const linuxIconSizes = <int>[16, 24, 32, 48, 64, 128, 256, 512];

/// Every file of the set: its path in this repository to its path in
/// Bifrost's `logos/maestro/dist/`.
final iconSources = <String, String>{
  windowsIcon: 'windows/app_icon.ico',
  linuxScalableIcon: 'linux/icon.svg',
  for (final size in linuxIconSizes)
    'tooling/packaging/icons/maestro-$size.png': 'linux/icon-$size.png',
  msixLogo: 'windows/msix-logo.png',
  bundledIcon: 'linux/icon-256.png',
  'assets/brand/mark.png': 'flutter/mark.png',
  'assets/brand/2.0x/mark.png': 'flutter/2.0x/mark.png',
  'assets/brand/3.0x/mark.png': 'flutter/3.0x/mark.png',
};

/// 64-bit FNV-1a of [bytes], as 16 hex digits.
String fingerprint(List<int> bytes) {
  var hash = 0xcbf29ce484222325;
  for (final byte in bytes) {
    hash = (hash ^ byte) * 0x100000001b3;
  }
  String half(int value) =>
      (value & 0xffffffff).toRadixString(16).padLeft(8, '0');
  return '${half(hash >>> 32)}${half(hash)}';
}

/// The width and height a PNG's header (IHDR) declares.
(int, int) pngSize(List<int> bytes) {
  int word(int at) =>
      bytes[at] << 24 |
      bytes[at + 1] << 16 |
      bytes[at + 2] << 8 |
      bytes[at + 3];
  return (word(16), word(20));
}

/// The length and fingerprint of each icon Maestro drew for itself (at commit
/// 5729a95): none may remain in the application.
const oldIcons = <({int length, String fnv})>{
  // windows/runner/resources/app_icon.ico
  (length: 114073, fnv: 'e7931140274c1d86'),
  // tooling/packaging/maestro.svg
  (length: 706, fnv: '3cf6fb8e7a837fc6'),
  // tooling/packaging/icons/maestro-16.png to -1024.png
  (length: 736, fnv: '3b4b2a21dc06e2a2'),
  (length: 1197, fnv: '02a9ad29cbe5eb04'),
  (length: 1701, fnv: 'a6ce85780f01d93c'),
  (length: 2626, fnv: '0cfe656874d50e46'),
  (length: 3235, fnv: 'e3fab2bfd0924c57'),
  (length: 6290, fnv: 'dc57b54902513ddc'),
  // maestro-256.png and assets/icons/maestro.png were one file.
  (length: 11923, fnv: 'cda962c7d7211f3d'),
  (length: 23206, fnv: 'fc0f868c550853b3'),
  (length: 13615, fnv: '411f85e07c3ceae0'),
};

// BEGIN TABLE
/// The Bifrost commit whose `logos/maestro/dist/` the table was
/// generated from.
const iconSetCommit = 'a0642fd';

/// Each file's path here to the length and fingerprint of Bifrost's.
const iconFingerprints = <String, ({int length, String fnv})>{
  'windows/runner/resources/app_icon.ico': (
    length: 48896,
    fnv: '0f34461bd634beac',
  ),
  'tooling/packaging/maestro.svg': (length: 401, fnv: '30d1f577178e7859'),
  'tooling/packaging/icons/maestro-16.png': (
    length: 412,
    fnv: '223fd291f4f9dbbd',
  ),
  'tooling/packaging/icons/maestro-24.png': (
    length: 611,
    fnv: '5ced50013ab6c895',
  ),
  'tooling/packaging/icons/maestro-32.png': (
    length: 806,
    fnv: '56a32185fc7a2620',
  ),
  'tooling/packaging/icons/maestro-48.png': (
    length: 1100,
    fnv: '24ef3c60e3c62c2f',
  ),
  'tooling/packaging/icons/maestro-64.png': (
    length: 1384,
    fnv: '145dc6e065080d4d',
  ),
  'tooling/packaging/icons/maestro-128.png': (
    length: 2791,
    fnv: '37d89cae13f032e0',
  ),
  'tooling/packaging/icons/maestro-256.png': (
    length: 5874,
    fnv: 'f335ae9713c87666',
  ),
  'tooling/packaging/icons/maestro-512.png': (
    length: 12263,
    fnv: 'd3f05223963cafa8',
  ),
  'tooling/packaging/icons/maestro-msix-logo.png': (
    length: 36975,
    fnv: '6eb876bc81569ab4',
  ),
  'assets/icons/maestro.png': (length: 5874, fnv: 'f335ae9713c87666'),
  'assets/brand/mark.png': (length: 806, fnv: '56a32185fc7a2620'),
  'assets/brand/2.0x/mark.png': (length: 1384, fnv: '145dc6e065080d4d'),
  'assets/brand/3.0x/mark.png': (length: 2142, fnv: '0513e5966bd8f7b3'),
};
// END TABLE
