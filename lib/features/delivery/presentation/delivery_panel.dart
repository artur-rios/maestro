import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/features/delivery/domain/delivery_record.dart';
import 'package:maestro/features/delivery/presentation/delivery_controller.dart';
import 'package:material_ui/material_ui.dart';

final class DeliveryPanel extends StatefulWidget {
  const DeliveryPanel({
    required this.runId,
    required this.createController,
    super.key,
  });
  final String runId;
  final DeliveryController Function() createController;
  @override
  State<DeliveryPanel> createState() => _DeliveryPanelState();
}

final class _DeliveryPanelState extends State<DeliveryPanel> {
  late final DeliveryController _controller;
  @override
  void initState() {
    super.initState();
    _controller = widget.createController()..addListener(_changed);
    _controller.load(widget.runId);
  }

  @override
  void didUpdateWidget(DeliveryPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.runId != widget.runId) {
      unawaited(_controller.load(widget.runId));
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _controller.state;
    final record = state.record;
    return Material(
      key: const Key('delivery-section'),
      color: MaestroThemeTokens.of(context).workspaceSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const MaestroSectionBar(title: Text('Delivery')),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: BifrostSpace.s16,
              vertical: BifrostSpace.s8,
            ),
            child: MaestroFeedback(
              tone: _tone(record, state.failure),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      key: const Key('delivery-status'),
                      state.loading
                          ? 'Loading delivery evidence'
                          : _status(record),
                    ),
                  ),
                  if (record?.pullRequestUrl case final url?)
                    SelectableText(url, key: const Key('delivery-pr-url')),
                  if (record?.reviewOutcome case final review?)
                    Text(
                      key: const Key('delivery-review'),
                      'Review: ${record?.reviewerIdentity ?? 'Unavailable'} · ${review.name}',
                    ),
                  if (record?.mergeCommit case final commit?)
                    Text.rich(
                      key: const Key('delivery-merge-commit'),
                      TextSpan(
                        text: 'Merge commit: ',
                        children: <InlineSpan>[
                          TextSpan(text: commit, style: maestroMono(context)),
                        ],
                      ),
                    ),
                  if (_guidance(record, state.failure) case final guidance?)
                    Text(key: const Key('delivery-guidance'), guidance),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String _status(DeliveryRecord? record) {
  if (record == null) {
    return 'No autonomous delivery evidence yet.';
  }
  if (record.completedAt != null) {
    return 'Autonomous delivery completed.';
  }
  if (record.reviewOutcome == DeliveryReviewOutcome.requestedChanges) {
    return 'Review requested changes; returned to execution.';
  }
  return 'Autonomous delivery needs attention.';
}

/// The tone of what [_status] says, or of the evidence that did not load.
BifrostTone _tone(DeliveryRecord? record, DeliveryFailure? failure) {
  if (failure != null) return BifrostTone.error;
  if (record == null) return BifrostTone.neutral;
  return record.completedAt != null ? BifrostTone.success : BifrostTone.warning;
}

String? _guidance(DeliveryRecord? record, DeliveryFailure? failure) =>
    failure?.remediation ??
    record?.remediation ??
    (record != null && record.findings.isNotEmpty
        ? record.findings.join('\n')
        : null);
