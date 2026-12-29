import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:material_ui/material_ui.dart';

/// What the window shows under its title bar when Maestro could not start:
/// [message] in a pane of its own, on the ground.
///
/// It needs nothing but the theme: the application's services do not exist
/// when it is shown.
final class MaestroStartupFailure extends StatelessWidget {
  const MaestroStartupFailure({required this.message, super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BifrostColors.of(context).ground,
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(BifrostSpace.s24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: BifrostSizes.formMax),
          child: MaestroPane(
            child: Padding(
              padding: const EdgeInsets.all(BifrostSpace.s24),
              child: MaestroFeedback(
                tone: BifrostTone.error,
                child: Text(message),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
