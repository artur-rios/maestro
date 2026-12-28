import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../../test_support/pending_counts.dart';

/// The exceptions named for good, by file: see `permanent` below.
typedef _Exceptions =
    Map<
      String,
      ({String decision, String reason, int? writtenBy, Map<String, int?> may})
    >;

/// Bifrost's one rule (`docs/adopting.md` in Bifrost, Decision 14 of the
/// Bifrost redesign, `docs/superpowers/plans/2026-12-27-bifrost-redesign.md`):
/// Maestro changes its look through the theme and the shared widgets, never
/// by restyling a Material widget where it is used. Spacing, radii and sizes
/// come from `BifrostSpace`, `BifrostRadius` and `BifrostSizes`, mono text is
/// `BifrostTextStyles.mono`.
///
/// The theme files (`lib/app/maestro_theme*.dart`, and
/// `lib/app/maestro_terminal_theme.dart` once Task 4 writes it) build the
/// look and are not scanned. Three exceptions are named for good, each in one
/// place and bounded: the frame piece of Decision 2, the terminal dock's dark
/// theme of Decision 6 and the permanent-delete button of Decision 11.
void main() {
  /// Whether [path] is one of the theme files, which build the look.
  bool isThemeFile(String path) =>
      RegExp(r'^lib/app/maestro_theme[\w]*\.dart$').hasMatch(path) ||
      path == 'lib/app/maestro_terminal_theme.dart';

  /// What no file outside the theme files may write, and why.
  final forbidden = <String, RegExp>{
    // `FilledButton.styleFrom(` and its dot shorthand `.styleFrom(`.
    'a button styled by hand': RegExp(r'\bstyleFrom\s*\('),
    'a ButtonStyle built by hand': RegExp(
      r'\bButtonStyle\s*(?:\.\s*new\s*)?\(',
    ),
    // A style given as a dot shorthand (`style: .styleFrom(…)`,
    // `labelStyle: const .new(…)`): the context type names the class.
    'a style as a dot shorthand': RegExp(
      r'\b\w*[sS]tyle\s*:\s*(?:const\s+)?\.\s*\w',
    ),
    // `Theme` cannot be built without `data`, wherever it is passed.
    'a theme overridden for a subtree': RegExp(r'\bTheme\s*(?:\.\s*new\s*)?\('),
    // IconTheme, ListTileTheme, FilledButtonTheme and the rest of their
    // kind, built or merged; not `BifrostTheme.light(`.
    'a component theme overridden for a subtree': RegExp(
      r'\b[A-Z]\w*Theme\s*(?:\.\s*(?:merge|new)\s*)?\(',
    ),
    // ThemeData and every component's …ThemeData, built or derived.
    'a ThemeData built by hand': RegExp(r'\b\w*ThemeData\s*(?:\.\s*\w+\s*)?\('),
    'the ambient theme changed and passed on': RegExp(
      r'(?:\bTheme\s*\.\s*of\s*\([^)]*\)|\b\w*[tT]heme|\bcolorScheme)'
      r'\s*\.\s*copyWith\s*\(',
    ),
    'a text style built by hand': RegExp(r'\bTextStyle\s*(?:\.\s*new\s*)?\('),
    'a font weight typed by hand': RegExp(
      r'\bFontWeight\s*\.|\bfontWeight\s*:\s*(?:const\s+)?\.\s*\w',
    ),
    // `'monospace'`, `'MesloLGM Nerd Font'`: mono text is
    // BifrostTextStyles.mono, the terminal's font its theme's.
    'a font family named by hand': RegExp(r'\bfontFamily\s*:'),
    'a density typed by hand': RegExp(r'\bVisualDensity\b|\bvisualDensity\s*:'),
    // `OutlineInputBorder(`, `InputBorder.none`, a field's own borders.
    'an input border built by hand': RegExp(
      r'\b\w*InputBorder\b|'
      r'\b(?:enabled|focused|error|focusedError|disabled)Border\s*:|'
      r'\bborder\s*:\s*(?:const\s+)?\.\s*none\b',
    ),
    // `BorderRadius.circular(4)`, `Radius.circular(x)` and their dot
    // shorthands (`borderRadius: .circular(4)`, `.all(.circular(4))`);
    // not a radius of Bifrost's, `Radius.circular(BifrostRadius.card)`.
    'a radius typed by hand': RegExp(
      r'\.\s*(?:circular|elliptical)\s*\(\s*(?!BifrostRadius\s*\.)',
    ),
  };

  /// The exceptions named for good, each with its Decision and the patterns
  /// of [forbidden] it may match: a count pins how many times, null allows
  /// any number, only until the task that writes it pins one. An exception a
  /// later task writes carries that task in `writtenBy`; once written, the
  /// task takes `writtenBy` off and pins every count (the scan asks for
  /// both), and the counts hold.
  const _Exceptions permanent = {
    'lib/app/maestro_frame.dart': (
      decision: 'Decision 2',
      reason:
          "the frame's measures: the strips' buttons at an explicit 36 px "
          '(IconButtonTheme, TextButtonTheme, IconTheme and the one '
          "ButtonStyle), the navigator's compact rows (ListTileTheme) and "
          "the dialogs' "
          '440 px cap (DialogTheme, Decision 8), given once here',
      writtenBy: null,
      may: {
        'a component theme overridden for a subtree': 5,
        'a ThemeData built by hand': 3,
        'a ButtonStyle built by hand': 1,
      },
    ),
    'lib/features/terminal/presentation/workbench_terminal_dock.dart': (
      decision: 'Decision 6',
      reason:
          "the dock is drawn under Maestro's dark theme in both "
          'brightnesses, by one Theme(data:)',
      writtenBy: 4,
      may: {'a theme overridden for a subtree': 1},
    ),
    'lib/features/projects/presentation/project_workspace_page.dart': (
      decision: 'Decision 11',
      reason:
          "the permanent-delete confirmation's filled button in the "
          'destructive colour (Bifrost has no danger style)',
      writtenBy: null,
      may: {'a button styled by hand': 1},
    ),
  };

  /// The files that still restyle by hand today, each with the task of the
  /// plan that clears it and how many times it matches each pattern of
  /// [forbidden], beyond its permanent exception. The list only shrinks: a
  /// count that goes up fails, one that goes down fails until it is lowered
  /// here, and a file that no longer breaks the rule until it is taken off.
  const pending = <String, ({int task, String what, Map<String, int> counts})>{
    // Task 3: the frame.
    'lib/app/maestro_window_chrome.dart': (
      task: 3,
      what: "the window controls' ButtonStyle",
      counts: {'a ButtonStyle built by hand': 1},
    ),
    'lib/app/workbench_inspector.dart': (
      task: 3,
      what: "the values' font weight",
      counts: {'a font weight typed by hand': 1},
    ),
    'lib/app/workbench_status_bar.dart': (
      task: 3,
      what: "the strip's fallback text style",
      counts: {'a text style built by hand': 1},
    ),
    // Task 4: the terminal dock and the run output's box; the rest of
    // the active runs is Task 7's.
    'lib/features/terminal/presentation/workbench_terminal_dock.dart': (
      task: 4,
      what:
          "the tab's styleFrom, the selected tab's weight, Meslo's "
          "TextStyle and family, a session message's radius",
      counts: {
        'a button styled by hand': 1,
        'a text style built by hand': 1,
        'a font weight typed by hand': 2,
        'a font family named by hand': 1,
        'a radius typed by hand': 1,
      },
    ),
    'lib/features/runs/presentation/active_runs_panel.dart': (
      task: 7,
      what:
          "the output box's monospace family and radius (Task 4); the "
          "error lines' TextStyle, the run card's radius and bold title",
      counts: {
        'a text style built by hand': 2,
        'a font weight typed by hand': 1,
        'a font family named by hand': 1,
        'a radius typed by hand': 2,
      },
    ),
    // Task 5: authentication, the recovery codes, the appearance
    // selector, the startup failure.
    'lib/features/authentication/presentation/authentication_page.dart': (
      task: 5,
      what:
          "every field's OutlineInputBorder, the error lines' TextStyle, "
          "the message box's radius",
      counts: {
        'a text style built by hand': 2,
        'an input border built by hand': 8,
        'a radius typed by hand': 1,
      },
    ),
    'lib/features/authentication/presentation/recovery_code_dialog.dart': (
      task: 5,
      what: "the codes' monospace style",
      counts: {
        'a text style built by hand': 1,
        'a font family named by hand': 1,
      },
    ),
    // Task 6: the workspace and the project tools.
    'lib/features/projects/presentation/project_workspace_page.dart': (
      task: 6,
      what:
          "the navigator rows' and actions' VisualDensity.compact (Task 3's "
          "frame piece), the lifecycle messages' radius",
      counts: {'a density typed by hand': 6, 'a radius typed by hand': 2},
    ),
    // Task 7: run start, active runs, delivery.
    'lib/features/runs/presentation/run_start_panel.dart': (
      task: 7,
      what: "the summary box's radius",
      counts: {'a radius typed by hand': 1},
    ),
    // Task 8: workflows, foundation, history, updates.
    'lib/features/workflows/presentation/workflow_editor_page.dart': (
      task: 8,
      what:
          "the save button's styleFrom, the error line's TextStyle, the "
          "feedback's radius",
      counts: {
        'a button styled by hand': 1,
        'a text style built by hand': 1,
        'a radius typed by hand': 1,
      },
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

  /// The patterns the file at [path] may match by its permanent exception
  /// and matches more often in [source] than pinned.
  List<String> overused(String path, String source) => [
    for (final MapEntry(key: what, value: times)
        in (permanent[path]?.may ?? const <String, int?>{}).entries)
      if (times != null && count(source, what) > times)
        '$path: $what ${count(source, what)} times, allowed $times',
  ];

  /// What [source], the file at [path], writes that its permanent exception
  /// does not allow: every pattern it is not named for, and a named one
  /// matched more often than pinned.
  List<String> offences(String path, String source) => [
    for (final what in matches(source))
      if (!(permanent[path]?.may.containsKey(what) ?? false)) '$path: $what',
    ...overused(path, source),
  ];

  /// How the file at [path], on the [pending] list, differs from the counts
  /// pinned there; its permanent exception is held to its own count.
  List<String> pendingProblems(String path, String source) => [
    ...overused(path, source),
    ...pendingCountProblems(
      path: path,
      task: pending[path]!.task,
      expected: pending[path]!.counts,
      found: {
        for (final what in matches(source))
          if (!(permanent[path]?.may.containsKey(what) ?? false))
            what: count(source, what),
      },
    ),
  ];

  /// The complement of the scan: an exception no longer used, or used
  /// another number of times than pinned, is an allowance the next change
  /// could use unnoticed. One a later task writes is not there yet; once it
  /// is, that task takes `writtenBy` off and pins every count.
  List<String> exceptionProblems(
    _Exceptions exceptions,
    Map<String, String> all,
  ) {
    final wrong = <String>[];
    for (final MapEntry(
          key: path,
          value: (:decision, reason: _, :writtenBy, :may),
        )
        in exceptions.entries) {
      final source = all[path];
      final used =
          source != null && may.keys.any((what) => count(source, what) > 0);
      if (writtenBy != null) {
        if (used) {
          wrong.add(
            '$path ($decision): written now; take off its writtenBy '
            '(Task $writtenBy) and pin its counts',
          );
        }
        continue;
      }
      if (source == null) {
        wrong.add('$path ($decision): no such file');
        continue;
      }
      for (final MapEntry(key: what, value: times) in may.entries) {
        final found = count(source, what);
        if (found == 0) {
          wrong.add(
            '$path ($decision): $what 0 times, named $times; take it off',
          );
        } else if (times == null) {
          wrong.add(
            '$path ($decision): $what $found times with no count; the task '
            'that wrote the file (Task 3 for the frame) pins it to $found',
          );
        } else if (found != times) {
          wrong.add('$path ($decision): $what $found times, named $times');
        }
      }
    }
    return wrong;
  }

  test(
    'GivenEachWayOfRestylingByHand_WhenItIsWritten_ThenAPatternCatchesIt',
    () {
      const samples = <String>[
        'OutlinedButton.styleFrom(minimumSize: const Size(48, 48))',
        'style: .styleFrom(minimumSize: const Size(48, 48)),',
        'style: const .new(fontSize: 12),',
        'labelStyle: const .new(fontSize: 12),',
        'hintStyle: .new(color: c),',
        'textStyle: .lerp(a, b, t),',
        'ButtonStyle(backgroundColor: x)',
        'ButtonStyle.new(backgroundColor: x)',
        'Theme.new(data: theme, child: x)',
        'ListTileTheme.new(dense: true, child: x)',
        'FilledButtonThemeData.new(style: s)',
        'TextStyle.new(fontSize: 12)',
        'const TextStyle . new(fontSize: 12)',
        'Theme(data: theme, child: x)',
        'Theme(\n  key: k,\n  data: theme,\n  child: x,\n)',
        'IconTheme(data: d, child: x)',
        'ListTileTheme(dense: true, child: x)',
        'ListTileTheme.merge(dense: true, child: x)',
        'ThemeData(brightness: Brightness.dark)',
        'ThemeData.light()',
        'FilledButtonThemeData(style: s)',
        'Theme.of(context).copyWith(dividerColor: c)',
        'theme.copyWith(dividerColor: c)',
        'Theme.of(context).textTheme.copyWith(bodyMedium: s)',
        'Theme.of(context).colorScheme.copyWith(primary: c)',
        "const TextStyle(fontFamily: 'monospace')",
        'fontWeight: FontWeight.w600,',
        'fontWeight: .w600,',
        "fontFamily: 'monospace',",
        'visualDensity: VisualDensity.compact,',
        'visualDensity: .compact,',
        'border: OutlineInputBorder(),',
        'border: InputBorder.none,',
        'border: .none,',
        'focusedBorder: x,',
        'BorderRadius.circular(4)',
        'BorderRadius.circular(tokens.smallRadius)',
        'Radius.circular(7)',
        'borderRadius: .circular(4),',
        'borderRadius: .all(.circular(4)),',
        'BorderRadius.all(Radius.elliptical(4, 2))',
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
    'GivenTheWaysTheLookIsMeantToBeWritten_WhenScanned_ThenNoPatternMatches',
    () {
      const samples = <String>[
        'BifrostTheme.light(accent: BifrostAccents.maestro)',
        'BifrostTheme.dark(accent: BifrostAccents.maestro)',
        'ThemeData maestroTheme(Brightness brightness) {',
        'theme: maestroTheme(Brightness.light),',
        'MaestroThemeTokens.of(context).toolbarHeight',
        'final tokens = MaestroThemeTokens(',
        'style: Theme.of(context).textTheme.bodyMedium,',
        'style: BifrostTextStyles.mono,',
        'labelStyle: BifrostTextStyles.mono,',
        'hintStyle: Theme.of(context).textTheme.bodySmall,',
        'final TextStyle? style;',
        'BifrostTheme.of(context)',
        'theme.textTheme.labelSmall?.copyWith(color: scheme.onSurface)',
        'BorderRadius.circular(BifrostRadius.card)',
        'Radius.circular(BifrostRadius.field)',
        'padding: .all(8),',
        'alignment: .center,',
        'border: Border(top: BorderSide(color: c)),',
        'const InputDecoration(labelText: x)',
      ];

      expect(
        {
          for (final sample in samples)
            if (matches(sample).isNotEmpty) sample: matches(sample),
        },
        isEmpty,
        reason: 'these are how the look is meant to be written',
      );
    },
  );

  test('GivenLib_WhenScanned_ThenNothingIsRestyledOutsideTheThemeAndTheNamedExceptions', () {
    final offenders = [
      for (final MapEntry(key: path, value: source) in sources().entries)
        if (!isThemeFile(path) && !pending.containsKey(path))
          ...offences(path, source),
    ];

    expect(
      offenders,
      isEmpty,
      reason:
          'The look comes from the theme and the tokens. Fix it in '
          'Bifrost, or name the exception here with its reason:\n'
          '${offenders.join('\n')}',
    );
  });

  test('GivenTheFilesStillListed_WhenScanned_ThenEachStillRestylesByHand', () {
    final all = sources();
    final cleared = [
      for (final MapEntry(key: path, value: (:task, what: _, counts: _))
          in pending.entries)
        if (!all.containsKey(path))
          '$path (Task $task): no such file, remove me from the list'
        else if (offences(path, all[path]!).isEmpty)
          '$path (Task $task): restyles nothing by hand now, remove me from '
              'the list',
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

  test('GivenAListedFile_WhenItsBreaksChange_ThenItsCountsMustFollow', () {
    List<String> problems(Map<String, int> found) => pendingCountProblems(
      path: 'lib/a.dart',
      task: 7,
      expected: const {'a radius': 2, 'a weight': 1},
      found: found,
    );

    expect(problems({'a radius': 2, 'a weight': 1}), isEmpty);
    expect(problems({'a radius': 3, 'a weight': 1, 'a theme': 1}), [
      'lib/a.dart (Task 7): a radius, expected 2, found 3: a listed file may not break '
          'the rule more than it did; take the new one out',
      'lib/a.dart (Task 7): a theme, expected 0, found 1: a listed file may not break '
          'the rule more than it did; take the new one out',
    ]);
    expect(problems({'a radius': 1}), [
      'lib/a.dart (Task 7): a radius, expected 2, found 1: lower the number to 1 in the '
          'pending list',
      'lib/a.dart (Task 7): a weight, expected 1, found 0: take this pattern off the '
          'pending list, and the file with its last one',
    ]);
  });

  test(
    'GivenAnExceptionBoundToOneUse_WhenASecondIsWritten_ThenTheScanCatchesIt',
    () {
      const path =
          'lib/features/projects/presentation/project_workspace_page.dart';
      const one = 'FilledButton.styleFrom(backgroundColor: d)';

      expect(offences(path, one), isEmpty);
      expect(offences(path, '$one; $one'), [
        '$path: a button styled by hand 2 times, allowed 1',
      ]);
      expect(offences(path, '$one; ButtonStyle(x)'), [
        '$path: a ButtonStyle built by hand',
      ]);
      expect(
        overused(path, '$one; $one'),
        hasLength(1),
        reason: 'the bound holds while the file is on the pending list too',
      );
    },
  );

  test('GivenThePermanentExceptions_WhenScanned_ThenEachIsUsedAsNamed', () {
    final wrong = exceptionProblems(permanent, sources());

    expect(wrong, isEmpty, reason: wrong.join('\n'));
  });

  test(
    'GivenAWrittenExceptionWithNoCount_WhenScanned_ThenItsTaskIsToldToPinIt',
    () {
      const path = 'lib/app/maestro_frame.dart';
      const styled = 'a button styled by hand';
      const all = {path: 'IconButton.styleFrom(); IconButton.styleFrom();'};
      _Exceptions frame({required int? writtenBy, required int? times}) => {
        path: (
          decision: 'Decision 2',
          reason: 'a sample',
          writtenBy: writtenBy,
          may: {styled: times},
        ),
      };

      expect(
        exceptionProblems(frame(writtenBy: 3, times: null), const {}),
        isEmpty,
        reason: 'not written yet',
      );
      expect(exceptionProblems(frame(writtenBy: 3, times: null), all), [
        '$path (Decision 2): written now; take off its writtenBy (Task 3) '
            'and pin its counts',
      ]);
      expect(exceptionProblems(frame(writtenBy: null, times: null), all), [
        '$path (Decision 2): $styled 2 times with no count; the task that '
            'wrote the file (Task 3 for the frame) pins it to 2',
      ]);
      expect(exceptionProblems(frame(writtenBy: null, times: 2), all), isEmpty);
    },
  );
}
