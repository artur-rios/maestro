import 'dart:async';
import 'dart:convert';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_form_spacing.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/features/history/data/retention_service.dart';
import 'package:maestro/features/history/domain/history_models.dart';
import 'package:maestro/features/history/presentation/history_controller.dart';
import 'package:maestro/features/history/presentation/storage_limit_mb.dart';
import 'package:maestro/features/runs/presentation/run_status_icon.dart';
import 'package:material_ui/material_ui.dart';

final class HistoryPanel extends StatefulWidget {
  const HistoryPanel({
    required this.createController,
    this.retentionService,
    this.actorId,
    super.key,
  });
  final HistoryController Function() createController;
  final RetentionService? retentionService;
  final String? actorId;
  @override
  State<HistoryPanel> createState() => _HistoryPanelState();
}

final class _HistoryPanelState extends State<HistoryPanel> {
  late final HistoryController controller = widget.createController()
    ..addListener(_changed);
  final _retentionDays = TextEditingController(
    text: '${RetentionPolicy.defaults.retentionDays}',
  );
  final _storageLimit = TextEditingController(
    text: StorageLimitMb.formatBytes(
      RetentionPolicy.defaults.storageLimitBytes,
    ),
  );
  ({BifrostTone tone, String text})? _retentionFeedback;
  bool _applyingRetention = false;

  @override
  void initState() {
    super.initState();
    controller.load();
    unawaited(_hydrateRetentionPolicy());
  }

  /// Shows the policy actually in force, and applies it once per panel.
  ///
  /// Seeding the fields with constants would hide a saved policy and let a
  /// careless re-save revert it, and a policy nothing ever applies is a stored
  /// preference rather than a retention control (UC-13).
  Future<void> _hydrateRetentionPolicy() async {
    final service = widget.retentionService;
    final actorId = widget.actorId;
    if (service == null || actorId == null) return;
    final RetentionPolicy policy;
    try {
      policy = await service.loadPolicy();
    } on Object {
      return;
    }
    if (!mounted) return;
    setState(() {
      _retentionDays.text = '${policy.retentionDays}';
      _storageLimit.text = StorageLimitMb.formatBytes(policy.storageLimitBytes);
    });
    await _applyRetentionPolicy(service, actorId, policy, announce: false);
  }

