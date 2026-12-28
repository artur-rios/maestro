import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:material_ui/material_ui.dart';

/// A state that is one sentence: an icon, the sentence as plain text, and
/// what the owner can do about it, if anything.
///
/// It is centred across the width it is given.
///
/// Drawn as Bifrost's empty state, which needs a title: a sentence there is a
/// bold heading, and is announced as one.
final class MaestroEmptyNote extends StatelessWidget {
  const MaestroEmptyNote({
    required this.icon,
    required this.message,
    this.action,
    super.key,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = BifrostColors.of(context);
    return Center(
      heightFactor: 1,
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: BifrostSizes.formMax),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ExcludeSemantics(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.container,
                    shape: BoxShape.circle,
                  ),
                  child: SizedBox.square(
                    dimension: BifrostSizes.control,
                    child: Icon(icon, color: colors.muted),
                  ),
                ),
              ),
              const SizedBox(height: BifrostSpace.s12),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              if (action case final action?) ...<Widget>[
                const SizedBox(height: BifrostSpace.s16),
                action,
              ],
            ],
          ),
        ),
      ),
    );
  }
}
