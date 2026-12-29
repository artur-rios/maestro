import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/features/runs/domain/run_models.dart';
import 'package:material_ui/material_ui.dart';

/// The icon of a run's [status], before the words that name it.
///
/// Each status has an icon of its own, in its [runStatusTone], so that two
/// runs are told apart without their colours. It is not read out: the status
/// is always written beside it.
final class RunStatusIcon extends StatelessWidget {
  const RunStatusIcon(this.status, {super.key});

  final RunStatus status;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Icon(switch (status) {
      RunStatus.queued => Icons.schedule,
      RunStatus.starting => Icons.hourglass_top,
      RunStatus.running => Icons.play_circle_outline,
      RunStatus.pauseRequested => Icons.pending_outlined,
      RunStatus.paused => Icons.pause_circle_outline,
      RunStatus.deliveryPending => Icons.local_shipping_outlined,
      RunStatus.succeeded => Icons.check_circle_outline,
      RunStatus.failed => Icons.error_outline,
      RunStatus.interrupted => Icons.power_off_outlined,
      RunStatus.canceled => Icons.block,
    }, color: runStatusTone(status).colorIn(BifrostColors.of(context))),
  );
}

/// The tone of a run's [status], in the list and in the inspector.
BifrostTone runStatusTone(RunStatus status) => switch (status) {
  RunStatus.queued ||
  RunStatus.starting ||
  RunStatus.running => BifrostTone.neutral,
  RunStatus.pauseRequested ||
  RunStatus.paused ||
  RunStatus.deliveryPending => BifrostTone.warning,
  RunStatus.succeeded => BifrostTone.success,
  RunStatus.failed ||
  RunStatus.interrupted ||
  RunStatus.canceled => BifrostTone.error,
};
