import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/features/appearance/domain/appearance_mode.dart';
import 'package:material_ui/material_ui.dart';

ThemeMode flutterThemeMode(AppearanceMode mode) => switch (mode) {
  AppearanceMode.system => ThemeMode.system,
  AppearanceMode.light => ThemeMode.light,
  AppearanceMode.dark => ThemeMode.dark,
};

/// Maestro's theme of [brightness]: Bifrost's, in Maestro's accent, with
/// [MaestroThemeTokens] beside Bifrost's own colours.
///
/// Controls are sized for a pointer, never for touch: Maestro ships for Linux
/// and Windows only, and Bifrost would size them for touch under a widget
/// test, whose platform is Android. Every component theme is Bifrost's; the
/// tokens are the one thing added, and they change nothing Bifrost built.
///
/// The same brightness returns the same instance (Bifrost's theme is one
/// instance per argument, and so is what is built on it), so that
/// `MaterialApp` never animates between two equal themes.
ThemeData maestroTheme(Brightness brightness) {
  final bifrost = switch (brightness) {
    Brightness.light => BifrostTheme.light(
      accent: BifrostAccents.maestro,
      touchTargets: false,
    ),
    Brightness.dark => BifrostTheme.dark(
      accent: BifrostAccents.maestro,
      touchTargets: false,
    ),
  };
  return _themes.putIfAbsent(
    bifrost,
    () => bifrost.copyWith(
      extensions: [
        ...bifrost.extensions.values,
        _tokens(bifrost.extension<BifrostColors>()!),
      ],
    ),
  );
}

/// The barrier under a dialog a page holds itself: the theme's scrim, as
/// strong as the one Material lays under a dialog's route.
Color maestroBarrierColor(BuildContext context) =>
    Theme.of(context).colorScheme.scrim.withValues(alpha: _barrierOpacity);

/// The opacity of Material's own barrier under a dialog's route.
const double _barrierOpacity = 0.54;

/// Each of Bifrost's themes with Maestro's tokens added, by the theme they
/// were added to.
final Map<ThemeData, ThemeData> _themes = Map<ThemeData, ThemeData>.identity();

/// The tokens filled from Bifrost's colours [c] of the same brightness: the
/// title bar and the status strip on the ground, the three panes in the
/// panel's colour. The hover of the title bar's controls is `surface`, which
/// shows on the ground in both: Bifrost's own `hover` is a step off a panel,
/// and hardly shows on the light ground.
///
/// The terminal and the run output are dark in both brightnesses (Decision 6
/// of the Bifrost redesign): Bifrost's dark background, and the run output's
/// three colours, which are Maestro's own and the same in both.
MaestroThemeTokens _tokens(BifrostColors c) => MaestroThemeTokens(
  titleBarSurface: c.ground,
  navigatorSurface: c.background,
  workspaceSurface: c.background,
  inspectorSurface: c.background,
  terminalSurface: BifrostNeutrals.dark.background,
  terminalForeground: _terminalForeground,
  terminalError: _terminalError,
  terminalAccent: _terminalAccent,
  statusBarSurface: c.ground,
  hoverSurface: c.surface,
  subtleBorder: c.border,
  focus: c.accent,
  success: c.success,
  destructive: c.error,
);

/// The run output's standard text.
const Color _terminalForeground = Color(0xFFF2F0F7);

/// The run output's standard error.
const Color _terminalError = Color(0xFFFFB4AB);

/// The run output's system lines.
const Color _terminalAccent = Color(0xFFB9C3FF);
