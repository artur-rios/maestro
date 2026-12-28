import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_form_spacing.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/features/runs/application/run_interruption_reconciler.dart';
import 'package:maestro/features/runs/domain/run_models.dart';
import 'package:maestro/features/runs/presentation/run_start_controller.dart';
import 'package:maestro/features/runs/presentation/run_status_icon.dart';
import 'package:material_ui/material_ui.dart';

/// Owns one run workspace controller for as long as the panel state lives.
///
/// The controller is created once from [createController] instead of being
/// injected per build, so rebuilds of the hosting workspace never discard the
/// active runs, their live tails, or the pending recovery offers.
final class RunStartPanel extends StatefulWidget {
  const RunStartPanel({required this.createController, super.key});

  final RunStartController Function() createController;

  @override
  State<RunStartPanel> createState() => _RunStartPanelState();
}

final class _RunStartPanelState extends State<RunStartPanel> {
  final TextEditingController _workItem = TextEditingController();
  late final RunStartController _controller;

  @override
  void initState() {
    super.initState();
    _controller = widget.createController();
    _controller.addListener(_changed);
    _workItem.text = _controller.state.workItem;
    _controller.load();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.removeListener(_changed);
    _controller.dispose();
    _workItem.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _controller.state;
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Material(
          key: const Key('run-start-section'),
          color: MaestroThemeTokens.of(context).workspaceSurface,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const MaestroSectionBar(title: Text('Start workflow run')),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(BifrostSpace.s16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    for (final offer in state.recoveryOffers) ...<Widget>[
                      _RecoveryOffer(
                        offer: offer,
                        onSelected: state.recoveringRunIds.contains(offer.runId)
                            ? null
                            : (action) =>
                                  _controller.selectRecovery(offer, action),
                      ),
                      const SizedBox(height: MaestroFormSpacing.fieldToField),
                    ],
                    DropdownButtonFormField<String>(
                      key: const Key('run-workflow'),
                      initialValue: state.selectedWorkflow?.id,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Workflow'),
                      items: <DropdownMenuItem<String>>[
                        for (final workflow in state.workflows)
                          DropdownMenuItem<String>(
                            value: workflow.id,
                            child: _choice(workflow.name ?? 'One-off workflow'),
                          ),
                      ],
                      onChanged: state.starting
                          ? null
                          : (value) {
                              if (value != null) {
                                _controller.selectWorkflow(value);
                              }
                            },
                    ),
                    const SizedBox(height: MaestroFormSpacing.fieldToField),
                    TextField(
                      key: const Key('run-work-item'),
                      controller: _workItem,
                      enabled: !state.starting,
                      decoration: InputDecoration(
                        labelText: state.workItemLabel,
                      ),
                      onChanged: _controller.setWorkItem,
                    ),
                    const SizedBox(height: MaestroFormSpacing.fieldToField),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final delivery = _deliveryModeField(state);
                        final branch = _branchTypeField(state);
                        if (constraints.maxWidth < 520) {
                          return Column(
                            children: <Widget>[
                              delivery,
                              const SizedBox(
                                height: MaestroFormSpacing.fieldToField,
                              ),
                              branch,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Expanded(child: delivery),
                            const SizedBox(
                              width: MaestroFormSpacing.fieldToField,
                            ),
                            Expanded(child: branch),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: MaestroFormSpacing.controlToAction),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        key: const Key('start-run'),
                        onPressed:
                            state.starting || state.selectedWorkflow == null
                            ? null
                            : _controller.start,
                        icon: const Icon(Icons.play_arrow),
                        label: Text(
                          state.starting ? 'Starting…' : 'Start isolated run',
                        ),
                      ),
                    ),
                    if (state.failure case final failure?) ...<Widget>[
                      const SizedBox(height: MaestroFormSpacing.feedback),
                      Semantics(
                        liveRegion: true,
                        child: MaestroFeedback(
                          tone: BifrostTone.error,
                          child: Text(
                            '${failure.message}\n${failure.remediation}',
                          ),
                        ),
                      ),
                    ],
                    for (final run in state.runs) ...<Widget>[
                      const Divider(height: BifrostSpace.s16),
                      _StartedRun(run: run),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _deliveryModeField(RunStartState state) =>
      DropdownButtonFormField<DeliveryMode>(
        key: const Key('run-delivery-mode'),
        initialValue: state.deliveryMode,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Delivery mode'),
        items: <DropdownMenuItem<DeliveryMode>>[
          for (final value in DeliveryMode.values)
            DropdownMenuItem<DeliveryMode>(
              value: value,
              child: _choice(value.name),
            ),
        ],
        onChanged: state.starting
            ? null
            : (value) {
                if (value != null) _controller.setDeliveryMode(value);
              },
      );

  Widget _branchTypeField(RunStartState state) =>
      DropdownButtonFormField<BranchWorkType>(
        key: const Key('run-branch-type'),
        initialValue: state.branchWorkType,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Branch type'),
        items: <DropdownMenuItem<BranchWorkType>>[
          for (final value in BranchWorkType.values)
            DropdownMenuItem<BranchWorkType>(
              value: value,
              child: _choice(_branchTypeLabel(value)),
            ),
        ],
        onChanged: state.starting
            ? null
            : (value) {
                if (value != null) _controller.setBranchWorkType(value);
              },
      );
}

/// One choice of a dropdown, on the one line its field has.
Widget _choice(String label) =>
    Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);

/// An interrupted run and the ways to recover it: in an edge of its own, so
/// that each of several keeps its buttons.
///
/// It has no fill: on Bifrost's tint of the tone the buttons' own edge falls
/// just under 3:1 in the light theme.
final class _RecoveryOffer extends StatelessWidget {
  const _RecoveryOffer({required this.offer, required this.onSelected});

  final RunRecoveryOffer offer;

  /// Null while the run is being recovered.
  final ValueChanged<RecoveryAction>? onSelected;

  @override
  Widget build(BuildContext context) {
    const tone = BifrostTone.info;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: tone.colorIn(BifrostColors.of(context))),
        borderRadius: BorderRadius.circular(BifrostRadius.field),
      ),
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s12),
        child: MaestroFeedback(
          tone: tone,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text.rich(
                TextSpan(
                  text: 'Interrupted run ',
                  children: <InlineSpan>[
                    TextSpan(text: offer.runId, style: maestroMono(context)),
                  ],
                ),
              ),
              const SizedBox(height: BifrostSpace.s8),
              Wrap(
                spacing: BifrostSpace.s8,
                runSpacing: BifrostSpace.s8,
                children: <Widget>[
                  for (final action in RecoveryAction.values)
                    if (offer.actions.contains(action))
                      OutlinedButton(
                        onPressed: switch (onSelected) {
                          null => null,
                          final select => () => select(action),
                        },
                        child: Text(_recoveryLabel(action)),
                      ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A run started from this form: its status and step, then where it works.
final class _StartedRun extends StatelessWidget {
  const _StartedRun({required this.run});

  /// What a tile puts before its title: its icon (24) and the gap after it.
  static const double _titleInset = BifrostSpace.s40;

  final VisibleRunSummary run;

  @override
  Widget build(BuildContext context) {
    final mono = maestroMono(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: RunStatusIcon(run.status),
          title: Text.rich(
            TextSpan(
              text: 'Run ',
              children: <InlineSpan>[
                TextSpan(text: run.runId, style: mono),
                TextSpan(text: ' · ${run.status.name}'),
              ],
            ),
          ),
          subtitle: Text('Current step: ${run.currentStep ?? 'Unavailable'}'),
        ),
        Padding(
          padding: const EdgeInsets.only(left: _titleInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SelectableText(run.branchName, style: mono),
              SelectableText(run.worktreePath, style: mono),
            ],
          ),
        ),
      ],
    );
  }
}

/// Names the branch prefix a kind is delivered on when it differs from the
/// kind itself.
String _branchTypeLabel(BranchWorkType type) => type.name == type.branchPrefix
    ? type.name
    : '${type.name} (${type.branchPrefix}/)';

String _recoveryLabel(RecoveryAction action) => switch (action) {
  RecoveryAction.retryWithPreservedContext => 'Retry with preserved context',
  RecoveryAction.rerunStepFresh => 'Rerun step fresh',
  RecoveryAction.restartWorkflow => 'Restart workflow',
};
