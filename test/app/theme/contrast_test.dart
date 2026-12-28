import 'dart:math' as math;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_terminal_theme.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import '../../../test_support/contrast.dart';

/// One pair of colours Maestro composes itself: [foreground] drawn on
/// [background], where, and the ratio WCAG AA asks of it.
typedef _Pair = ({
  String name,
  String where,
  Color Function(ThemeData theme) foreground,
  Color Function(ThemeData theme) background,
  double minimum,
});

MaestroThemeTokens _tokens(ThemeData theme) =>
    theme.extension<MaestroThemeTokens>()!;

BifrostColors _bifrost(ThemeData theme) => theme.extension<BifrostColors>()!;

/// The theme the terminal dock is drawn under in both brightnesses
/// (Decision 6); `workbench_terminal_dock_test.dart` proves that it is.
final ThemeData _dock = maestroTheme(Brightness.dark);

TerminalTheme _terminal(ThemeData theme) =>
    maestroTerminalThemeOf(_tokens(theme));

/// What a program prints in: the default colour and the sixteen ANSI ones.
final List<(String, Color Function(TerminalTheme theme))> _terminalColours = [
  ('foreground', (theme) => theme.foreground),
  ('black', (theme) => theme.black),
  ('red', (theme) => theme.red),
  ('green', (theme) => theme.green),
  ('yellow', (theme) => theme.yellow),
  ('blue', (theme) => theme.blue),
  ('magenta', (theme) => theme.magenta),
  ('cyan', (theme) => theme.cyan),
  ('white', (theme) => theme.white),
  ('bright black', (theme) => theme.brightBlack),
  ('bright red', (theme) => theme.brightRed),
  ('bright green', (theme) => theme.brightGreen),
  ('bright yellow', (theme) => theme.brightYellow),
  ('bright blue', (theme) => theme.brightBlue),
  ('bright magenta', (theme) => theme.brightMagenta),
  ('bright cyan', (theme) => theme.brightCyan),
  ('bright white', (theme) => theme.brightWhite),
];

/// What is asked of the character under the terminal's cursor: 3:1, not the
/// 4.5:1 of text. The cursor is painted over the character, so its opacity
/// parts the two: a stronger cursor shows better on the background and hides
/// the character more. No opacity reaches 3:1 for the cursor and 4.5:1 for
/// the character, and the exception is for one character at a time, which
/// the cursor itself marks.
const double _glyphUnderCursorContrast = 3;

/// The surfaces of the frame a word or an icon sits on, and where.
final List<(String, String, Color Function(ThemeData theme))> _surfaces = [
  (
    'titleBarSurface',
    "the title bar: the window's title, the appearance menu's icon, the "
        'window controls',
    (theme) => _tokens(theme).titleBarSurface,
  ),
  (
    'statusBarSurface',
    "the status strip: the project's name and state, the terminal's "
        'shortcut, the update state',
    (theme) => _tokens(theme).statusBarSurface,
  ),
  (
    'navigatorSurface',
    "the navigator: the projects' rows, the search, the workflow list",
    (theme) => _tokens(theme).navigatorSurface,
  ),
  (
    'workspaceSurface',
    "the workspace: every destination, its toolbar's title and buttons, its "
        'forms and errors',
    (theme) => _tokens(theme).workspaceSurface,
  ),
  (
    'inspectorSurface',
    'the inspector: its title, its labels, its values',
    (theme) => _tokens(theme).inspectorSurface,
  ),
];

