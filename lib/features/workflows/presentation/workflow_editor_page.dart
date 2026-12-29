import 'dart:math' as math;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maestro/app/maestro_empty_note.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_form_spacing.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_menu_button_face.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/app/workbench_inspector.dart';
import 'package:maestro/app/workbench_inspector_model.dart';
import 'package:maestro/features/projects/domain/project_models.dart';
import 'package:maestro/features/workflows/application/agent_cli_discovery.dart';
import 'package:maestro/features/workflows/application/agent_configuration_service.dart';
import 'package:maestro/features/workflows/domain/workflow_models.dart';
import 'package:maestro/features/workflows/presentation/workflow_controller.dart';
import 'package:material_ui/material_ui.dart';

final class WorkflowEditorPage extends ConsumerStatefulWidget {
  const WorkflowEditorPage({
    required this.projects,
    this.deletedProjects = const [],
    this.projectCatalogReady = true,
    this.onInspectorChanged,
    super.key,
  });
  final List<ProjectSelection> projects;
  final List<ProjectRecord> deletedProjects;
  final bool projectCatalogReady;
  final ValueChanged<WorkbenchInspectorSnapshot>? onInspectorChanged;

  @override
  ConsumerState<WorkflowEditorPage> createState() => _WorkflowEditorPageState();
}

final class _WorkflowEditorPageState extends ConsumerState<WorkflowEditorPage> {
  String? _selectedStepRowKey;
  String? _selectedStepDraftId;
  WorkflowKind? _selectedStepDraftKind;
  WorkbenchInspectorSnapshot? _lastInspectorSnapshot;
  WorkbenchInspectorSnapshot? _scheduledInspectorSnapshot;
  ValueChanged<WorkbenchInspectorSnapshot>? _lastInspectorPublisher;
  ValueChanged<WorkbenchInspectorSnapshot>? _scheduledInspectorPublisher;

  @override
  void initState() {
    super.initState();
    _scheduleProjectReconciliation(loadDefinitions: true);
  }

  @override
  void didUpdateWidget(covariant WorkflowEditorPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _scheduleProjectReconciliation();
  }

