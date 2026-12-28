import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:material_ui/material_ui.dart';

import '../../test_support/contrast.dart';

/// Bifrost's own theme in Maestro's accent, sized for a pointer: what
/// [maestroTheme] must add its tokens to and leave otherwise untouched.
ThemeData _bifrost(Brightness brightness) => switch (brightness) {
  Brightness.light => BifrostTheme.light(
    accent: BifrostAccents.maestro,
    touchTargets: false,
  ),
  Brightness.dark => BifrostTheme.dark(
    accent: BifrostAccents.maestro,
    touchTargets: false,
  ),
};

void main() {
  test(
    'GivenBothBrightnesses_WhenThemeBuilt_ThenTheFramesMeasuresAreUnchanged',
    () {
      for (final brightness in Brightness.values) {
        final tokens = maestroTheme(brightness).extension<MaestroThemeTokens>();

        expect(tokens, isNotNull, reason: brightness.name);
        expect(tokens!.titleBarHeight, 36);
        expect(tokens.toolbarHeight, 36);
        expect(tokens.statusBarHeight, 24);
        expect(tokens.navigatorWidth, 280);
        expect(tokens.inspectorWidth, 320);
        expect(tokens.controlHeight, 36);
      }
    },
  );

  test('GivenBothBrightnesses_WhenThemeBuilt_ThenItIsBifrostsThemeInMaestrosAccent', () {
    for (final brightness in Brightness.values) {
      final theme = maestroTheme(brightness);
      final bifrost = _bifrost(brightness);
      final colors = theme.extension<BifrostColors>()!;

      expect(theme.brightness, brightness);
      expect(colors.accent, BifrostAccents.maestro.of(brightness));
      expect(theme.colorScheme.primary, colors.accent);
      // The tokens are the one thing added: with Bifrost's extensions put
      // back, the theme is the one Bifrost built, every field of it.
      expect(theme.extensions.keys, {BifrostColors, MaestroThemeTokens});
      expect(
        theme.copyWith(extensions: bifrost.extensions.values),
        bifrost,
        reason: '${brightness.name}: a field Bifrost built was changed',
      );
      expect(colors, bifrost.extension<BifrostColors>());
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenA${brightness.name}ThemeThatIsNotMaestros_WhenItsTokensAreRead_ThenTheyAreMaestrosInThatBrightness',
      (tester) async {
        late MaestroThemeTokens tokens;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Builder(
              builder: (context) {
                tokens = MaestroThemeTokens.of(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        );

        expect(
          tokens,
          same(maestroTheme(brightness).extension<MaestroThemeTokens>()),
        );
      },
    );
  }

  test('GivenBothBrightnesses_WhenThemeBuiltTwice_ThenItIsTheSameInstance', () {
    for (final brightness in Brightness.values) {
      expect(
        identical(maestroTheme(brightness), maestroTheme(brightness)),
        isTrue,
      );
    }
  });

  test('GivenAWidgetTestsDefaultPlatform_WhenThemeBuilt_ThenControlsAreSizedForAPointer', () {
    for (final brightness in Brightness.values) {
      final theme = maestroTheme(brightness);
      final filled = theme.filledButtonTheme.style!.minimumSize!.resolve(
        const <WidgetState>{},
      )!;

      expect(filled.height, 44, reason: brightness.name);
      expect(filled.height, BifrostSizes.control);
      expect(theme.visualDensity, VisualDensity.standard);
    }
  });

  test('GivenBothBrightnesses_WhenTokensRead_ThenTheirColoursAreBifrosts', () {
    for (final brightness in Brightness.values) {
      final theme = maestroTheme(brightness);
      final tokens = theme.extension<MaestroThemeTokens>()!;
      final c = theme.extension<BifrostColors>()!;
      final name = brightness.name;

      expect(tokens.titleBarSurface, c.ground, reason: name);
      expect(tokens.statusBarSurface, c.ground, reason: name);
      expect(tokens.navigatorSurface, c.background, reason: name);
      expect(tokens.workspaceSurface, c.background, reason: name);
      expect(tokens.inspectorSurface, c.background, reason: name);
      expect(tokens.hoverSurface, c.surface, reason: name);
      expect(tokens.subtleBorder, c.border, reason: name);
      expect(tokens.focus, c.accent, reason: name);
      expect(tokens.success, c.success, reason: name);
      expect(tokens.destructive, c.error, reason: name);
      expect(tokens.destructive, theme.colorScheme.error, reason: name);
    }
  });

  test(
    'GivenBothBrightnesses_WhenTerminalTokensRead_ThenTheTerminalIsDarkInBoth',
    () {
      for (final brightness in Brightness.values) {
        final tokens = maestroTheme(brightness)
            .extension<MaestroThemeTokens>()!;

        expect(tokens.terminalSurface, BifrostNeutrals.dark.background);
        expect(tokens.terminalForeground, const Color(0xFFF2F0F7));
        expect(tokens.terminalError, const Color(0xFFFFB4AB));
        expect(tokens.terminalAccent, const Color(0xFFB9C3FF));
      }
    },
  );

  test(
    'GivenGeometryOverride_WhenTokensConstructed_ThenConstructionRejectsIt',
    () {
      // The colours alone are accepted: were one missing or renamed, the
      // refusal below would be for that and say nothing about the geometry.
      const colours = <Symbol, dynamic>{
        #titleBarSurface: Colors.white,
        #navigatorSurface: Colors.white,
        #workspaceSurface: Colors.white,
        #inspectorSurface: Colors.white,
        #terminalSurface: Colors.black,
        #terminalForeground: Colors.white,
        #terminalError: Colors.red,
        #terminalAccent: Colors.blue,
        #statusBarSurface: Colors.white,
        #hoverSurface: Colors.white,
        #subtleBorder: Colors.grey,
        #focus: Colors.blue,
        #success: Colors.green,
        #destructive: Colors.red,
      };
      Object? build(Map<Symbol, dynamic> arguments) =>
          Function.apply(MaestroThemeTokens.new, const <dynamic>[], arguments);

      expect(build(colours), isA<MaestroThemeTokens>());
      expect(
        () => build({...colours, #titleBarHeight: 99.0}),
        throwsNoSuchMethodError,
      );
    },
  );

  test('GivenTokens_WhenCopiedWithAColour_ThenOnlyThatColourChanges', () {
    final tokens = maestroTheme(Brightness.light)
        .extension<MaestroThemeTokens>()!;
    final dark = maestroTheme(Brightness.dark).extension<MaestroThemeTokens>()!;
    final copy = tokens.copyWith(navigatorSurface: dark.navigatorSurface);

    expect(copy.navigatorSurface, dark.navigatorSurface);
    expect(copy.workspaceSurface, tokens.workspaceSurface);
    expect(copy.titleBarSurface, tokens.titleBarSurface);
    expect(copy.destructive, tokens.destructive);
    expect(copy.terminalSurface, tokens.terminalSurface);
  });

  test('GivenLightAndDarkTokens_WhenLerped_ThenTheEndsAreEachTheme', () {
    final light = maestroTheme(Brightness.light)
        .extension<MaestroThemeTokens>()!;
    final dark = maestroTheme(Brightness.dark).extension<MaestroThemeTokens>()!;

    expect(identical(light.lerp(null, 0.5), light), isTrue);
    for (final (t, expected) in [(0.0, light), (1.0, dark)]) {
      final lerped = light.lerp(dark, t);
      expect(lerped.titleBarSurface, expected.titleBarSurface);
      expect(lerped.navigatorSurface, expected.navigatorSurface);
      expect(lerped.workspaceSurface, expected.workspaceSurface);
      expect(lerped.inspectorSurface, expected.inspectorSurface);
      expect(lerped.terminalSurface, expected.terminalSurface);
      expect(lerped.terminalForeground, expected.terminalForeground);
      expect(lerped.terminalError, expected.terminalError);
      expect(lerped.terminalAccent, expected.terminalAccent);
      expect(lerped.statusBarSurface, expected.statusBarSurface);
      expect(lerped.hoverSurface, expected.hoverSurface);
      expect(lerped.subtleBorder, expected.subtleBorder);
      expect(lerped.focus, expected.focus);
      expect(lerped.success, expected.success);
      expect(lerped.destructive, expected.destructive);
    }
  });

  test('GivenBothBrightnesses_WhenFieldsFocused_ThenTheBorderIsTheAccentAtLeastTwoPixelsWide', () {
    for (final brightness in Brightness.values) {
      final theme = maestroTheme(brightness);
      final tokens = theme.extension<MaestroThemeTokens>()!;
      final border = theme.inputDecorationTheme.focusedBorder;

      expect(border, isA<OutlineInputBorder>());
      final side = (border! as OutlineInputBorder).borderSide;
      expect(side.color, theme.colorScheme.primary, reason: brightness.name);
      expect(side.color, tokens.focus, reason: brightness.name);
      expect(side.width, greaterThanOrEqualTo(2), reason: brightness.name);
    }
  });

  test('GivenBothBrightnesses_WhenASnackBarIsShown_ThenItsTextReachesAAOnItsBackground', () {
    // The released theme drew the snack bar's text in onSurface on the
    // terminal's surface: in the light theme, near-black on near-black.
    for (final brightness in Brightness.values) {
      final snackBar = maestroTheme(brightness).snackBarTheme;
      final ratio = contrastRatio(
        snackBar.contentTextStyle!.color!,
        snackBar.backgroundColor!,
      );

      expect(
        ratio,
        greaterThanOrEqualTo(textContrast),
        reason: '${brightness.name}: ${ratio.toStringAsFixed(2)}:1',
      );
    }
  });
}