/// Every pair of colours Maestro puts together itself rather than takes
/// whole from a Bifrost component, and where. A task that composes a new
/// pair adds it here.
final List<_Pair> _pairs = [
  for (final (surface, where, colour) in _surfaces) ...[
    (
      name: 'onSurface on $surface',
      where: 'text and icons ($where)',
      foreground: (theme) => theme.colorScheme.onSurface,
      background: colour,
      minimum: textContrast,
    ),
    (
      name: 'onSurfaceVariant on $surface',
      where: 'secondary text and the icon buttons ($where)',
      foreground: (theme) => theme.colorScheme.onSurfaceVariant,
      background: colour,
      minimum: textContrast,
    ),
    (
      name: 'focus on $surface',
      where: 'the focused field\'s border and the focus ring ($where)',
      foreground: (theme) => _tokens(theme).focus,
      background: colour,
      minimum: iconContrast,
    ),
  ],
  (
    name: 'primary on titleBarSurface',
    where: "Sign out's words and icon in the title bar",
    foreground: (theme) => theme.colorScheme.primary,
    background: (theme) => _tokens(theme).titleBarSurface,
    minimum: textContrast,
  ),
  (
    name: 'success on inspectorSurface',
    where:
        'the icon of a value in a good state in the inspector (a ready '
        'foundation, a succeeded run)',
    foreground: (theme) => _bifrost(theme).success,
    background: (theme) => _tokens(theme).inspectorSurface,
    minimum: iconContrast,
  ),
  (
    name: 'warning on inspectorSurface',
    where:
        'the icon of a value in a warning state in the inspector (a '
        'degraded foundation, a pending delivery, a blocked workflow)',
    foreground: (theme) => _bifrost(theme).warning,
    background: (theme) => _tokens(theme).inspectorSurface,
    minimum: iconContrast,
  ),
  (
    name: 'error on inspectorSurface',
    where: 'the icon of a value in an error state in the inspector',
    foreground: (theme) => _bifrost(theme).error,
    background: (theme) => _tokens(theme).inspectorSurface,
    minimum: iconContrast,
  ),
  (
    name: 'error on workspaceSurface',
    where:
        "the icon of a failed check of the health page, of the history's and "
        "the updates' errors, of a run's, of the authentication form's and of "
        "the startup failure's",
    foreground: (theme) => theme.colorScheme.error,
    background: (theme) => _tokens(theme).workspaceSurface,
    minimum: textContrast,
  ),
  (
    name: 'warning on workspaceSurface',
    where:
        "the icon of an unavailable project's message on its page and in the "
        "workflow editor, of a degraded check and of an agent's state",
    foreground: (theme) => _bifrost(theme).warning,
    background: (theme) => _tokens(theme).workspaceSurface,
    minimum: iconContrast,
  ),
  (
    name: 'success on workspaceSurface',
    where:
        'the icon of a check that is ready, of an agent that is, and of the '
        "history's and the updates' good news",
    foreground: (theme) => _bifrost(theme).success,
    background: (theme) => _tokens(theme).workspaceSurface,
    minimum: iconContrast,
  ),
  (
    name: 'text on surface',
    where: "the evidence's data and logs, and the diagnostics, in mono",
    foreground: (theme) => _bifrost(theme).text,
    background: (theme) => _bifrost(theme).surface,
    minimum: textContrast,
  ),
  (
    name: 'warning on navigatorSurface',
    where: "the icon of an unavailable project's row",
    foreground: (theme) => _bifrost(theme).warning,
    background: (theme) => _tokens(theme).navigatorSurface,
    minimum: iconContrast,
  ),
  (
    name: 'warning on the selected row',
    where: "the icon of an unavailable project's row while it is selected",
    foreground: (theme) => _bifrost(theme).warning,
    background: (theme) => theme.listTileTheme.selectedTileColor!,
    minimum: iconContrast,
  ),
  for (final (surface, where, colour)
      in <(String, String, Color Function(ThemeData theme))>[
        (
          'workspaceSurface',
          'on the page',
          (theme) => _tokens(theme).workspaceSurface,
        ),
        (
          'the selected run',
          'while the run is selected',
          (theme) => theme.listTileTheme.selectedTileColor!,
        ),
      ]) ...[
    for (final (tone, statuses) in const <(BifrostTone, String)>[
      (BifrostTone.neutral, 'queued, starting or running'),
      (BifrostTone.warning, 'pausing, paused or delivering'),
      (BifrostTone.success, 'succeeded'),
      (BifrostTone.error, 'failed, interrupted or cancelled'),
    ])
      (
        name: "a run's ${tone.name} icon on $surface",
        where: 'the icon of a run that is $statuses, $where',
        foreground: (theme) => tone.colorIn(_bifrost(theme)),
        background: colour,
        minimum: iconContrast,
      ),
  ],
  (
    name: 'text on the selection',
    where:
        "the current step's name and model, a selected run's name, status, "
        "branch and id, a selected workflow's name and revision",
    foreground: (theme) => _bifrost(theme).text,
    background: (theme) => theme.listTileTheme.selectedTileColor!,
    minimum: textContrast,
  ),
  (
    name: 'info on workspaceSurface',
    where:
        "the icon and the edge of an interrupted run's offer; the icon of an "
        "agent's state in the workflow editor and of a declined update",
    foreground: (theme) => _bifrost(theme).info,
    background: (theme) => _tokens(theme).workspaceSurface,
    minimum: iconContrast,
  ),
  (
    name: 'outline on workspaceSurface',
    where:
        "the edge of the buttons that open a project's menus, of the workflow "
        "editor's Add step, of a run's controls and of an interrupted run's "
        'offer',
    foreground: (theme) => theme.colorScheme.outline,
    background: (theme) => _tokens(theme).workspaceSurface,
    minimum: iconContrast,
  ),
  (
    name: 'onSurface on the focus over workspaceSurface',
    where:
        "the icon and the words of the buttons that open a project's menus, "
        'under the keyboard focus',
    foreground: (theme) => theme.colorScheme.onSurface,
    background: (theme) =>
        Color.alphaBlend(theme.focusColor, _tokens(theme).workspaceSurface),
    minimum: textContrast,
  ),
  (
    name: 'muted on container',
    where:
        "the icon in the disc over an empty state's sentence: the workspace, "
        'the workflows, the health page',
    foreground: (theme) => _bifrost(theme).muted,
    background: (theme) => _bifrost(theme).container,
    minimum: iconContrast,
  ),
  (
    name: 'onSurface on surfaceContainerLow',
    where: "the authentication page's identity panel: the name",
    foreground: (theme) => theme.colorScheme.onSurface,
    background: (theme) => theme.colorScheme.surfaceContainerLow,
    minimum: textContrast,
  ),
  (
    name: 'onSurfaceVariant on surfaceContainerLow',
    where: "the authentication page's identity panel: the line under the name",
    foreground: (theme) => theme.colorScheme.onSurfaceVariant,
    background: (theme) => theme.colorScheme.surfaceContainerLow,
    minimum: textContrast,
  ),
  (
    name: 'primary on surfaceContainerLow',
    where: "the authentication page's identity panel: the icon",
    foreground: (theme) => theme.colorScheme.primary,
    background: (theme) => theme.colorScheme.surfaceContainerLow,
    minimum: iconContrast,
  ),
  (
    name: 'text on the dialog',
    where: 'the recovery codes, in mono',
    foreground: (theme) => _bifrost(theme).text,
    background: (theme) => theme.dialogTheme.backgroundColor!,
    minimum: textContrast,
  ),
  (
    name: 'terminalForeground on terminalSurface',
    where: "the run output's standard text",
    foreground: (theme) => _tokens(theme).terminalForeground,
    background: (theme) => _tokens(theme).terminalSurface,
    minimum: textContrast,
  ),
  (
    name: 'terminalError on terminalSurface',
    where: "the run output's standard error",
    foreground: (theme) => _tokens(theme).terminalError,
    background: (theme) => _tokens(theme).terminalSurface,
    minimum: textContrast,
  ),
  (
    name: 'terminalAccent on terminalSurface',
    where: "the run output's system lines",
    foreground: (theme) => _tokens(theme).terminalAccent,
    background: (theme) => _tokens(theme).terminalSurface,
    minimum: textContrast,
  ),
  (
    name: 'onSurface on the dock',
    where: "the terminal dock's session count, selected tab and messages",
    foreground: (_) => _dock.colorScheme.onSurface,
    background: (theme) => _tokens(theme).terminalSurface,
    minimum: textContrast,
  ),
  (
    name: 'onSurfaceVariant on the dock',
    where: "the terminal dock's unselected tabs and its toolbar's icons",
    foreground: (_) => _dock.colorScheme.onSurfaceVariant,
    background: (theme) => _tokens(theme).terminalSurface,
    minimum: textContrast,
  ),
  (
    name: 'primary on the dock',
    where: "the line under the dock's selected tab, its focus ring",
    foreground: (_) => _dock.colorScheme.primary,
    background: (theme) => _tokens(theme).terminalSurface,
    minimum: iconContrast,
  ),
  (
    name: 'info on the dock',
    where: "the icon of an exited terminal's message",
    foreground: (_) => _bifrost(_dock).info,
    background: (theme) => _tokens(theme).terminalSurface,
    minimum: iconContrast,
  ),
  (
    name: 'error on the dock',
    where: "the icon of a failed terminal's message",
    foreground: (_) => _bifrost(_dock).error,
    background: (theme) => _tokens(theme).terminalSurface,
    minimum: iconContrast,
  ),
  for (final (name, colour) in _terminalColours) ...[
    (
      name: 'terminal $name on its background',
      where: 'what a program prints',
      foreground: (theme) => colour(_terminal(theme)),
      background: (theme) => _terminal(theme).background,
      minimum: textContrast,
    ),
    // xterm paints the selection over the text: both are seen through it.
    (
      name: 'terminal $name selected',
      where: 'what a program prints, under the selection',
      foreground: (theme) => Color.alphaBlend(
        _terminal(theme).selection,
        colour(_terminal(theme)),
      ),
      background: (theme) => Color.alphaBlend(
        _terminal(theme).selection,
        _terminal(theme).background,
      ),
      minimum: textContrast,
    ),
  ],
  // Black is the palette's dark: a fill, or text on a coloured fill.
  for (final (name, colour) in _terminalColours)
    if (name != 'black') ...[
      if (name != 'foreground' && name != 'bright black')
        (
          name: 'terminal black on $name',
          where: 'a coloured bar of a full-screen program',
          foreground: (theme) => _terminal(theme).black,
          background: (theme) => colour(_terminal(theme)),
          minimum: textContrast,
        ),
      (
        name: 'terminal $name on black',
        where: 'what a program prints on a black fill',
        foreground: (theme) => colour(_terminal(theme)),
        background: (theme) => _terminal(theme).black,
        minimum: textContrast,
      ),
    ],
  (
    name: 'terminal foreground on black, selected',
    where: 'what a program prints on a black fill, under the selection',
    foreground: (theme) => Color.alphaBlend(
      _terminal(theme).selection,
      _terminal(theme).foreground,
    ),
    background: (theme) =>
        Color.alphaBlend(_terminal(theme).selection, _terminal(theme).black),
    minimum: iconContrast,
  ),
  // xterm paints the cursor over the text: both are seen through it.
  (
    name: 'terminal foreground under the cursor',
    where: "the character under the terminal's cursor",
    foreground: (theme) =>
        Color.alphaBlend(_terminal(theme).cursor, _terminal(theme).foreground),
    background: (theme) =>
        Color.alphaBlend(_terminal(theme).cursor, _terminal(theme).background),
    minimum: _glyphUnderCursorContrast,
  ),
  (
    name: 'terminal cursor on its background',
    where: "the terminal's cursor",
    foreground: (theme) => _terminal(theme).cursor,
    background: (theme) => _terminal(theme).background,
    minimum: textContrast,
  ),
  (
    name: 'terminal search hit',
    where: 'the words of a search hit in the terminal',
    foreground: (theme) => _terminal(theme).searchHitForeground,
    background: (theme) => _terminal(theme).searchHitBackground,
    minimum: textContrast,
  ),
  (
    name: 'terminal current search hit',
    where: 'the words of the current search hit in the terminal',
    foreground: (theme) => _terminal(theme).searchHitForeground,
    background: (theme) => _terminal(theme).searchHitBackgroundCurrent,
    minimum: textContrast,
  ),
  (
    name: 'onError on destructive',
    where:
        "the label of the permanent-delete confirmation's filled button "
        '(Decision 11), and the close control\'s icon on its hover',
    foreground: (theme) => theme.colorScheme.onError,
    background: (theme) => _tokens(theme).destructive,
    minimum: textContrast,
  ),
  (
    name: 'onSurface on secondaryContainer',
    where:
        "the words of a success message: a project's lifecycle, the "
        "workflow editor's",
    foreground: (theme) => theme.colorScheme.onSurface,
    background: (theme) => theme.colorScheme.secondaryContainer,
    minimum: textContrast,
  ),
  (
    name: 'onSurface on errorContainer',
    where:
        'the words of an error message: authentication, a project, a '
        "project's lifecycle, the workflow editor's",
    foreground: (theme) => theme.colorScheme.onSurface,
    background: (theme) => theme.colorScheme.errorContainer,
    minimum: textContrast,
  ),
  (
    name: 'success on secondaryContainer',
    where:
        "a success message's icon and border: a project's lifecycle's, the "
        "workflow editor's",
    foreground: (theme) => _tokens(theme).success,
    background: (theme) => theme.colorScheme.secondaryContainer,
    minimum: iconContrast,
  ),
  (
    name: 'destructive on errorContainer',
    where:
        "an error message's icon and border: the authentication's, a "
        "project's and its lifecycle's, the workflow editor's",
    foreground: (theme) => _tokens(theme).destructive,
    background: (theme) => theme.colorScheme.errorContainer,
    minimum: iconContrast,
  ),
  (
    name: 'onSurfaceVariant on hoverSurface',
    where: 'the minimise and maximise icons on their hover',
    foreground: (theme) => theme.colorScheme.onSurfaceVariant,
    background: (theme) => _tokens(theme).hoverSurface,
    minimum: iconContrast,
  ),
];