  void _scheduleProjectReconciliation({bool loadDefinitions = false}) {
    Future<void>.microtask(() async {
      if (!mounted) return;
      final controller = ref.read(workflowControllerProvider.notifier);
      if (widget.projectCatalogReady) {
        controller.reconcileRetainedProjectIds(<String>{
          for (final project in widget.projects) project.record.id,
          for (final project in widget.deletedProjects) project.id,
        });
      }
      if (loadDefinitions) await controller.load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(workflowControllerProvider);
    final controller = ref.read(workflowControllerProvider.notifier);
    final publisher =
        widget.onInspectorChanged ?? WorkbenchInspectorScope.maybeOf(context);
    _scheduleInspector(_workflowInspectorSnapshot(state), publisher);
    final workflowList = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MaestroSectionBar(
          title: const Text('Workflows'),
          actions: [
            PopupMenuButton<WorkflowKind>(
              tooltip: 'Create workflow',
              enabled: !state.busy && !state.catalogBusy,
              onSelected: controller.create,
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: WorkflowKind.reusable,
                  child: Text('New reusable workflow'),
                ),
                PopupMenuItem(
                  value: WorkflowKind.oneOff,
                  child: Text('New one-off workflow'),
                ),
              ],
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        const Divider(height: 1),
        if (state.busy) const LinearProgressIndicator(),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(BifrostSpace.s8),
            children: [
              if (state.definitions.isEmpty)
                const MaestroEmptyNote(
                  icon: Icons.account_tree_outlined,
                  message: 'No saved workflows.',
                ),
              for (final definition in state.definitions)
                ListTile(
                  key: ValueKey('workflow-${definition.id}'),
                  selected: state.draft.id == definition.id,
                  dense: true,
                  minTileHeight: BifrostSizes.control,
                  minVerticalPadding: BifrostSpace.s4,
                  // The list's own padding makes up the rest, so that a row's
                  // name stands under the bar's title.
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: BifrostSpace.s8,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(BifrostRadius.field),
                  ),
                  title: Text(definition.name ?? 'One-off workflow'),
                  subtitle: Text('Revision ${definition.revision}'),
                  onTap: state.busy || state.catalogBusy
                      ? null
                      : () => controller.select(definition.id),
                ),
            ],
          ),
        ),
      ],
    );
    final editor = _Editor(
      state: state,
      projects: widget.projects,
      deletedProjects: widget.deletedProjects,
      selectedStepRowKey: _selectedStepRowKey,
      onStepSelected: _selectStep,
    );
    return Material(
      key: const Key('workflow-editor-section'),
      color: MaestroThemeTokens.of(context).workspaceSurface,
      child: LayoutBuilder(
        builder: (context, constraints) => constraints.maxWidth < 760
            ? Column(
                children: [
                  SizedBox(height: 190, child: workflowList),
                  const Divider(height: 1),
                  Expanded(child: editor),
                ],
              )
            : Row(
                children: [
                  SizedBox(width: 260, child: workflowList),
                  const VerticalDivider(width: 1),
                  Expanded(child: editor),
                ],
              ),
      ),
    );
  }

  void _selectStep(String rowKey) {
    if (_selectedStepRowKey == rowKey) return;
    final draft = ref.read(workflowControllerProvider).draft;
    setState(() {
      _selectedStepRowKey = rowKey;
      _selectedStepDraftId = draft.id;
      _selectedStepDraftKind = draft.kind;
    });
  }

  WorkbenchInspectorSnapshot _workflowInspectorSnapshot(
    WorkflowEditorState state,
  ) {
    final draft = state.draft;
    final selectionBelongsToDraft =
        draft.id == _selectedStepDraftId &&
        draft.kind == _selectedStepDraftKind;
    final selected = selectionBelongsToDraft
        ? draft.steps
              .where((step) => step.rowKey == _selectedStepRowKey)
              .firstOrNull
        : null;
    return WorkbenchInspectorSnapshot(
      title: 'Workflow details',
      emptyMessage: null,
      sections: <WorkbenchInspectorSection>[
        WorkbenchInspectorSection(
          label: 'Workflow',
          fields: <WorkbenchInspectorField>[
            WorkbenchInspectorField(
              label: 'Name',
              value: draft.name?.trim().isNotEmpty == true
                  ? draft.name!.trim()
                  : draft.kind == WorkflowKind.oneOff
                  ? 'One-off workflow'
                  : 'New workflow',
            ),
            WorkbenchInspectorField(
              label: 'Kind',
              value: draft.kind == WorkflowKind.reusable
                  ? 'Reusable'
                  : 'One-off',
            ),
            WorkbenchInspectorField(
              label: 'Readiness',
              value: _readinessLabel(state.readiness),
              status: _readinessStatus(state.readiness),
            ),
            WorkbenchInspectorField(
              label: 'Agent catalog',
              value: state.catalogBusy ? 'Refreshing' : 'Idle',
              status: state.catalogBusy
                  ? WorkbenchInspectorStatus.warning
                  : WorkbenchInspectorStatus.neutral,
            ),
            WorkbenchInspectorField(
              label: 'Steps',
              value: '${draft.steps.length}',
            ),
          ],
        ),
        if (selected != null)
          WorkbenchInspectorSection(
            label: 'Selected step',
            fields: <WorkbenchInspectorField>[
              WorkbenchInspectorField(label: 'Step', value: selected.name),
              WorkbenchInspectorField(
                label: 'Kind',
                value: _stepKindLabel(selected.kind),
              ),
              WorkbenchInspectorField(
                label: 'Agent',
                value: selected.assignment == null
                    ? 'Not selected'
                    : _agentKindLabel(selected.assignment!.kind),
              ),
              WorkbenchInspectorField(
                label: 'Model',
                value: selected.assignment?.model ?? 'Not selected',
              ),
              WorkbenchInspectorField(
                label: 'Validation',
                value: state.rowErrors.contains(selected.rowKey)
                    ? 'Needs attention'
                    : selected.assignmentValidated
                    ? 'Verified'
                    : 'Unchecked',
                status: state.rowErrors.contains(selected.rowKey)
                    ? WorkbenchInspectorStatus.error
                    : selected.assignmentValidated
                    ? WorkbenchInspectorStatus.success
                    : WorkbenchInspectorStatus.neutral,
              ),
            ],
          ),
      ],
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

final class _Editor extends ConsumerWidget {
  const _Editor({
    required this.state,
    required this.projects,
    required this.deletedProjects,
    required this.selectedStepRowKey,
    required this.onStepSelected,
  });
  final WorkflowEditorState state;
  final List<ProjectSelection> projects;
  final List<ProjectRecord> deletedProjects;
  final String? selectedStepRowKey;
  final ValueChanged<String> onStepSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(workflowControllerProvider.notifier);
    final draft = state.draft;
    final enabled = !state.busy && !state.catalogBusy;
    final theme = Theme.of(context);
    final projectOptions =
        <_WorkflowProjectOption>[
          for (final project in projects)
            _WorkflowProjectOption(
              id: project.record.id,
              name: project.record.name,
              unavailable:
                  !project.folderActionsEnabled ||
                  state.unavailableProjectIds.contains(project.record.id),
              deleted: false,
            ),
          for (final project in deletedProjects)
            if (draft.projectIds.contains(project.id) &&
                !projects.any((active) => active.record.id == project.id))
              _WorkflowProjectOption(
                id: project.id,
                name: project.name,
                unavailable: true,
                deleted: true,
              ),
        ]..sort(
          (first, second) =>
              first.name.toLowerCase().compareTo(second.name.toLowerCase()),
        );
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          MaestroSectionBar(
            title: Text(draft.id == null ? 'Create workflow' : 'Edit workflow'),
            actions: <Widget>[
              FilledButton(
                onPressed: state.busy || state.catalogBusy
                    ? null
                    : controller.save,
                child: Text(state.busy ? 'Saving…' : 'Save workflow'),
              ),
              const SizedBox(width: BifrostSpace.s4),
            ],
          ),
          const Divider(height: 1),
          if (state.feedback != null || state.workflowError != null)
            _WorkflowMessages(
              feedback: state.feedback,
              error: state.workflowError,
              room: math.max(
                0,
                constraints.maxHeight -
                    MaestroThemeTokens.of(context).toolbarHeight -
                    1,
              ),
            ),
          Expanded(
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.all(BifrostSpace.s16),
                  children: [
                    SegmentedButton<WorkflowKind>(
                      segments: const [
                        ButtonSegment(
                          value: WorkflowKind.reusable,
                          label: Text('Reusable'),
                        ),
                        ButtonSegment(
                          value: WorkflowKind.oneOff,
                          label: Text('One-off'),
                        ),
                      ],
                      selected: {draft.kind},
                      onSelectionChanged: !enabled
                          ? null
                          : (value) => controller.setKind(value.single),
                    ),
                    const SizedBox(height: MaestroFormSpacing.fieldToField),
                    TextFormField(
                      key: ValueKey(
                        'workflow-name-${draft.id ?? 'new'}-${draft.kind.name}',
                      ),
                      initialValue: draft.name,
                      enabled: enabled,
                      decoration: InputDecoration(
                        labelText: draft.kind == WorkflowKind.reusable
                            ? 'Workflow name'
                            : 'Workflow name (optional)',
                        errorText:
                            state.workflowError != null &&
                                draft.kind == WorkflowKind.reusable &&
                                (draft.name?.trim().isEmpty ?? true)
                            ? 'Reusable workflows require a name.'
                            : null,
                      ),
                      onChanged: controller.setName,
                    ),
                    const SizedBox(height: MaestroFormSpacing.fieldToField),
                    DropdownButtonFormField<WorkItemType>(
                      initialValue: draft.unitType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Work-item approach',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: WorkItemType.useCase,
                          child: _Choice('Use case'),
                        ),
                        DropdownMenuItem(
                          value: WorkItemType.githubIssue,
                          child: _Choice('GitHub issue'),
                        ),
                        DropdownMenuItem(
                          value: WorkItemType.freeFormTask,
                          child: _Choice('Free-form task'),
                        ),
                      ],
                      onChanged: !enabled
                          ? null
                          : (value) {
                              if (value != null) controller.setUnitType(value);
                            },
                    ),
                    const SizedBox(height: BifrostSpace.s16),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Steps',
                            style: theme.textTheme.titleLarge,
                          ),
                        ),
                        Semantics(
                          label: 'Refresh agent catalogs',
                          button: true,
                          child: IconButton(
                            tooltip: 'Refresh agent catalogs',
                            onPressed: state.busy || state.catalogBusy
                                ? null
                                : controller.refreshAgents,
                            icon: const Icon(Icons.refresh),
                          ),
                        ),
                      ],
                    ),
                    if (state.catalogBusy) const LinearProgressIndicator(),
                    for (final (index, step) in draft.steps.indexed)
                      Focus(
                        onFocusChange: (focused) {
                          if (focused) onStepSelected(step.rowKey);
                        },
                        child: GestureDetector(
                          key: ValueKey(step.rowKey),
                          behavior: HitTestBehavior.translucent,
                          onTap: () => onStepSelected(step.rowKey),
                          child: Semantics(
                            selected: selectedStepRowKey == step.rowKey,
                            child: _StepRow(
                              step: step,
                              index: index,
                              count: draft.steps.length,
                              hasError: state.rowErrors.contains(step.rowKey),
                              enabled: enabled,
                              catalogs: state.catalogs,
                              rowState: state.agentRowStates[step.rowKey],
                              pendingKind: state.pendingCliKinds[step.rowKey],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: BifrostSpace.s12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: PopupMenuButton<WorkflowStepKind>(
                        tooltip: 'Add workflow step',
                        enabled: enabled,
                        onSelected: controller.addStep,
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: WorkflowStepKind.plan,
                            child: Text('Add Plan step'),
                          ),
                          PopupMenuItem(
                            value: WorkflowStepKind.execute,
                            child: Text('Add Execute step'),
                          ),
                          PopupMenuItem(
                            value: WorkflowStepKind.review,
                            child: Text('Add Review step'),
                          ),
                          PopupMenuItem(
                            value: WorkflowStepKind.custom,
                            child: Text('Add custom step'),
                          ),
                        ],
                        borderRadius: MaestroMenuButtonFace.corners,
                        child: MaestroMenuButtonFace(
                          icon: Icons.add,
                          label: 'Add step',
                          enabled: enabled,
                        ),
                      ),
                    ),
                    const SizedBox(height: BifrostSpace.s16),
                    Text(
                      'Associated projects',
                      style: theme.textTheme.titleLarge,
                    ),
                    Text(
                      draft.kind == WorkflowKind.oneOff
                          ? 'One-off workflows choose a project when a run starts.'
                          : 'Optional. Select every project that can reuse this workflow.',
                    ),
                    for (final project in projectOptions)
                      CheckboxListTile(
                        key: ValueKey('workflow-project-${project.id}'),
                        value: draft.projectIds.contains(project.id),
                        onChanged: !enabled || draft.kind == WorkflowKind.oneOff
                            ? null
                            : (value) => controller.toggleProject(
                                project.id,
                                value ?? false,
                              ),
                        title: Text(project.name),
                        subtitle: project.unavailable
                            ? MaestroFeedback(
                                tone: BifrostTone.warning,
                                child: Text(
                                  project.deleted
                                      ? 'Unavailable — Deleted project metadata'
                                      : 'Unavailable',
                                ),
                              )
                            : null,
                      ),
                    if (projectOptions.any((project) => project.unavailable) ||
                        state.unavailableProjectIds.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: BifrostSpace.s8),
                        child: MaestroFeedback(
                          tone: BifrostTone.warning,
                          child: Text(
                            'Editing and saving are allowed. Execution is blocked for unavailable projects.',
                          ),
                        ),
                      ),
                    const SizedBox(height: BifrostSpace.s16),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _StepRow extends ConsumerWidget {
  const _StepRow({
    required this.step,
    required this.index,
    required this.count,
    required this.hasError,
    required this.enabled,
    required this.catalogs,
    required this.rowState,
    required this.pendingKind,
  });
  final WorkflowDraftStep step;
  final int index;
  final int count;
  final bool hasError;
  final bool enabled;
  final AgentCatalogSnapshot? catalogs;
  final AgentRowState? rowState;
  final AgentCliKind? pendingKind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(workflowControllerProvider.notifier);
    final position = index + 1;
    final selectedKind = pendingKind ?? step.assignment?.kind;
    final catalog = selectedKind == null || catalogs == null
        ? null
        : catalogs!.forKind(selectedKind);
    final catalogUsable =
        catalog != null &&
        catalog.installation == AgentCliInstallation.available &&
        catalog.session == AgentCliSession.authenticated &&
        (catalog.modelVerification == AgentModelVerification.accountVerified ||
            (selectedKind == AgentCliKind.claudeCode &&
                catalog.modelVerification == AgentModelVerification.cliOnly));
    final selectedModel = step.assignment?.kind == selectedKind
        ? step.assignment?.model
        : null;
    final models = catalog?.models ?? const <String>[];
    final nameField = TextFormField(
      key: ValueKey('step-name-${step.rowKey}'),
      initialValue: step.name,
      enabled: enabled,
      decoration: InputDecoration(
        labelText: '${step.kind.name} step name',
        errorText: hasError ? 'Step $position requires a name.' : null,
      ),
      onChanged: (value) => controller.renameStep(step.rowKey, value),
    );
    final actions = <Widget>[
      Semantics(
        button: true,
        label: 'Move step $position up',
        child: IconButton(
          tooltip: 'Move step $position up',
          onPressed: enabled && index > 0
              ? () => controller.moveStepUp(step.rowKey)
              : null,
          icon: const Icon(Icons.arrow_upward),
        ),
      ),
      Semantics(
        button: true,
        label: 'Move step $position down',
        child: IconButton(
          tooltip: 'Move step $position down',
          onPressed: enabled && index < count - 1
              ? () => controller.moveStepDown(step.rowKey)
              : null,
          icon: const Icon(Icons.arrow_downward),
        ),
      ),
      Semantics(
        button: true,
        label: 'Remove step $position',
        child: IconButton(
          tooltip: 'Remove step $position',
          onPressed: enabled ? () => controller.removeStep(step.rowKey) : null,
          icon: const Icon(Icons.delete_outline),
        ),
      ),
    ];
    final agentControls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<AgentCliKind>(
          key: ValueKey('step-cli-${step.rowKey}'),
          initialValue: selectedKind,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Agent CLI for step $position',
          ),
          items: const [
            DropdownMenuItem(
              value: AgentCliKind.claudeCode,
              child: _Choice('Claude Code'),
            ),
            DropdownMenuItem(
              value: AgentCliKind.codex,
              child: _Choice('Codex'),
            ),
            DropdownMenuItem(
              value: AgentCliKind.openCode,
              child: _Choice('OpenCode'),
            ),
          ],
          onChanged: enabled
              ? (value) {
                  if (value != null) {
                    controller.selectAgentCli(step.rowKey, value);
                  }
                }
              : null,
        ),
        const SizedBox(height: MaestroFormSpacing.fieldToField),
        DropdownButtonFormField<String>(
          key: ValueKey('step-model-${step.rowKey}'),
          initialValue: selectedModel != null && models.contains(selectedModel)
              ? selectedModel
              : null,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Model for step $position',
            hintText: selectedModel != null && !models.contains(selectedModel)
                ? 'Replacement required'
                : 'Select model',
          ),
          items: [
            for (final model in models)
              DropdownMenuItem(value: model, child: _Choice(model)),
          ],
          onChanged: enabled && catalogUsable
              ? (value) {
                  if (value != null) {
                    controller.selectAgentModel(step.rowKey, value);
                  }
                }
              : null,
        ),
        const SizedBox(height: MaestroFormSpacing.feedback),
        Semantics(
          liveRegion: true,
          label: 'Agent status for step $position. ${_guidance(rowState)}',
          child: MaestroFeedback(
            tone: _guidanceTone(rowState),
            child: Text(_guidance(rowState)),
          ),
        ),
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => constraints.maxWidth < 560
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: BifrostSpace.s4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Step $position',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: MaestroFormSpacing.sectionToControl),
                  nameField,
                  const SizedBox(height: MaestroFormSpacing.fieldToField),
                  agentControls,
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(children: actions),
                  ),
                ],
              ),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: BifrostSpace.s4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // On the line of the step's name, which its field centres.
                  ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: BifrostSpace.s32,
                      minHeight: BifrostSizes.control,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      widthFactor: 1,
                      heightFactor: 1,
                      child: Text('$position'),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      children: [
                        nameField,
                        const SizedBox(height: MaestroFormSpacing.fieldToField),
                        agentControls,
                      ],
                    ),
                  ),
                  ...actions,
                ],
              ),
            ),
    );
  }

  static String _guidance(AgentRowState? state) {
    if (state == null) return 'Select an agent CLI and model.';
    return switch (state.code) {
      AgentRowStateCode.unauthenticated => 'Authenticate in the project terminal (embedded terminal when available), then refresh. Maestro never starts login.',
      AgentRowStateCode.cliOnly => 'This is a documented CLI alias; account access is checked when the step starts.',
      _ => state.guidance,
    };
  }

  static BifrostTone _guidanceTone(AgentRowState? state) =>
      switch (state?.code) {
        AgentRowStateCode.ready => BifrostTone.success,
        null ||
        AgentRowStateCode.unassigned ||
        AgentRowStateCode.cliOnly => BifrostTone.info,
        AgentRowStateCode.cliMissing ||
        AgentRowStateCode.cliInaccessible ||
        AgentRowStateCode.unauthenticated ||
        AgentRowStateCode.catalogUnverified ||
        AgentRowStateCode.modelWithdrawn => BifrostTone.warning,
      };
}

