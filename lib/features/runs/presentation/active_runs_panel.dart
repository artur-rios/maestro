import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/app/workbench_inspector.dart';
import 'package:maestro/app/workbench_inspector_model.dart';
import 'package:maestro/features/delivery/presentation/delivery_controller.dart';
import 'package:maestro/features/delivery/presentation/delivery_panel.dart';
import 'package:maestro/features/runs/domain/run_control.dart';
import 'package:maestro/features/runs/domain/run_models.dart';
import 'package:maestro/features/runs/domain/run_observation.dart';
import 'package:maestro/features/runs/presentation/run_control_controller.dart';
import 'package:maestro/features/runs/presentation/run_observation_controller.dart';
import 'package:maestro/features/runs/presentation/run_status_icon.dart';
import 'package:material_ui/material_ui.dart';

/// Shows every run of the selected project, its ordered steps, and its output.
///
/// The controller is created once from [createController] so a rebuild of the
/// hosting workspace never discards the selection, the loaded output window, or
/// the live subscription.
final class ActiveRunsPanel extends StatefulWidget {
  const ActiveRunsPanel({
    required this.createController,
    this.createControlController,
    this.createDeliveryController,
    this.onInspectorChanged,
    super.key,
  });

  final RunObservationController Function() createController;

  /// Builds the control half of the panel. Absent when a host composes
  /// observation without the ability to act on a run.
  final RunControlController Function()? createControlController;
  final DeliveryController Function()? createDeliveryController;
  final ValueChanged<WorkbenchInspectorSnapshot>? onInspectorChanged;

  @override
  State<ActiveRunsPanel> createState() => _ActiveRunsPanelState();
}

final class _ActiveRunsPanelState extends State<ActiveRunsPanel> {
  late final RunObservationController _controller;
  RunControlController? _controls;
  WorkbenchInspectorSnapshot? _lastInspectorSnapshot;
  WorkbenchInspectorSnapshot? _scheduledInspectorSnapshot;
  ValueChanged<WorkbenchInspectorSnapshot>? _lastInspectorPublisher;
  ValueChanged<WorkbenchInspectorSnapshot>? _scheduledInspectorPublisher;

