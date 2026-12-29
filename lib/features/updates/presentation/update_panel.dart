import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_form_spacing.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/features/updates/presentation/update_controller.dart';
import 'package:material_ui/material_ui.dart';

final class UpdatePanel extends StatefulWidget {
  const UpdatePanel({required this.createController, super.key});
  final UpdateController Function() createController;
  @override
  State<UpdatePanel> createState() => _UpdatePanelState();
}

final class _UpdatePanelState extends State<UpdatePanel> {
  late final controller = widget.createController()..addListener(_changed);
  @override
  void dispose() {
    controller.removeListener(_changed);
    controller.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final candidate = state.candidate;
    return Material(
      key: const Key('updates-section'),
      color: MaestroThemeTokens.of(context).workspaceSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const MaestroSectionBar(title: Text('Application updates')),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(BifrostSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final checkAction = OutlinedButton(
                      onPressed: state.checking ? null : controller.check,
                      child: const Text('Check for updates'),
                    );
                    if (constraints.maxWidth < 520) {
                      return SizedBox(
                        width: double.infinity,
                        child: checkAction,
                      );
                    }
                    return Align(
                      alignment: Alignment.centerLeft,
                      child: checkAction,
                    );
                  },
                ),
                if (state.checking) const LinearProgressIndicator(),
                if (candidate != null) ...[
                  const SizedBox(height: MaestroFormSpacing.controlToAction),
                  Text(
                    'Version ${candidate.verified.manifest.version}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${candidate.artifact.packageType} · ${candidate.artifact.size} bytes',
                  ),
                  Text(
                    'Published ${candidate.verified.manifest.publishedAt.toIso8601String()}',
                  ),
                  const SizedBox(height: BifrostSpace.s12),
                  Wrap(
                    spacing: BifrostSpace.s8,
                    runSpacing: BifrostSpace.s8,
                    children: [
                      TextButton(
                        onPressed: state.installing
                            ? null
                            : () => controller.install(approved: false),
                        child: const Text('Decline update'),
                      ),
                      FilledButton(
                        onPressed: state.installing
                            ? null
                            : () => controller.install(approved: true),
                        child: const Text('Download and install'),
                      ),
                    ],
                  ),
                ],
                if (state.installing) const LinearProgressIndicator(),
                if (state.message case final message?) ...[
                  const SizedBox(height: MaestroFormSpacing.feedback),
                  Semantics(
                    liveRegion: true,
                    child: MaestroFeedback(
                      tone: state.tone,
                      child: Text(message),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