/// One choice of a dropdown, on the one line its field has.
final class _Choice extends StatelessWidget {
  const _Choice(this.label);

  final String label;

  @override
  Widget build(BuildContext context) =>
      Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
}

final class _WorkflowProjectOption {
  const _WorkflowProjectOption({
    required this.id,
    required this.name,
    required this.unavailable,
    required this.deleted,
  });

  final String id;
  final String name;
  final bool unavailable;
  final bool deleted;
}

String _readinessLabel(WorkflowReadinessStatus status) => switch (status) {
  WorkflowReadinessStatus.unchecked => 'Unchecked',
  WorkflowReadinessStatus.ready => 'Ready',
  WorkflowReadinessStatus.blocked => 'Blocked',
  WorkflowReadinessStatus.failed => 'Failed',
};

WorkbenchInspectorStatus _readinessStatus(WorkflowReadinessStatus status) =>
    switch (status) {
      WorkflowReadinessStatus.unchecked => WorkbenchInspectorStatus.neutral,
      WorkflowReadinessStatus.ready => WorkbenchInspectorStatus.success,
      WorkflowReadinessStatus.blocked => WorkbenchInspectorStatus.warning,
      WorkflowReadinessStatus.failed => WorkbenchInspectorStatus.error,
    };

String _stepKindLabel(WorkflowStepKind kind) => switch (kind) {
  WorkflowStepKind.plan => 'Plan',
  WorkflowStepKind.execute => 'Execute',
  WorkflowStepKind.review => 'Review',
  WorkflowStepKind.custom => 'Custom',
};

