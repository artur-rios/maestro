import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:material_ui/material_ui.dart';

// The pieces the workbench's frame is built from, and the one place its own
// measures restyle a Material widget (Decision 2 of the Bifrost redesign,
// named in `test/app/theme/one_rule_test.dart`): the strips' 36 px buttons,
// the navigator's compact rows and the dialogs' cap.

/// The size of an icon in a 36 px strip.
const double _stripIconSize = 18;

/// The widest a Maestro dialog is (Decision 8 of the Bifrost redesign).
const double maestroDialogMax = 440;

/// Code and data, in Bifrost's mono and the text colour.
TextStyle maestroMono(BuildContext context) =>
    BifrostTextStyles.mono.copyWith(color: BifrostColors.of(context).text);

/// A pane of the workbench: Bifrost's panel, floating on the ground.
final class MaestroPane extends StatelessWidget {
  const MaestroPane({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => BifrostPanel(child: child);
}

/// Marks the subtree that a part of the frame gives its own button and row
/// sizes, and keeps the context just [outside] it.
///
/// A route captures the themes of the context it is opened from. Opened from
/// [outside], it captures every theme the page has and none of the frame's.
final class _FrameThemesScope extends InheritedWidget {
  const _FrameThemesScope({required this.outside, required super.child});

  final BuildContext outside;

  /// The context just outside every such part [context] is in, or [context].
  static BuildContext outsideOf(BuildContext context) {
    var opener = context;
    while (true) {
      final scope = opener.getInheritedWidgetOfExactType<_FrameThemesScope>();
      if (scope == null) return opener;
      opener = scope.outside;
    }
  }

  @override
  bool updateShouldNotify(_FrameThemesScope oldWidget) =>
      outside != oldWidget.outside;
}

/// The 36 px strip the title bar and the toolbars are.
///
/// Its height is fixed, so its words grow with the text scale only until a
/// line fills it: past that they would be cut across. A button or a menu's
/// button a feature puts in it takes the strip's height and its icons' size
/// too; the menu itself keeps Bifrost's own sizes.
final class MaestroStrip extends StatelessWidget {
  const MaestroStrip({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final height = MaestroThemeTokens.of(context).toolbarHeight;
    final square = _stripStyle(context, minimum: Size.square(height));
    final labelled = _stripStyle(
      context,
      minimum: Size(0, height),
      maximum: Size(double.infinity, height),
      padding: const EdgeInsets.symmetric(horizontal: BifrostSpace.s12),
    );
    // A primary action keeps its own pill and its ring outside it: inside, the
    // ring would be the accent on the accent. The room the theme leaves above
    // and below a label would cut the line across in a strip.
    final filled = FilledButtonTheme.of(context).style?.copyWith(
      minimumSize: WidgetStatePropertyAll<Size>(Size(0, height)),
      maximumSize: WidgetStatePropertyAll<Size>(Size(double.infinity, height)),
      padding: const WidgetStatePropertyAll<EdgeInsets>(
        EdgeInsets.symmetric(horizontal: BifrostSpace.s20),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
    return SizedBox(
      height: height,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: height / BifrostTypeScale.button.height,
        child: IconButtonTheme(
          data: IconButtonThemeData(
            style: square.merge(IconButtonTheme.of(context).style),
          ),
          child: TextButtonTheme(
            data: TextButtonThemeData(
              style: labelled.merge(TextButtonTheme.of(context).style),
            ),
            // A menu's button takes its icon's look from here, not from the
            // icon buttons' theme. An IconTheme would do as well, and would
            // follow the menu into its route, where its items' own icons
            // would take the strip's size.
            child: PopupMenuTheme(
              data: PopupMenuTheme.of(context).copyWith(
                iconSize: _stripIconSize,
                iconColor: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              child: FilledButtonTheme(
                data: FilledButtonThemeData(style: filled),
                child: _FrameThemesScope(outside: context, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A section's toolbar: its [title] and, at the end, its [actions].
final class MaestroSectionBar extends StatelessWidget {
  const MaestroSectionBar({
    required this.title,
    this.actions = const <Widget>[],
    super.key,
  });

  final Widget title;

  /// [MaestroStripButton]s, usually, and a primary action.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => MaestroStrip(
    child: Row(
      children: <Widget>[
        const SizedBox(width: BifrostSpace.s16),
        Expanded(
          child: DefaultTextStyle.merge(
            style: Theme.of(context).textTheme.titleSmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            child: title,
          ),
        ),
        ...actions,
        const SizedBox(width: BifrostSpace.s4),
      ],
    ),
  );
}

/// An icon button of a 36 px strip, exactly as high and as wide as it.
final class MaestroStripButton extends StatelessWidget {
  const MaestroStripButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    icon: Icon(icon),
    style: _stripStyle(
      context,
      minimum: Size.square(MaestroThemeTokens.of(context).controlHeight),
    ),
  );
}

/// The look of one of the window's own controls: square to the window's
/// corner, on the [hover] colour under the pointer, where its icon takes
/// [hoverForeground] when the plain icon colour would not be seen.
ButtonStyle maestroWindowControlStyle(
  BuildContext context, {
  required Color hover,
  Color? hoverForeground,
}) => _stripStyle(
  context,
  minimum: Size.square(MaestroThemeTokens.of(context).controlHeight),
  shape: const RoundedRectangleBorder(),
  hover: hover,
  hoverForeground: hoverForeground,
);

/// The look of a button in a strip: at least [minimum] and at most [maximum],
/// or exactly [minimum] without one.
///
/// The focus ring is drawn inside the button. Bifrost's own is drawn 4 px
/// outside it, where a strip as high as its buttons has no room and the
/// window's or the pane's edge would cut it.
///
/// A colour it is not given is no property at all, rather than one that
/// resolves to null: a theme merged under this style then keeps its own.
ButtonStyle _stripStyle(
  BuildContext context, {
  required Size minimum,
  Size? maximum,
  EdgeInsets padding = EdgeInsets.zero,
  OutlinedBorder shape = const RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(BifrostRadius.field)),
  ),
  Color? hover,
  Color? hoverForeground,
}) {
  final ring = BorderSide(
    color: BifrostColors.of(context).accent,
    width: BifrostSizes.focusRing,
  );
  WidgetStateProperty<T?> when<T>(WidgetState state, T? value) =>
      WidgetStateProperty.resolveWith(
        (states) => states.contains(state) ? value : null,
      );
  return ButtonStyle(
    minimumSize: WidgetStatePropertyAll<Size>(minimum),
    maximumSize: WidgetStatePropertyAll<Size>(maximum ?? minimum),
    padding: WidgetStatePropertyAll<EdgeInsets>(padding),
    iconSize: const WidgetStatePropertyAll<double>(_stripIconSize),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    shape: WidgetStatePropertyAll<OutlinedBorder>(shape),
    side: when(WidgetState.focused, ring),
    overlayColor: hover == null ? null : when(WidgetState.hovered, hover),
    foregroundColor: hoverForeground == null
        ? null
        : when(WidgetState.hovered, hoverForeground),
  );
}

/// The navigator's rows at their one compact height, 36 px, which two lines
/// of text make taller, with their titles in the regular weight: the headings
/// over them are the heavy ones.
final class MaestroCompactRows extends StatelessWidget {
  const MaestroCompactRows({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTileTheme.merge(
      dense: true,
      // The rows' own style in the text's weight: another style's line height
      // would make a row of two lines taller.
      titleTextStyle: theme.listTileTheme.titleTextStyle?.copyWith(
        fontWeight: theme.textTheme.bodyMedium?.fontWeight,
      ),
      minTileHeight: MaestroThemeTokens.of(context).controlHeight,
      minVerticalPadding: BifrostSpace.s4,
      child: _FrameThemesScope(outside: context, child: child),
    );
  }
}

/// Opens a dialog of Maestro's: Bifrost's dialog, centred and no wider than
/// [maestroDialogMax]. [builder] returns a [BifrostDialogLayout], whose Key
/// is then on a box within that cap.
///
/// Maestro's window is never compact, so the dialog is always the centred
/// one, whatever the width it is opened at (a widget test's may be less).
///
/// It answers what its actions pass to `Navigator.pop`, and null when it is
/// left by the barrier or Escape. [dismissible] false takes those two away,
/// and the system's back with them: only the dialog's own buttons close it.
///
/// Opened from a [MaestroStrip] or from [MaestroCompactRows], its buttons and
/// rows still have Bifrost's own sizes.
Future<T?> showMaestroDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool dismissible = true,
}) => showBifrostDialogRoute<T>(
  context: _FrameThemesScope.outsideOf(context),
  barrierDismissible: dismissible,
  builder: (context) => MaestroDialogFrame(
    dismissible: dismissible,
    child: Builder(builder: builder),
  ),
);

/// Where a Maestro dialog's [BifrostDialogLayout] sits: centred, no wider
/// than [maestroDialogMax], and closed by the system's back only when
/// [dismissible].
///
/// [showMaestroDialog] puts it in its route. A dialog a page holds itself,
/// over a barrier of its own that leaves the title bar free, has it around
/// its layout.
final class MaestroDialogFrame extends StatelessWidget {
  const MaestroDialogFrame({
    required this.child,
    this.dismissible = true,
    super.key,
  });

  final bool dismissible;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: dismissible,
    child: BifrostWindowClassScope(
      windowClass: BifrostWindowClass.medium,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maestroDialogMax),
          // The cap is the dialog's own width: without this Material's
          // inset would be taken out of it.
          child: DialogTheme(
            data: DialogTheme.of(context).copyWith(
              insetPadding: const EdgeInsets.symmetric(
                vertical: BifrostSpace.s24,
              ),
            ),
            child: child,
          ),
        ),
      ),
    ),
  );
}
