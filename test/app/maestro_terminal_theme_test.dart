import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_terminal_theme.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import '../../test_support/contrast.dart';

/// That each colour reaches AA is the contrast guard's to prove
/// (`theme/contrast_test.dart`).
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

  test('GivenTheSixteenColours_WhenCompared_ThenNoTwoAreTheSame', () {
    final theme = _theme();

    expect(<Color>{
      theme.black,
      theme.red,
      theme.green,
      theme.yellow,
      theme.blue,
      theme.magenta,
      theme.cyan,
      theme.white,
      theme.brightBlack,
      theme.brightRed,
      theme.brightGreen,
      theme.brightYellow,
      theme.brightBlue,
      theme.brightMagenta,
      theme.brightCyan,
      theme.brightWhite,
    }, hasLength(16));
  });
}

TerminalTheme _theme() => maestroTerminalThemeOf(
  maestroTheme(Brightness.dark).extension<MaestroThemeTokens>()!,
);
