import 'package:maestro/app/maestro_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Maestro's own measures and its frame's colours, beside Bifrost's.
///
/// The measures are the frame's artwork (Decision 2 of the Bifrost redesign)
/// and cannot be overridden: the title bar, the toolbars and the strips'
/// icon buttons are 36 high, the status strip 24, the navigator 280 wide and
/// the inspector 320. The colours are filled from Bifrost's by the theme
/// (`maestroTheme`): the frame's surfaces from its ground and its panel
/// colour, the borders, hover, focus and tones from its tokens, and the
/// terminal's four, dark in both brightnesses.
@immutable
final class MaestroThemeTokens extends ThemeExtension<MaestroThemeTokens> {
  const MaestroThemeTokens({
    required this.titleBarSurface,
    required this.navigatorSurface,
    required this.workspaceSurface,
    required this.inspectorSurface,
    required this.terminalSurface,
    required this.terminalForeground,
    required this.terminalError,
    required this.terminalAccent,
    required this.statusBarSurface,
    required this.hoverSurface,
    required this.subtleBorder,
    required this.focus,
    required this.success,
    required this.destructive,
  });

  static const double _titleBarHeight = 36;
  static const double _toolbarHeight = 36;
  static const double _statusBarHeight = 24;
  static const double _navigatorWidth = 280;
  static const double _inspectorWidth = 320;
  static const double _controlHeight = 36;
  static const double _smallRadius = 4;

  double get titleBarHeight => _titleBarHeight;
  double get toolbarHeight => _toolbarHeight;
  double get statusBarHeight => _statusBarHeight;
  double get navigatorWidth => _navigatorWidth;
  double get inspectorWidth => _inspectorWidth;
  double get controlHeight => _controlHeight;

  /// The corner of the message boxes the later tasks of the redesign
  /// replace with `MaestroFeedback`; it goes with the last of them.
  double get smallRadius => _smallRadius;

  final Color titleBarSurface;
  final Color navigatorSurface;
  final Color workspaceSurface;
  final Color inspectorSurface;
  final Color terminalSurface;
  final Color terminalForeground;
  final Color terminalError;
  final Color terminalAccent;
  final Color statusBarSurface;
  final Color hoverSurface;
  final Color subtleBorder;
  final Color focus;
  final Color success;
  final Color destructive;

  /// The tokens of the [maestroTheme] above [context].
  ///
  /// Under another theme (a widget test that pumps one panel in a bare
  /// `MaterialApp`) they are Maestro's of the ambient brightness, as
  /// `BifrostColors.of` gives Bifrost's colours there.
  static MaestroThemeTokens of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<MaestroThemeTokens>() ??
        maestroTheme(theme.brightness).extension<MaestroThemeTokens>()!;
  }

  @override
  MaestroThemeTokens copyWith({
    Color? titleBarSurface,
    Color? navigatorSurface,
    Color? workspaceSurface,
    Color? inspectorSurface,
    Color? terminalSurface,
    Color? terminalForeground,
    Color? terminalError,
    Color? terminalAccent,
    Color? statusBarSurface,
    Color? hoverSurface,
    Color? subtleBorder,
    Color? focus,
    Color? success,
    Color? destructive,
  }) => MaestroThemeTokens(
    titleBarSurface: titleBarSurface ?? this.titleBarSurface,
    navigatorSurface: navigatorSurface ?? this.navigatorSurface,
    workspaceSurface: workspaceSurface ?? this.workspaceSurface,
    inspectorSurface: inspectorSurface ?? this.inspectorSurface,
    terminalSurface: terminalSurface ?? this.terminalSurface,
    terminalForeground: terminalForeground ?? this.terminalForeground,
    terminalError: terminalError ?? this.terminalError,
    terminalAccent: terminalAccent ?? this.terminalAccent,
    statusBarSurface: statusBarSurface ?? this.statusBarSurface,
    hoverSurface: hoverSurface ?? this.hoverSurface,
    subtleBorder: subtleBorder ?? this.subtleBorder,
    focus: focus ?? this.focus,
    success: success ?? this.success,
    destructive: destructive ?? this.destructive,
  );

  @override
  MaestroThemeTokens lerp(covariant MaestroThemeTokens? other, double t) {
    if (other == null) return this;
    return MaestroThemeTokens(
      titleBarSurface: Color.lerp(titleBarSurface, other.titleBarSurface, t)!,
      navigatorSurface: Color.lerp(
        navigatorSurface,
        other.navigatorSurface,
        t,
      )!,
      workspaceSurface: Color.lerp(
        workspaceSurface,
        other.workspaceSurface,
        t,
      )!,
      inspectorSurface: Color.lerp(
        inspectorSurface,
        other.inspectorSurface,
        t,
      )!,
      terminalSurface: Color.lerp(terminalSurface, other.terminalSurface, t)!,
      terminalForeground: Color.lerp(
        terminalForeground,
        other.terminalForeground,
        t,
      )!,
      terminalError: Color.lerp(terminalError, other.terminalError, t)!,
      terminalAccent: Color.lerp(terminalAccent, other.terminalAccent, t)!,
      statusBarSurface: Color.lerp(
        statusBarSurface,
        other.statusBarSurface,
        t,
      )!,
      hoverSurface: Color.lerp(hoverSurface, other.hoverSurface, t)!,
      subtleBorder: Color.lerp(subtleBorder, other.subtleBorder, t)!,
      focus: Color.lerp(focus, other.focus, t)!,
      success: Color.lerp(success, other.success, t)!,
      destructive: Color.lerp(destructive, other.destructive, t)!,
    );
  }
}
