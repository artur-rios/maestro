import 'dart:math' as math;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The size of the tone's icon: the one Bifrost's toast puts before its
/// words.
const double _iconSize = 18;

/// A message with the icon of its [tone] before it: the one way Maestro says
/// how something went (Decision 9 of the Bifrost redesign).
///
/// The icon alone carries the tone, in Bifrost's shape and colour for it, so
/// a state is never told by colour alone; the words keep their own style. It
/// is not read out: [child] says what happened, with its own Key, `Semantics`
/// and live region. It is centred on the first line of the ambient text
/// style, so words in another style are given it by a `DefaultTextStyle`
/// around this.
///
/// Every tone builds the same widgets, so a message whose tone changes keeps
/// its element, and with it its state and its live region.
final class MaestroFeedback extends StatelessWidget {
  const MaestroFeedback({required this.tone, required this.child, super.key});

  final BifrostTone tone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize ?? _iconSize) *
        (style.height ?? 1);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ExcludeSemantics(
          child: SizedBox(
            height: math.max(line, _iconSize),
            child: Icon(
              tone.icon,
              size: _iconSize,
              color: tone.colorIn(BifrostColors.of(context)),
            ),
          ),
        ),
        const SizedBox(width: BifrostSpace.s8),
        Flexible(child: child),
      ],
    );
  }
}

/// A [MaestroFeedback] in a box with an even edge in its [tone], for a message
/// that stands on its own over what it is about. [boxKey] is the box's; [tight]
/// takes some of its padding away, where the room for it is short.
final class MaestroMessageBox extends StatelessWidget {
  const MaestroMessageBox({
    required this.tone,
    required this.child,
    this.boxKey,
    this.tight = false,
    super.key,
  });

  final Key? boxKey;
  final bool tight;
  final BifrostTone tone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      key: boxKey,
      decoration: BoxDecoration(
        color: tone == BifrostTone.error
            ? scheme.errorContainer
            : scheme.secondaryContainer,
        border: Border.all(color: tone.colorIn(BifrostColors.of(context))),
        borderRadius: BorderRadius.circular(BifrostRadius.field),
      ),
      child: Padding(
        padding: EdgeInsets.all(tight ? BifrostSpace.s8 : BifrostSpace.s12),
        child: MaestroFeedback(tone: tone, child: child),
      ),
    );
  }
}
