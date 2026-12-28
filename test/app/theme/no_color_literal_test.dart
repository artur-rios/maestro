import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../test_support/pending_counts.dart';

/// Bifrost's one rule, for colours (Decision 14 of the Bifrost redesign,
/// `docs/superpowers/plans/2026-12-27-bifrost-redesign.md`): every colour
/// comes from the theme, `Theme.of(context)`, `BifrostColors.of(context)` or
/// `MaestroThemeTokens.of(context)`, never from a literal written where it is
/// used.
///
/// The analyzer has no rule for this, so the check is a test. It scans the
/// source rather than the widget tree: a literal reached only in the dark
/// theme's error state would never be caught by drawing.
///
/// The theme files are where Maestro's own colours live: the terminal's
/// output colours, dark in both brightnesses (Decision 6), in
/// `lib/app/maestro_theme.dart`, and the terminal's palette in
/// `lib/app/maestro_terminal_theme.dart` once Task 4 writes it.
void main() {
  /// Whether [path] is one of the theme files, where colours may be named.
  bool isThemeFile(String path) =>
      RegExp(r'^lib/app/maestro_theme[\w]*\.dart$').hasMatch(path) ||
      path == 'lib/app/maestro_terminal_theme.dart';

  /// What no file outside the theme files may write, and why.
  final forbidden = <String, RegExp>{
    // `Color(0x…)`, `Colors.red`, `Colors.transparent`, `Color.fromARGB(…)`,
    // `CupertinoColors.white`, `MaterialColor(…)`, `ColorSwatch<int>(…)`; not
    // `BifrostColors.of`, a variable of type `Color`, or `Color.lerp`, which
    // is a derivation (below).
    'a colour literal': RegExp(
      r'\b(?:Cupertino)?Colors?\s*\.\s*(?!of\b|lerp\b)[a-zA-Z]|'
      r'\bColor\s*\(|'
      r'\b(?:Material(?:Accent)?Color|ColorSwatch|CupertinoDynamicColor)\b'
      r'\s*(?:<[^>]*>\s*)?(?:\.\s*\w+\s*)?\(',
    ),
    // The same, written as a dot shorthand: the context type names the
    // class, so the pattern above never sees it. Given to a parameter
    // (`backgroundColor: const .new(…)`), to something declared a `Color`
    // (`final Color c = .new(…)`, `Color get c => .new(…)`), either of them
    // at once or as a branch (`color: on ? .new(…) : null`), or anywhere by
    // a constructor only a colour has (`[.fromARGB(…)]`). Not
    // `alignment: .center` or `padding: .all(8)`, which name no colour.
    'a colour as a dot shorthand': RegExp(
      r'(?:\b\w*[cC]olor\s*:|'
      r'\bColor\??\s+(?:get\s+)?\w+\s*(?:\([^()]*\)\s*)?=>?)'
      // What comes before the branch, its calls taken whole.
      r'\s*(?:(?:[^,;(){}]|\((?:[^()]|\([^()]*\))*\))*?(?:\?\s+|:\s*))?'
      r'(?:const\s+)?\.\s*\w|'
      r'(?<!\bColor\s*)\.\s*from(?:ARGB|RGBO)\s*\(',
    ),
    // A colour derived from another is a colour of the application's own,
    // however it is spelled.
    'a colour derived by hand': RegExp(
      r'\.\s*with(?:Values|Opacity|Alpha|Red|Green|Blue)\s*\(|'
      r'\bHS[LV]Color\b|\bColor\s*\.\s*(?:alphaBlend|lerp)\b',
    ),
  };

  /// The files allowed a colour for good, each with the patterns of
  /// [forbidden] it may match and how many times, and why.
  const permanent = <String, ({String reason, Map<String, int> may})>{
    'lib/platform/window/window_manager_desktop_window.dart': (
      reason:
          "the native window's background, transparent so that the "
          'frameless window draws its own; lib/platform is outside the '
          "redesign (Global Constraints), and the window's test pins it",
      may: {'a colour literal': 1},
    ),
  };

  /// The files that still name a colour today, each with the task of the
  /// plan that clears it and how many times it matches each pattern of
  /// [forbidden]. The list only shrinks: a count that goes up fails, one
  /// that goes down fails until it is lowered here, and a file that no
  /// longer breaks the rule until it is taken off.
  const pending = <String, ({int task, String what, Map<String, int> counts})>{
    'lib/app/maestro_window_chrome.dart': (
      task: 3,
      what: "the window controls' transparent overlay",
      counts: {'a colour literal': 1},
    ),
    'lib/app/workbench_inspector.dart': (
      task: 3,
      what: "the inspector's transparent Material",
      counts: {'a colour literal': 1},
    ),
    'lib/features/terminal/presentation/workbench_terminal_dock.dart': (
      task: 4,
      what: "an unselected tab's transparent fill",
      counts: {'a colour literal': 1},
    ),
    'lib/features/runs/presentation/active_runs_panel.dart': (
      task: 4,
      what: "the output box's three fallback colours",
      counts: {'a colour literal': 3},
    ),
    'lib/features/authentication/presentation/authentication_page.dart': (
      task: 5,
      what: "the recovery codes' black barrier",
      counts: {'a colour literal': 1},
    ),
  };

  /// The application's own sources by their path from the package's root,
  /// with `/` on every platform, each with its comment lines taken out.
  Map<String, String> sources() => {
    for (final entity in Directory('lib').listSync(recursive: true))
      if (entity is File && entity.path.endsWith('.dart'))
        if (entity.path.replaceAll(r'\', '/') case final path
            when !path.endsWith('.g.dart') && !path.endsWith('.freezed.dart'))
          path: entity
              .readAsLinesSync()
              .where((line) => !line.trimLeft().startsWith('//'))
              .join('\n'),
  };

  List<String> matches(String source) => [
    for (final MapEntry(key: what, value: pattern) in forbidden.entries)
      if (pattern.hasMatch(source)) what,
  ];

  int count(String source, String what) =>
      forbidden[what]!.allMatches(source).length;

  /// What [source], the file at [path], writes that its permanent exception
  /// does not allow.
  List<String> offences(String path, String source) {
    final may = permanent[path]?.may ?? const <String, int>{};
    return [
      for (final what in matches(source))
        if (!may.containsKey(what))
          '$path: $what'
        else if (count(source, what) != may[what])
          '$path: $what ${count(source, what)} times, allowed ${may[what]}',
    ];
  }

  /// How the file at [path], on the [pending] list, differs from the counts
  /// pinned there. No listed file has a permanent exception too.
  List<String> pendingProblems(String path, String source) =>
      pendingCountProblems(
        path: path,
        task: pending[path]!.task,
        expected: pending[path]!.counts,
        found: {for (final what in matches(source)) what: count(source, what)},
      );

  test(
    'GivenEachWayOfWritingAColour_WhenItIsWritten_ThenAPatternCatchesIt',
    () {
      const samples = <String>[
        'const Color(0xFF6750A4)',
        'Colors.red',
        'Colors.transparent',
        'Colors.black54',
        'Color.fromARGB(255, 0, 0, 0)',
        'Color.fromRGBO(0, 0, 0, 1)',
        'color: .fromARGB(255, 0, 0, 0),',
        'backgroundColor: const .new(0xFF000000),',
        'foregroundColor:\n  .fromRGBO(0, 0, 0, 1),',
        'hoverColor: .new(0x11000000),',
        'scheme.primary.withValues(alpha: 0.5)',
        'scheme.primary.withOpacity(0.5)',
        'scheme.primary.withAlpha(128)',
        'HSLColor.fromColor(c).withLightness(0.5).toColor()',
        'final hsv = HSVColor.fromColor(c);',
        'Color.alphaBlend(a, b)',
        'Color.lerp(a, b, 0.5)',
        'Color.new(0xFF000000)',
        'MaterialColor(0xFF000000, swatch)',
        'MaterialColor.new(0xFF000000, swatch)',
        'MaterialAccentColor(0xFF000000, swatch)',
        'ColorSwatch(0xFF000000, swatch)',
        'const ColorSwatch<int>(0xFF000000, <int, Color>{})',
        'CupertinoColors.systemRed',
        'CupertinoColors.white',
        'CupertinoDynamicColor.withBrightness(color: a, darkColor: b)',
        'final Color c = .fromARGB(255, 0, 0, 0);',
        'const Color c = .new(0xFF000000);',
        'static const Color? c = const .new(0xFF000000);',
        'Color get edge => .new(0xFF000000);',
        'Color edge(bool on) => .new(0xFF000000);',
        'final Color c = on ? a : .new(0xFF000000);',
        'color: cond ? .new(0xFF000000) : null,',
        'color: cond ? null : .new(0xFF000000),',
        'color: isOn(context, 1) ? const .new(0xFF000000) : null,',
        'color: given ?? .new(0xFF000000),',
        '[.fromARGB(255, 0, 0, 0), .fromRGBO(0, 0, 0, 1)]',
      ];

      expect(
        [
          for (final sample in samples)
            if (matches(sample).isEmpty) sample,
        ],
        isEmpty,
        reason: 'no pattern catches these',
      );
    },
  );

  test(
    'GivenTheWaysAColourIsMeantToBeRead_WhenScanned_ThenNoPatternMatches',
    () {
      const samples = <String>[
        'BifrostColors.of(context).accent',
        'Theme.of(context).colorScheme.error',
        'MaestroThemeTokens.of(context).destructive',
        'final Color foreground = scheme.primary;',
        'alignment: .center,',
        'color: on ? scheme.primary : scheme.error,',
        'color: theme?.primary ?? scheme.primary,',
        'color: on ? scheme.primary : null, alignment: .center,',
        'color: pick(context, alignment: .center),',
        'final Color c = on ? scheme.primary : scheme.error;',
        'final Color? background;',
        'Color edge(ColorScheme scheme) => scheme.outline;',
        'Border.fromBorderSide(side)',
        'padding: .all(8),',
        'color: scheme.primary,',
        'colorScheme: scheme,',
        'final withValues = 1;',
      ];

      expect(
        {
          for (final sample in samples)
            if (matches(sample).isNotEmpty) sample: matches(sample),
        },
        isEmpty,
        reason: 'these are how a colour is meant to be read',
      );
    },
  );

  test(
    'GivenLib_WhenScanned_ThenNoColourIsNamedOutsideTheThemeAndTheListedFiles',
    () {
      final offenders = [
        for (final MapEntry(key: path, value: source) in sources().entries)
          if (!isThemeFile(path) && !pending.containsKey(path))
            ...offences(path, source),
      ];

      expect(
        offenders,
        isEmpty,
        reason:
            'Colours come from Theme.of(context), BifrostColors.of(context) '
            'or MaestroThemeTokens.of(context). Read them there, or name the '
            'exception here with its reason:\n${offenders.join('\n')}',
      );
    },
  );

  test('GivenTheFilesStillListed_WhenScanned_ThenEachStillNamesAColour', () {
    final all = sources();
    final cleared = [
      for (final MapEntry(key: path, value: (:task, what: _, counts: _))
          in pending.entries)
        if (!all.containsKey(path))
          '$path (Task $task): no such file, remove me from the list'
        else if (offences(path, all[path]!).isEmpty)
          '$path (Task $task): names no colour now, remove me from the list',
    ];

    expect(cleared, isEmpty, reason: cleared.join('\n'));
  });

  test(
    'GivenTheFilesStillListed_WhenScanned_ThenEachBreaksTheRuleAsOftenAsPinned',
    () {
      final all = sources();
      final problems = [
        for (final path in pending.keys)
          if (all[path] case final source?) ...pendingProblems(path, source),
      ];

      expect(problems, isEmpty, reason: problems.join('\n'));
    },
  );

  test(
    'GivenThePermanentExceptions_WhenScanned_ThenEachIsStillUsedAsNamed',
    () {
      final all = sources();

      expect(
        [
          for (final MapEntry(key: path, value: (reason: _, :may))
              in permanent.entries)
            if (!all.containsKey(path))
              '$path: no such file'
            else
              for (final MapEntry(key: what, value: times) in may.entries)
                if (count(all[path]!, what) != times)
                  '$path: $what ${count(all[path]!, what)} times, named $times',
        ],
        isEmpty,
        reason: 'these exceptions are no longer used as named',
      );
    },
  );

  test(
    'GivenTheThemeFiles_WhenScanned_ThenTheyAreWhereMaestrosOwnColoursLive',
    () {
      // The complement: if no theme file names a colour, the exemption has
      // quietly stopped covering anything.
      final themeSources = [
        for (final MapEntry(key: path, value: source) in sources().entries)
          if (isThemeFile(path)) source,
      ];

      expect(
        themeSources.any(forbidden['a colour literal']!.hasMatch),
        isTrue,
        reason:
            "no theme file names a colour: the terminal's colours have moved "
            'out of them, so the scan above is exempting an empty set',
      );
    },
  );
}