  @override
  void initState() {
    super.initState();
    _controller = widget.createController();
    _controller.addListener(_changed);
    _controls = widget.createControlController?.call()
      ?..addListener(_changed)
      // A finished control command changed the run's persisted state, so the
      // list and its steps are re-read rather than left showing the old one.
      ..onChanged = () => unawaited(_controller.load());
    _controller.load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Keeps the control half pointed at the observation view's selection.
  ///
  /// This runs after the frame rather than inside a listener: both controllers
  /// publish synchronously, so acting on one from the other's notification
  /// would re-enter `notifyListeners` while it is still dispatching.
  void _syncControls() {
    final controls = _controls;
    if (!mounted || controls == null) return;
    final selectedRunId = _controller.state.selectedRunId;
    if (controls.state.runId != selectedRunId) {
      unawaited(controls.selectRun(selectedRunId));
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    _controller.dispose();
    _controls
      ?..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _controller.state;
    final theme = Theme.of(context);
    final tokens = theme.extension<MaestroThemeTokens>();
    _scheduleInspector(
      _runInspectorSnapshot(state, _controls?.state),
      widget.onInspectorChanged ?? WorkbenchInspectorScope.maybeOf(context),
    );
    if (_controls != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _syncControls());
    }
    return Material(
      key: const Key('active-runs-section'),
      color: MaestroThemeTokens.of(context).workspaceSurface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          MaestroSectionBar(
            title: const Text('Active runs'),
            actions: <Widget>[
              MaestroStripButton(
                key: const Key('refresh-runs'),
                onPressed: state.loading ? null : _controller.load,
                tooltip: 'Refresh runs',
                icon: Icons.refresh,
              ),
            ],
          ),
          const Divider(height: 1),
          // The panel is read with its output beside its run in the smallest
          // window (900 x 640): its rows and gaps are the closest ones.
          Padding(
            padding: const EdgeInsets.fromLTRB(
              BifrostSpace.s16,
              BifrostSpace.s16,
              BifrostSpace.s16,
              BifrostSpace.s8,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (state.loading)
                  Semantics(
                    liveRegion: true,
                    label: 'Loading runs',
                    child: const LinearProgressIndicator(
                      key: Key('runs-loading'),
                    ),
                  ),
                if (state.isEmpty)
                  const Text(
                    key: Key('runs-empty'),
                    'No runs yet. Start a workflow run to observe it here.',
                  ),
                for (final run in state.runs)
                  _RunRow(
                    run: run,
                    selected: run.runId == state.selectedRunId,
                    onSelected: () => _controller.select(run.runId),
                  ),
                if (state.selectedRun != null)
                  if (_controls case final controls?) ...<Widget>[
                    const SizedBox(height: BifrostSpace.s12),
                    _ControlBar(controller: controls),
                  ],
              ],
            ),
          ),
          if (state.selectedRun case final selected?) ...<Widget>[
            const Divider(height: 1),
            // As wide as the panel, so that its bar's title stands over the
            // other headings.
            if (widget.createDeliveryController case final create?) ...<Widget>[
              DeliveryPanel(
                key: Key('delivery-${selected.runId}'),
                runId: selected.runId,
                createController: create,
              ),
              const Divider(height: 1),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(
                BifrostSpace.s16,
                BifrostSpace.s8,
                BifrostSpace.s16,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('Steps', style: theme.textTheme.titleMedium),
                  for (final step in selected.steps)
                    _StepRow(
                      step: step,
                      current: step.position == selected.currentStepPosition,
                    ),
                  const SizedBox(height: BifrostSpace.s8),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Text('Output', style: theme.textTheme.titleMedium),
                      if (state.hasEarlier)
                        TextButton(
                          key: const Key('load-earlier-output'),
                          onPressed: state.loadingEarlier
                              ? null
                              : _controller.loadEarlier,
                          child: Text(
                            state.loadingEarlier
                                ? 'Loading…'
                                : 'Load earlier output',
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: BifrostSpace.s4),
                  if (state.durability ==
                      OutputDurability.degraded) ...<Widget>[
                    const _Message(
                      messageKey: Key('output-degraded'),
                      tone: BifrostTone.warning,
                      'Durable log storage is degraded. Output is buffered and '
                      'will be written when storage recovers.',
                    ),
                    const SizedBox(height: BifrostSpace.s8),
                  ],
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color:
                          tokens?.terminalSurface ??
                          theme.colorScheme.inverseSurface,
                      border: Border.all(
                        color:
                            tokens?.subtleBorder ??
                            theme.colorScheme.outlineVariant,
                      ),
                      borderRadius: BorderRadius.circular(BifrostRadius.field),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BifrostSpace.s12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 240),
                        child: SingleChildScrollView(
                          key: Key('run-output-${selected.runId}'),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              for (final chunk in state.output)
                                _OutputChunk(chunk: chunk),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (state.failure case final failure?)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                BifrostSpace.s16,
                BifrostSpace.s8,
                BifrostSpace.s16,
                0,
              ),
              child: _Message(
                messageKey: const Key('runs-failure'),
                tone: BifrostTone.error,
                '${failure.message}\n${failure.remediation}',
              ),
            ),
        ],
      ),
    );
  }

  void _scheduleInspector(
    WorkbenchInspectorSnapshot snapshot,
    ValueChanged<WorkbenchInspectorSnapshot>? publisher,
  ) {
    if (publisher == null ||
        (snapshot == _lastInspectorSnapshot &&
            publisher == _lastInspectorPublisher) ||
        (snapshot == _scheduledInspectorSnapshot &&
            publisher == _scheduledInspectorPublisher)) {
      return;
    }
    _scheduledInspectorSnapshot = snapshot;
    _scheduledInspectorPublisher = publisher;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          _scheduledInspectorSnapshot != snapshot ||
          _scheduledInspectorPublisher != publisher) {
        return;
      }
      _scheduledInspectorSnapshot = null;
      _scheduledInspectorPublisher = null;
      if (snapshot == _lastInspectorSnapshot &&
          publisher == _lastInspectorPublisher) {
        return;
      }
      _lastInspectorSnapshot = snapshot;
      _lastInspectorPublisher = publisher;
      publisher(snapshot);
    });
  }
}

WorkbenchInspectorSnapshot _runInspectorSnapshot(
  RunObservationState state,
  RunControlState? controls,
) {
  final run = state.selectedRun;
  if (run == null) {
    return WorkbenchInspectorSnapshot(
      title: 'Run details',
      sections: <WorkbenchInspectorSection>[],
      emptyMessage: 'Select an active run to inspect its progress.',
    );
  }
  final currentStep = run.steps
      .where((step) => step.position == run.currentStepPosition)
      .firstOrNull;
  return WorkbenchInspectorSnapshot(
    title: 'Run details',
    emptyMessage: null,
    sections: <WorkbenchInspectorSection>[
      WorkbenchInspectorSection(
        label: 'Progress',
        fields: <WorkbenchInspectorField>[
          WorkbenchInspectorField(label: 'Run', value: run.label),
          WorkbenchInspectorField(
            label: 'Status',
            value: _runStatusLabel(run.status),
            status: _runInspectorStatus(run.status),
          ),
          WorkbenchInspectorField(
            label: 'Current step',
            value:
                currentStep?.name ??
                ((run.status == RunStatus.succeeded ||
                            run.status == RunStatus.deliveryPending) &&
                        run.currentStepPosition >= run.steps.length
                    ? 'Completed'
                    : 'Not started'),
          ),
          WorkbenchInspectorField(label: 'Steps', value: '${run.steps.length}'),
          WorkbenchInspectorField(
            label: 'Available controls',
            value: _availableControlsLabel(run.runId, controls),
          ),
        ],
      ),
    ],
  );
}

