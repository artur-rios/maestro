import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The face of a button that opens a menu: the theme's outlined button,
/// enabled or not, which the menu's own ink and focus are drawn under.
///
/// Not a chip: its edge is Bifrost's hairline, which hardly shows on the
/// pane, and this is a control. It has no fill, so the ink under it shows.
final class MaestroMenuButtonFace extends StatelessWidget {
  const MaestroMenuButtonFace({
    required this.icon,
    required this.label,
    required this.enabled,
    this.fullWidth = false,
    super.key,
  });

  /// The corners of the ink, for the menu's button around it.
  static final BorderRadius corners = BorderRadius.circular(BifrostRadius.pill);

  /// The size Material gives the icon of a labelled button.
  static const double _iconSize = 18;

  final IconData icon;
  final String label;
  final bool enabled;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButtonTheme.of(context).style;
    final states = <WidgetState>{if (!enabled) WidgetState.disabled};
    final foreground = style?.foregroundColor?.resolve(states);
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: StadiumBorder(
          side: style?.side?.resolve(states) ?? BorderSide.none,
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: BifrostSizes.control,
          minWidth: fullWidth ? double.infinity : 0,
        ),
        child: Padding(
          padding: style?.padding?.resolve(states) ?? EdgeInsets.zero,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: _iconSize, color: foreground),
              const SizedBox(width: BifrostSpace.s8),
              Flexible(
                child: Text(
                  label,
                  style: style?.textStyle
                      ?.resolve(states)
                      ?.copyWith(color: foreground),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