  /// Applies the policy, reporting only what the user needs to read.
  ///
  /// The pass that runs when the panel opens stays silent unless it actually
  /// removed something: announcing "already within settings" on every open
  /// would be noise the user has to read past to reach the history itself.
  Future<void> _applyRetentionPolicy(
    RetentionService service,
    String actorId,
    RetentionPolicy policy, {
    required bool announce,
  }) async {
    if (_applyingRetention) return;
    _applyingRetention = true;
    try {
      final result = await service.applyPolicy(
        actorId: actorId,
        policy: policy,
      );
      if (!mounted) return;
      final removedSomething =
          result.compaction.compactedSegmentIds.isNotEmpty ||
          result.prune.prunedRunIds.isNotEmpty;
      if (!announce && !removedSomething) return;
      setState(
        () => _retentionFeedback = (
          tone: BifrostTone.success,
          text: result.summary,
        ),
      );
    } on Object {
      if (!mounted) return;
      setState(
        () => _retentionFeedback = (
          tone: BifrostTone.error,
          text:
              'Retention settings are saved, but applying them did not finish. '
              'Try again.',
        ),
      );
    } finally {
      _applyingRetention = false;
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    controller.removeListener(_changed);
    controller.dispose();
    _retentionDays.dispose();
    _storageLimit.dispose();
    super.dispose();
  }

  Future<void> _saveRetentionPolicy() async {
    final service = widget.retentionService;
    final actorId = widget.actorId;
    if (service == null || actorId == null) return;
    final storageLimit = StorageLimitMb.parse(_storageLimit.text);
    if (storageLimit case StorageLimitMbInvalid(:final error)) {
      setState(
        () => _retentionFeedback = (tone: BifrostTone.error, text: error),
      );
      return;
    }
    final policy = RetentionPolicy(
      retentionDays: int.tryParse(_retentionDays.text) ?? 0,
      storageLimitBytes: storageLimit.bytes!,
    );
    final result = await service.savePolicy(actorId: actorId, policy: policy);
    if (!mounted) return;
    setState(() {
      _retentionFeedback = switch (result) {
        RetentionSucceeded() => (
          tone: BifrostTone.success,
          text: 'Retention settings saved.',
        ),
        RetentionRejected(:final message) => (
          tone: BifrostTone.error,
          text: message,
        ),
      };
    });
    // Saving a policy that nothing enforces would leave the user believing
    // history is bounded when it is not, so the new policy is applied now.
    if (result is RetentionSucceeded) {
      await _applyRetentionPolicy(service, actorId, policy, announce: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = controller.state;
    final theme = Theme.of(context);
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Material(
          key: const Key('history-section'),
          color: MaestroThemeTokens.of(context).workspaceSurface,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const MaestroSectionBar(title: Text('History and audit')),
              const Divider(height: 1),
              SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(BifrostSpace.s16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.retentionService != null &&
                          widget.actorId != null) ...[
                        Text(
                          'Retention settings',
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(
                          height: MaestroFormSpacing.sectionToControl,
                        ),
                        TextField(
                          key: const Key('retention-days'),
                          controller: _retentionDays,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Retention age (days)',
                          ),
                        ),
                        const SizedBox(height: MaestroFormSpacing.fieldToField),
                        TextField(
                          key: const Key('retention-storage-limit'),
                          controller: _storageLimit,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Storage limit (MB)',
                          ),
                        ),
                        const SizedBox(
                          height: MaestroFormSpacing.controlToAction,
                        ),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton(
                            onPressed: _saveRetentionPolicy,
                            child: const Text('Save and apply retention'),
                          ),
                        ),
                        if (_retentionFeedback case final feedback?)
                          Padding(
                            padding: const EdgeInsets.only(
                              top: MaestroFormSpacing.feedback,
                            ),
                            child: MaestroFeedback(
                              tone: feedback.tone,
                              child: Text(feedback.text),
                            ),
                          ),
                        const SizedBox(
                          height: MaestroFormSpacing.sectionToControl,
                        ),
                      ],
                      TextField(
                        onChanged: controller.search,
                        decoration: const InputDecoration(
                          labelText: 'Search history',
                        ),
                      ),
                      if (state.loading) const LinearProgressIndicator(),
                      if (state.failure case final failure?) ...<Widget>[
                        const SizedBox(height: MaestroFormSpacing.feedback),
                        MaestroFeedback(
                          tone: BifrostTone.error,
                          child: Text(failure),
                        ),
                      ],
                      if (!state.loading && state.visible.isEmpty)
                        // A line, as the list of runs has: an icon over it
                        // would push it out of the smallest window.
                        const Padding(
                          padding: EdgeInsets.only(top: BifrostSpace.s12),
                          child: Text('No history matches your filters.'),
                        ),
                      if (state.diagnostics.isNotEmpty) ...<Widget>[
                        const SizedBox(
                          height: MaestroFormSpacing.sectionToControl,
                        ),
                        Text(
                          'Diagnostics',
                          key: const Key('diagnostics-section'),
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: BifrostSpace.s8),
                        _CodePane(
                          lines: <String>[
                            for (final entry in state.diagnostics.take(50))
                              '${entry.recordedAt.toIso8601String()}  '
                                  '${entry.text}',
                          ],
                        ),
                      ],
                      if (state.visible.isNotEmpty)
                        const SizedBox(height: BifrostSpace.s8),
                      for (final entry in state.visible) ...<Widget>[
                        _HistoryRow(
                          entry: entry,
                          selected: entry.runId == state.selected,
                          onSelected: () => controller.select(entry.runId),
                        ),
                        const Divider(height: 1),
                      ],
                      if (state.loadingDetail) const LinearProgressIndicator(),
                      if (state.detail case final detail?) ...<Widget>[
                        const SizedBox(
                          height: MaestroFormSpacing.sectionToControl,
                        ),
                        _Evidence(detail: detail),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A past run: its status's icon, its name, its status and its id.
///
/// The id has a line of its own: an identifier of 36 characters at the end of
/// the row leaves the name no room in a small window or at a large text size.
final class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.entry,
    required this.selected,
    required this.onSelected,
  });

  final HistorySummary entry;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    minVerticalPadding: BifrostSpace.s8,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(BifrostRadius.field),
    ),
    leading: RunStatusIcon(entry.status),
    title: Text(entry.label),
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(entry.status.name),
        Text(entry.runId, style: maestroMono(context)),
      ],
    ),
    selected: selected,
    onTap: onSelected,
  );
}

/// What was kept of a run: its snapshot, its attempts, its audit trail and
/// its output.
final class _Evidence extends StatelessWidget {
  const _Evidence({required this.detail});

  final HistoryDetail detail;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final mono = maestroMono(context);
    const gap = SizedBox(height: BifrostSpace.s12);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text('Immutable run evidence', style: text.titleMedium),
        const SizedBox(height: BifrostSpace.s8),
        _CodePane(lines: <String>[detail.snapshotJson]),
        gap,
        Text('Attempts: ${detail.attempts.length}', style: text.titleSmall),
        for (final attempt in detail.attempts)
          Text.rich(
            TextSpan(
              text: '${attempt.status} · ',
              children: <InlineSpan>[TextSpan(text: attempt.id, style: mono)],
            ),
          ),
        gap,
        Text(
          'Audit events: ${detail.auditEvents.length}',
          style: text.titleSmall,
        ),
        for (final audit in detail.auditEvents)
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(text: audit.action, style: mono),
                TextSpan(text: ' · ${audit.outcome}'),
              ],
            ),
          ),
        gap,
        Text(
          'Log segments: ${detail.logSegments.length}',
          style: text.titleSmall,
        ),
        if (detail.logSegments.isNotEmpty) ...<Widget>[
          const SizedBox(height: BifrostSpace.s8),
          _CodePane(
            lines: <String>[
              for (final log in detail.logSegments) _displayLog(log.bytes),
            ],
          ),
        ],
      ],
    );
  }
}

/// Data or logs in mono, each of [lines] selectable and wrapped, in a pane of
/// their own on the page.
final class _CodePane extends StatelessWidget {
  const _CodePane({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final colors = BifrostColors.of(context);
    final mono = maestroMono(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border.all(color: colors.border),
        borderRadius: BorderRadius.circular(BifrostRadius.field),
      ),
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            for (final line in lines) SelectableText(line, style: mono),
          ],
        ),
      ),
    );
  }
}

/// Renders one stored log segment.
///
/// The repository already expanded any compaction, so this only has to survive
/// bytes that are not valid UTF-8 — an agent may emit anything.
String _displayLog(List<int> bytes) => utf8.decode(bytes, allowMalformed: true);
