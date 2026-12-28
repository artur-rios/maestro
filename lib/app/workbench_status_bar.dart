import 'dart:math' as math;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// Compact workbench context that remains visible across destinations: a flat
/// strip on the ground, in muted text (Decision 5 of the Bifrost redesign).
final class WorkbenchStatusBar extends StatelessWidget {
  const WorkbenchStatusBar({
    required this.projectName,
    required this.projectStatus,
    required this.terminalShortcut,
    required this.trailing,
    super.key,
  });

  final String? projectName;
  final String? projectStatus;
  final String terminalShortcut;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final tokens = MaestroThemeTokens.of(context);
    final colors = BifrostColors.of(context);
    final selectedProjectName = projectName;
    final selectedProjectStatus = projectStatus;
    final contextLabel = selectedProjectName == null
        ? 'No project selected'
        : '$selectedProjectName, ${selectedProjectStatus ?? 'Status unknown'}';

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Workbench status. $contextLabel. $terminalShortcut.',
      child: SizedBox(
        height: tokens.statusBarHeight,
        width: double.infinity,
        child: ColoredBox(
          color: tokens.statusBarSurface,
          // The strip's height is fixed: its words grow with the text scale
          // until a line, set as high as its letters, fills it.
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor:
                tokens.statusBarHeight / BifrostTypeScale.small.size,
            child: DefaultTextStyle.merge(
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.muted, height: 1),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: BifrostSpace.s16,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, room) => Row(
                          children: <Widget>[
                            Expanded(
                              child: ExcludeSemantics(
                                child: Text(
                                  selectedProjectName ?? 'No project selected',
                                ),
                              ),
                            ),
                            if (selectedProjectStatus != null) ...<Widget>[
                              const SizedBox(width: BifrostSpace.s8),
                              // The state takes the width of its words, half
                              // the room at most; the name takes the rest.
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: math.max(
                                    0,
                                    (room.maxWidth - BifrostSpace.s8) / 2,
                                  ),
                                ),
                                child: ExcludeSemantics(
                                  child: Text(selectedProjectStatus),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: BifrostSpace.s12),
                    ExcludeSemantics(child: Text(terminalShortcut)),
                    const SizedBox(width: BifrostSpace.s8),
                    trailing,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