/// The pairs that fall under AA today in at least one theme, each with the
/// task of the plan that repairs it. The last screen is moved, so the list is
/// empty and stays so: a pair under AA is given other colours, or named in
/// [_exempt] with its reason.
const Map<String, ({int task, String why})> _pending = {};

/// The pairs that fall under AA for good, each with its reason. One that
/// reaches AA in both themes fails the test until it is taken off.
const Map<String, String> _exempt = {
  'terminal black on its background':
      "ANSI black is the palette's dark (Decision 6): programs fill with it "
      'or print it on a coloured fill, never on the default background, '
      'where no terminal shows it; the pairs with black as a fill and as '
      'text on each coloured fill are held to AA instead',
  'terminal black selected':
      'the same black on the default background, under the selection; the '
      'default text on a black fill is held to AA under it instead',
};

/// Every colour pair Maestro composes reaches WCAG AA in both themes
/// (Global Constraints of the Bifrost redesign).
void main() {
  final themes = [
    maestroTheme(Brightness.light),
    maestroTheme(Brightness.dark),
  ];

  /// The themes in which [pair] falls under its minimum, with its ratio.
  List<String> failures(_Pair pair) => [
    for (final theme in themes)
      if (contrastRatio(pair.foreground(theme), pair.background(theme))
          case final ratio when ratio < pair.minimum)
        '${theme.brightness.name}: ${pair.name} is '
            '${ratio.toStringAsFixed(2)}:1, under ${pair.minimum}:1 '
            '(${pair.where})',
  ];

  test(
    'GivenEitherTheme_WhenThePairsMaestroComposesAreMeasured_ThenEachReachesAA',
    () {
      final failing = [
        for (final pair in _pairs)
          if (!_pending.containsKey(pair.name) &&
              !_exempt.containsKey(pair.name))
            ...failures(pair),
      ];

      expect(failing, isEmpty, reason: failing.join('\n'));
    },
  );

  test('GivenEveryScreenIsMoved_WhenThePendingListIsRead_ThenItIsEmpty', () {
    expect(_pending, isEmpty, reason: 'the list is final: see its comment');
  });

  test('GivenThePairsStillListed_WhenMeasured_ThenEachStillFallsUnderAA', () {
    final names = {for (final pair in _pairs) pair.name};
    final cleared = [
      for (final MapEntry(key: name, value: (:task, why: _))
          in _pending.entries)
        if (!names.contains(name))
          '$name (Task $task): no such pair, remove me from the list'
        else if (failures(_pairs.singleWhere((pair) => pair.name == name))
            .isEmpty)
          '$name (Task $task): reaches AA in both themes now, remove me '
              'from the list',
    ];

    expect(cleared, isEmpty, reason: cleared.join('\n'));
  });

  test('GivenTheExemptPairs_WhenMeasured_ThenEachStillNeedsItsExemption', () {
    final needless = [
      for (final name in _exempt.keys)
        if (_pairs.where((pair) => pair.name == name).firstOrNull
            case final pair?)
          if (failures(pair).isEmpty)
            '$name: reaches AA in both themes now, take it off'
          else
            ...const <String>[]
        else
          '$name: no such pair, take it off',
    ];

    expect(needless, isEmpty, reason: needless.join('\n'));
  });

  test('GivenATranslucentForeground_WhenMeasured_ThenItCountsAsSeenOnItsBackground', () {
    const white = Color(0xFFFFFFFF);
    const alpha = 0.5;
    // Black at one half over white leaves each channel at one half: the
    // grey the eye sees, whose luminance is worked out by WCAG's formula.
    const channel = 1 - alpha;
    final luminance = math.pow((channel + 0.055) / 1.055, 2.4);
    final expected = (1 + 0.05) / (luminance + 0.05);

    expect(
      contrastRatio(
        const Color.from(alpha: alpha, red: 0, green: 0, blue: 0),
        white,
      ),
      closeTo(expected, 0.001),
    );
    expect(
      contrastRatio(const Color(0xFF000000), white),
      closeTo(21, 0.001),
      reason: 'an opaque colour is measured as it is',
    );
  });

  test('GivenATranslucentBackground_WhenMeasured_ThenItIsRefused', () {
    expect(
      () => contrastRatio(const Color(0xFF000000), const Color(0x80FFFFFF)),
      throwsArgumentError,
    );
  });

  test('GivenThePairs_WhenNamed_ThenEachNameIsOnce', () {
    final names = [for (final pair in _pairs) pair.name];

    expect(names.toSet().length, names.length);
  });
}