String _availableControlsLabel(String runId, RunControlState? controls) {
  if (controls == null) return 'Unavailable';
  if (controls.runId != runId || controls.busy) return 'Loading';
  final labels = <String>[
    for (final action in RunControlAction.values)
      if (controls.offers(action))
        switch (action) {
          RunControlAction.pause => 'Pause',
          RunControlAction.resume => 'Resume',
          RunControlAction.cancel => 'Cancel',
          RunControlAction.retry => 'Retry',
        },
  ];
  return labels.isEmpty ? 'None' : labels.join(', ');
}

WorkbenchInspectorStatus _runInspectorStatus(RunStatus status) =>
    switch (runStatusTone(status)) {
      BifrostTone.success => WorkbenchInspectorStatus.success,
      BifrostTone.error => WorkbenchInspectorStatus.error,
      BifrostTone.warning => WorkbenchInspectorStatus.warning,
      BifrostTone.neutral ||
      BifrostTone.info => WorkbenchInspectorStatus.neutral,
    };

/// What the panel has to say about how something went, announced as it
/// appears.
final class _Message extends StatelessWidget {
  const _Message(this.words, {required this.messageKey, required this.tone});

  final String words;
  final Key messageKey;
  final BifrostTone tone;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: MaestroFeedback(
      tone: tone,
      child: Text(key: messageKey, words),
    ),
  );
}

/// Pause, resume, cancel, and retry for the selected run (UC-08).
final class _ControlBar extends StatelessWidget {
  const _ControlBar({required this.controller});

  final RunControlController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = controller.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          spacing: BifrostSpace.s8,
          runSpacing: BifrostSpace.s8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            Text('Controls', style: theme.textTheme.titleMedium),
            _ControlButton(
              action: RunControlAction.pause,
              label: 'Pause',
              state: state,
              onPressed: controller.pause,
            ),
            _ControlButton(
              action: RunControlAction.resume,
              label: 'Resume',
              state: state,
              onPressed: controller.resume,
            ),
            _ControlButton(
              action: RunControlAction.cancel,
              label: 'Cancel',
              state: state,
              onPressed: controller.cancel,
            ),
            _ControlButton(
              action: RunControlAction.retry,
              label: 'Retry',
              state: state,
              onPressed: controller.openRetry,
            ),
          ],
        ),
        if (state.choosingScope) ...<Widget>[
          const SizedBox(height: BifrostSpace.s12),
          // FR-RC-05..07: the scope is the user's decision, never guessed, so
          // all three are shown and an unavailable one explains itself (AF-04).
          Text('Choose a retry scope', style: theme.textTheme.bodyMedium),
          for (final scope in state.scopes)
            _ScopeRow(
              scope: scope,
              busy: state.busy,
              onSelected: () => controller.retry(scope.action),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const Key('close-retry'),
              onPressed: controller.closeRetry,
              child: const Text('Cancel retry'),
            ),
          ),
        ],
        if (state.cancellationIncomplete) ...const <Widget>[
          SizedBox(height: BifrostSpace.s8),
          _Message(
            messageKey: Key('cancellation-incomplete'),
            tone: BifrostTone.error,
            'Cancellation incomplete: processes started by this run are '
            'still running.',
          ),
        ],
        if (state.failure case final failure?) ...<Widget>[
          const SizedBox(height: BifrostSpace.s8),
          _Message(
            messageKey: const Key('run-control-failure'),
            tone: BifrostTone.error,
            '${failure.message}\n${failure.remediation}',
          ),
        ],
      ],
    );
  }
}

final class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.action,
    required this.label,
    required this.state,
    required this.onPressed,
  });

  final RunControlAction action;
  final String label;
  final RunControlState state;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) => OutlinedButton(
    key: Key('run-control-${action.name}'),
    onPressed: state.offers(action) ? () => unawaited(onPressed()) : null,
    child: Text(label),
  );
}

final class _ScopeRow extends StatelessWidget {
  const _ScopeRow({
    required this.scope,
    required this.busy,
    required this.onSelected,
  });