String _agentKindLabel(AgentCliKind kind) => switch (kind) {
  AgentCliKind.claudeCode => 'Claude Code',
  AgentCliKind.codex => 'Codex',
  AgentCliKind.openCode => 'OpenCode',
};

/// What a save came to, in view over the form.
///
/// The messages take the height they need of the [room] under the bar, before
/// the form does: the terminal can leave the page less than they need, and
/// they then scroll. In a short room they stand closer, so that none of it goes
/// to the space around them while their text is cut.
final class _WorkflowMessages extends StatelessWidget {
  const _WorkflowMessages({
    required this.feedback,
    required this.error,
    required this.room,
  });

  /// Under this, at the text's own size, two messages leave the form next to nothing.
  static const double _shortRoom = 200;

  final WorkflowFeedback? feedback;
  final String? error;
  final double room;

  @override
  Widget build(BuildContext context) {
    final tight = room < MediaQuery.textScalerOf(context).scale(_shortRoom);
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: room),
      child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: BifrostSpace.s16,
          vertical: tight ? 0 : BifrostSpace.s8,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: tight ? BifrostSpace.s4 : BifrostSpace.s8,
          children: <Widget>[
            if (feedback case final feedback?)
              _WorkflowMessage(feedback: feedback, tight: tight),
            if (error case final error?)
              MaestroMessageBox(
                tone: BifrostTone.error,
                tight: tight,
                child: Text(error),
              ),
          ],
        ),
      ),
    );
  }
}

final class _WorkflowMessage extends StatelessWidget {
  const _WorkflowMessage({required this.feedback, required this.tight});
  final WorkflowFeedback feedback;
  final bool tight;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    label:
        '${feedback.isSuccess ? 'Workflow success' : 'Workflow error'}. ${feedback.message}. ${feedback.remediation ?? ''}',
    child: ExcludeSemantics(
      child: MaestroMessageBox(
        boxKey: Key(
          feedback.isSuccess
              ? 'workflow-success-feedback'
              : 'workflow-error-feedback',
        ),
        tight: tight,
        tone: feedback.isSuccess ? BifrostTone.success : BifrostTone.error,
        child: Text([feedback.message, ?feedback.remediation].join(' ')),
      ),
    ),
  );
}
