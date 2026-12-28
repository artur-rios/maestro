import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:material_ui/material_ui.dart';

/// Non-dismissible, one-time presentation of newly created recovery codes.
///
/// The page that shows it holds it itself, over a barrier of its own and not
/// in a dialog's route: a route's barrier would cover the title bar, and the
/// window could not be moved, minimised or closed while the codes are read.
final class RecoveryCodeDialog extends StatefulWidget {
  const RecoveryCodeDialog({
    required this.recoveryCodes,
    required this.onAcknowledge,
    super.key,
  });

  final List<String> recoveryCodes;
  final VoidCallback onAcknowledge;

  @override
  State<RecoveryCodeDialog> createState() => _RecoveryCodeDialogState();
}

final class _RecoveryCodeDialogState extends State<RecoveryCodeDialog> {
  late final List<String> _plaintext = List<String>.of(widget.recoveryCodes);
  final FocusScopeNode _modalFocusScope = FocusScopeNode(
    debugLabel: 'Recovery code acknowledgement',
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
    directionalTraversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );
  final FocusNode _acknowledgementFocus = FocusNode(
    debugLabel: 'Acknowledge recovery codes',
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _acknowledgementFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _plaintext.clear();
    widget.recoveryCodes.clear();
    _acknowledgementFocus.dispose();
    _modalFocusScope.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      child: FocusScope.withExternalFocusNode(
        focusScopeNode: _modalFocusScope,
        autofocus: false,
        child: Semantics(
          container: true,
          label: 'Recovery codes',
          child: MaestroDialogFrame(
            dismissible: false,
            child: BifrostDialogLayout(
              title: 'Record your recovery codes',
              canClose: false,
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'These one-use codes are the only way to recover this '
                    'local account. Store every code somewhere safe before '
                    'continuing.',
                  ),
                  const SizedBox(height: BifrostSpace.s16),
                  for (final code in _plaintext)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: BifrostSpace.s4,
                      ),
                      child: SelectableText(code, style: maestroMono(context)),
                    ),
                ],
              ),
              actions: <Widget>[
                FilledButton(
                  focusNode: _acknowledgementFocus,
                  onPressed: widget.onAcknowledge,
                  child: const Text('Acknowledge recovery codes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