  final RecoveryScope scope;
  final bool busy;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final label = _scopeLabel(scope.action);
    return Row(
      children: <Widget>[
        Expanded(
          child: TextButton(
            key: Key('retry-scope-${scope.action.name}'),
            onPressed: scope.available && !busy ? onSelected : null,
            child: Align(alignment: Alignment.centerLeft, child: Text(label)),
          ),
        ),
        if (scope.unavailableReason case final reason?)
          Expanded(
            child: Text(
              key: Key('retry-scope-reason-${scope.action.name}'),
              reason,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}

String _scopeLabel(RecoveryAction action) => switch (action) {
  RecoveryAction.retryWithPreservedContext =>
    'Retry this step with its preserved context',
  RecoveryAction.rerunStepFresh => 'Rerun this step from scratch',
  RecoveryAction.restartWorkflow => 'Restart the complete workflow',
};

final class _RunRow extends StatelessWidget {
  const _RunRow({
    required this.run,
    required this.selected,
    required this.onSelected,
  });

  final RunTopology run;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => ListTile(
    key: Key('run-row-${run.runId}'),
    selected: selected,
    dense: true,
    minTileHeight: BifrostSizes.control,
    minVerticalPadding: BifrostSpace.s4,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(BifrostRadius.field),
    ),
    onTap: onSelected,
    leading: RunStatusIcon(run.status),
    title: Text('${run.label} · ${_runStatusLabel(run.status)}'),
    subtitle: switch (run.branchName) {
      final branch? => Text(branch, style: maestroMono(context)),
      null => const Text('Branch pending'),
    },
  );
}

final class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.current});

  final ObservedStep step;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label =
        '${step.position + 1}. ${step.name} · ${_stepStatusLabel(step.status)}';
    // The current step is what FR-OB-02 asks the view to identify, so it is
    // announced rather than only colored. The row is one semantics node so the
    // status is not read twice.
    return Semantics(
      container: true,
      label: current ? '$label, current step' : label,
      child: ExcludeSemantics(
        child: Container(
          key: Key('run-step-${step.snapshotStepId}'),
          padding: const EdgeInsets.symmetric(
            vertical: BifrostSpace.s4,
            horizontal: BifrostSpace.s8,
          ),
          decoration: current
              ? BoxDecoration(
                  color: theme.listTileTheme.selectedTileColor,
                  borderRadius: BorderRadius.circular(BifrostRadius.field),
                )
              : null,
          // The CLI and its model stand at the end of the line, or under the
          // step where the two do not fit on one.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: BifrostSpace.s12,
            children: <Widget>[
              Text(
                label,
                style: current
                    ? theme.textTheme.titleSmall
                    : theme.textTheme.bodyMedium,
              ),
              if (step.cli case final cli?) Text('$cli · ${step.model}'),
            ],
          ),
        ),
      ),
    );
  }
}

final class _OutputChunk extends StatelessWidget {
  const _OutputChunk({required this.chunk});

  final RunOutputChunk chunk;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = theme.extension<MaestroThemeTokens>();
    // FR-OB-05: the source of each fragment stays visible and announced, not
    // flattened into one undifferentiated stream.
    final color = switch (chunk.channel) {
      RunLogChannel.stdout =>
        tokens?.terminalForeground ?? theme.colorScheme.onInverseSurface,
      RunLogChannel.stderr =>
        tokens?.terminalError ?? theme.colorScheme.onInverseSurface,
      RunLogChannel.system =>
        tokens?.terminalAccent ?? theme.colorScheme.onInverseSurface,
    };
    return Semantics(
      label: '${_channelLabel(chunk.channel)} output',
      child: Text(
        chunk.text,
        style: maestroMono(context).copyWith(color: color),
      ),
    );
  }
}

String _channelLabel(RunLogChannel channel) => switch (channel) {
  RunLogChannel.stdout => 'Standard',
  RunLogChannel.stderr => 'Error',
  RunLogChannel.system => 'System',
};

String _runStatusLabel(RunStatus status) => switch (status) {
  RunStatus.queued => 'Queued',
  RunStatus.starting => 'Starting',
  RunStatus.running => 'Running',
  RunStatus.pauseRequested => 'Pausing after this step',
  RunStatus.paused => 'Paused',
  RunStatus.deliveryPending => 'Delivering',
  RunStatus.succeeded => 'Succeeded',
  RunStatus.failed => 'Failed',
  RunStatus.interrupted => 'Interrupted',
  RunStatus.canceled => 'Canceled',
};

String _stepStatusLabel(RunStepStatus status) => switch (status) {
  RunStepStatus.pending => 'Pending',
  RunStepStatus.running => 'Running',
  RunStepStatus.succeeded => 'Succeeded',
  RunStepStatus.failed => 'Failed',
  RunStepStatus.interrupted => 'Interrupted',
};
