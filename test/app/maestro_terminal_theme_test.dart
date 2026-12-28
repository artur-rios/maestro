import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_terminal_theme.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import '../../test_support/contrast.dart';

/// That each colour but black reaches AA on the terminal's background is the
/// contrast guard's to prove (`theme/contrast_test.dart`).
void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenThe${brightness.name}Theme_WhenTheTerminalIsThemed_ThenItIsBifrostsDarkTextOnTheTerminalsSurface',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(theme: maestroTheme(brightness), home: const SizedBox()),
        );
        final context = tester.element(find.byType(SizedBox));
        final theme = maestroTerminalTheme(context);

        expect(theme.background, BifrostNeutrals.dark.background);
        expect(
          theme.background,
          MaestroThemeTokens.of(context).terminalSurface,
        );
        expect(theme.foreground, BifrostNeutrals.dark.text);
        // xterm lays every line out again when it is given another instance.
        expect(maestroTerminalTheme(context), same(theme));
      },
    );
  }

  test('GivenTheCursorAndTheSelection_WhenDrawnOverText_ThenTheTextShows', () {
    final theme = _theme();

    // xterm paints both over the characters: an opaque one would hide them.
    for (final (over, minimum) in <(Color, double)>[
      (theme.cursor, 2),
      (theme.selection, textContrast),
    ]) {
      expect(
        contrastRatio(
          Color.alphaBlend(over, theme.foreground),
          Color.alphaBlend(over, theme.background),
        ),
        greaterThanOrEqualTo(minimum),
      );
    }
  });

  test('GivenAColouredFill_WhenBlackIsPrintedOnIt_ThenItReachesAA', () {
    final theme = _theme();
    final fills = {..._ansi(theme)}
      ..remove('black')
      ..remove('brightBlack');

    expect(fills, hasLength(14));
    expect({
      for (final MapEntry(key: name, value: fill) in fills.entries)
        if (contrastRatio(theme.black, fill) case final ratio
            when ratio < textContrast)
          name: ratio.toStringAsFixed(2),
    }, isEmpty);
  });

  test('GivenABlackFill_WhenAnythingIsPrintedOnIt_ThenItReachesAA', () {
    final theme = _theme();
    final colours = {..._ansi(theme), 'foreground': theme.foreground}
      ..remove('black');

    expect(colours, hasLength(16));
    expect({
      for (final MapEntry(key: name, value: colour) in colours.entries)
        if (contrastRatio(colour, theme.black) case final ratio
            when ratio < textContrast)
          name: ratio.toStringAsFixed(2),
    }, isEmpty);
  });

  test('GivenTheSixteenColours_WhenCompared_ThenNoTwoAreTheSame', () {
    expect(_ansi(_theme()).values.toSet(), hasLength(16));
  });
}

Map<String, Color> _ansi(TerminalTheme theme) => {
  'black': theme.black,
  'red': theme.red,
  'green': theme.green,
  'yellow': theme.yellow,
  'blue': theme.blue,
  'magenta': theme.magenta,
  'cyan': theme.cyan,
  'white': theme.white,
  'brightBlack': theme.brightBlack,
  'brightRed': theme.brightRed,
  'brightGreen': theme.brightGreen,
  'brightYellow': theme.brightYellow,
  'brightBlue': theme.brightBlue,
  'brightMagenta': theme.brightMagenta,
  'brightCyan': theme.brightCyan,
  'brightWhite': theme.brightWhite,
};

TerminalTheme _theme() => maestroTerminalThemeOf(
  maestroTheme(Brightness.dark).extension<MaestroThemeTokens>()!,
);
