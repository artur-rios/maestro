import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/app/workbench_inspector.dart';
import 'package:maestro/app/workbench_inspector_model.dart';
import 'package:maestro/app/workbench_status_bar.dart';
import 'package:maestro/features/projects/application/project_lifecycle_service.dart';
import 'package:maestro/features/projects/domain/project_models.dart';
import 'package:maestro/features/projects/presentation/project_controller.dart';
import 'package:maestro/features/terminal/presentation/project_terminal_drawer_controller.dart';
import 'package:maestro/features/workflows/application/agent_configuration_service.dart';
import 'package:maestro/features/workflows/application/workflow_design_service.dart';
import 'package:maestro/features/workflows/presentation/workflow_controller.dart';
import 'package:maestro/features/workflows/presentation/workflow_editor_page.dart';
import 'package:material_ui/material_ui.dart';

typedef RunStartWorkspaceBuilder = Widget Function(
  BuildContext context,
  String actorId,
  ProjectRecord project,
);

typedef WorkbenchTerminalBuilder = Widget Function(
  BuildContext context,
  String actorId,
  ProjectRecord? availableProject,
  ProjectTerminalDrawerController drawerController,
  VoidCallback onWorkbenchFocusRequested,
);

enum _WorkbenchDestination { tasks, automations, health }

enum _SelectedProjectPane { project, history, startRun }

enum WorkbenchLayoutClass { narrow, medium, wide }

const _navigatorFocusOrder = NumericFocusOrder(1);
const _workspaceFocusOrder = NumericFocusOrder(2);
const _inspectorFocusOrder = NumericFocusOrder(3);
const _terminalFocusOrder = NumericFocusOrder(4);
const _statusFocusOrder = NumericFocusOrder(5);

WorkbenchLayoutClass classifyWorkbench(double width) => switch (width) {
  >= 1200 => WorkbenchLayoutClass.wide,
  >= 720 => WorkbenchLayoutClass.medium,
  _ => WorkbenchLayoutClass.narrow,
};

final class ProjectWorkspacePage extends StatelessWidget {
  const ProjectWorkspacePage({
    required this.actorId,
    required this.lifecycleService,
    required this.emptyContent,
    this.workflowService,
    this.agentConfigurationService,
    this.runStartBuilder,
    this.runObservationBuilder,
    this.historyBuilder,
    this.terminalBuilder,
    this.onWorkspaceLabelChanged,
    super.key,
  });

  final String actorId;
  final ProjectLifecycleService lifecycleService;
  final Widget emptyContent;
  final WorkflowDesignService? workflowService;
  final AgentConfigurationService? agentConfigurationService;
  final RunStartWorkspaceBuilder? runStartBuilder;
  final RunStartWorkspaceBuilder? runObservationBuilder;
  final RunStartWorkspaceBuilder? historyBuilder;
  final WorkbenchTerminalBuilder? terminalBuilder;
  final ValueChanged<String?>? onWorkspaceLabelChanged;

  @override
  Widget build(BuildContext context) {
    return ProviderScope(
      overrides: [
        projectControllerProvider.overrideWith(ProjectController.new),
        projectLifecycleActorIdProvider.overrideWithValue(actorId),
        projectLifecycleServiceProvider.overrideWithValue(lifecycleService),
        if (workflowService != null)
          workflowDesignServiceProvider.overrideWithValue(workflowService!),
        if (agentConfigurationService != null)
          agentConfigurationServiceProvider.overrideWithValue(
            agentConfigurationService!,
          ),
        if (workflowService != null)
          workflowControllerProvider.overrideWith(WorkflowController.new),
      ],
      child: _ProjectWorkspaceView(
        actorId: actorId,
        emptyContent: emptyContent,
        runStartBuilder: runStartBuilder,
        runObservationBuilder: runObservationBuilder,
        historyBuilder: historyBuilder,
        terminalBuilder: terminalBuilder,
        onWorkspaceLabelChanged: onWorkspaceLabelChanged,
      ),
    );
  }
}

final class _ProjectWorkspaceView extends ConsumerStatefulWidget {
  const _ProjectWorkspaceView({
    required this.actorId,
    required this.emptyContent,
    required this.runStartBuilder,
    required this.runObservationBuilder,
    required this.historyBuilder,
    required this.terminalBuilder,
    required this.onWorkspaceLabelChanged,
  });

  final String actorId;
  final Widget emptyContent;
  final RunStartWorkspaceBuilder? runStartBuilder;
  final RunStartWorkspaceBuilder? runObservationBuilder;
  final RunStartWorkspaceBuilder? historyBuilder;
  final WorkbenchTerminalBuilder? terminalBuilder;
  final ValueChanged<String?>? onWorkspaceLabelChanged;

  @override
  ConsumerState<_ProjectWorkspaceView> createState() =>
      _ProjectWorkspacePageState();
}

final class _ProjectWorkspacePageState
    extends ConsumerState<_ProjectWorkspaceView> {
  final _workbenchScaffoldKey = GlobalKey<ScaffoldState>();
  final _terminalDrawerController = ProjectTerminalDrawerController();
  final _workbenchFocusNode = FocusNode(debugLabel: 'Authenticated workbench');
  var _destination = _WorkbenchDestination.tasks;
  var _selectedProjectPane = _SelectedProjectPane.project;
  String? _selectedProjectId;
  String? _publishedWorkspaceLabel;
  WorkbenchInspectorSnapshot _inspectorSnapshot = WorkbenchInspectorSnapshot(
    title: 'Project details',
    sections: <WorkbenchInspectorSection>[],
    emptyMessage: 'Select a project to inspect its source and workspace.',
  );

  @override
  void initState() {
    super.initState();
    Future<void>.microtask(
      () => ref.read(projectControllerProvider.notifier).load(),
    );
  }

  @override
  void dispose() {
    _workbenchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<ProjectWorkspaceState>(projectControllerProvider, (_, next) {
      if (_destination != _WorkbenchDestination.tasks) return;
      final snapshot = _projectInspectorSnapshot(next);
      if (snapshot != _inspectorSnapshot && mounted) {
        setState(() => _inspectorSnapshot = snapshot);
      }
    });
    final state = ref.watch(projectControllerProvider);
    _resetProjectPaneWhenSelectionChanges(state.selected?.record.id);
    _publishWorkspaceLabel(_workspaceLabel(state));
    final sidebar = MaestroCompactRows(
      child: _WorkbenchSidebar(
        state: state,
        destination: _destination,
        onDestinationSelected: _selectDestination,
        onProjectSelected: _selectProject,
      ),
    );
    final projectContent = _ProjectWorkspaceMain(
      actorId: widget.actorId,
      state: state,
      pane: _selectedProjectPane,
      onPaneSelected: _selectProjectPane,
      runStartBuilder: widget.runStartBuilder,
      runObservationBuilder: widget.runObservationBuilder,
      historyBuilder: widget.historyBuilder,
    );
    final destinationContent = switch (_destination) {
      _WorkbenchDestination.tasks => projectContent,
      _WorkbenchDestination.automations => _workflowEditor(state),
      _WorkbenchDestination.health => widget.emptyContent,
    };
    final availableProject = state.selected?.folderActionsEnabled == true
        ? state.selected!.record
        : null;
    final content = _WorkbenchMainPane(
      destinationContent: WorkbenchInspectorScope(
        onInspectorChanged: _changeInspector,
        child: destinationContent,
      ),
      terminal: widget.terminalBuilder?.call(
        context,
        widget.actorId,
        availableProject,
        _terminalDrawerController,
        _workbenchFocusNode.requestFocus,
      ),
    );
    final workbench = _ProjectWorkbench(
      scaffoldKey: _workbenchScaffoldKey,
      navigator: sidebar,
      workspace: content,
      destination: _destination,
      projectName: state.selected?.record.name,
      projectStatus: state.selected == null
          ? null
          : _availabilityLabel(state.selected!.availability),
      statusTrailing: state.status == ProjectWorkspaceStatus.loading
          ? const Text('Updating...', key: Key('workbench-status-busy'))
          : const SizedBox.shrink(),
      onDestinationSelected: _selectDestination,
      inspectorSnapshot:
          _destination == _WorkbenchDestination.tasks &&
              _inspectorSnapshot.title == 'Project details'
          ? _projectInspectorSnapshot(state)
          : _inspectorSnapshot,
    );
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.backquote, control: true):
            _ToggleWorkbenchTerminalIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _ToggleWorkbenchTerminalIntent:
              CallbackAction<_ToggleWorkbenchTerminalIntent>(
                onInvoke: (_) {
                  _terminalDrawerController.toggle();
                  return null;
                },
              ),
        },
        child: Focus(
          key: const Key('workbench-focus'),
          focusNode: _workbenchFocusNode,
          autofocus: true,
          child: workbench,
        ),
      ),
    );
  }

  Widget _workflowEditor(ProjectWorkspaceState state) => WorkflowEditorPage(
    projects: state.projects,
    deletedProjects: state.deletedProjects,
    projectCatalogReady: state.status == ProjectWorkspaceStatus.ready,
    onInspectorChanged: _changeInspector,
  );

  String _workspaceLabel(ProjectWorkspaceState state) => switch (_destination) {
    _WorkbenchDestination.tasks => state.selected?.record.name ?? 'Tasks',
    _WorkbenchDestination.automations => 'Automations',
    _WorkbenchDestination.health => 'Health',
  };

  void _publishWorkspaceLabel(String label) {
    final callback = widget.onWorkspaceLabelChanged;
    if (callback == null || label == _publishedWorkspaceLabel) return;
    _publishedWorkspaceLabel = label;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _publishedWorkspaceLabel != label) return;
      callback(label);
    });
  }

  void _selectDestination(_WorkbenchDestination value) {
    setState(() {
      _destination = value;
      _inspectorSnapshot = switch (value) {
        _WorkbenchDestination.tasks => _projectInspectorSnapshot(
          ref.read(projectControllerProvider),
        ),
        _WorkbenchDestination.automations => WorkbenchInspectorSnapshot(
          title: 'Workflow details',
          sections: const <WorkbenchInspectorSection>[],
          emptyMessage: 'Select or create a workflow to inspect it.',
        ),
        _WorkbenchDestination.health => WorkbenchInspectorSnapshot(
          title: 'Health details',
          sections: const <WorkbenchInspectorSection>[],
          emptyMessage: 'Foundation diagnostics are loading.',
        ),
      };
      if (value == _WorkbenchDestination.tasks) {
        _selectedProjectPane = _SelectedProjectPane.project;
      }
    });
  }

  void _selectProject(String projectId) {
    setState(() {
      _selectedProjectPane = _SelectedProjectPane.project;
    });
    ref.read(projectControllerProvider.notifier).select(projectId);
  }

  void _resetProjectPaneWhenSelectionChanges(String? selectedProjectId) {
    if (_selectedProjectId == selectedProjectId) return;
    _selectedProjectId = selectedProjectId;
    _selectedProjectPane = _SelectedProjectPane.project;
  }

  void _selectProjectPane(_SelectedProjectPane pane) {
    setState(() {
      _selectedProjectPane = pane;
      _inspectorSnapshot = _projectInspectorSnapshot(
        ref.read(projectControllerProvider),
      );
    });
  }

  WorkbenchInspectorSnapshot _projectInspectorSnapshot(
    ProjectWorkspaceState state,
  ) {
    final selected = state.selected;
    if (selected == null) {
      return WorkbenchInspectorSnapshot(
        title: 'Project details',
        sections: <WorkbenchInspectorSection>[],
        emptyMessage: 'Select a project to inspect its source and workspace.',
      );
    }
    final available = selected.folderActionsEnabled;
    return WorkbenchInspectorSnapshot(
      title: 'Project details',
      emptyMessage: null,
      sections: <WorkbenchInspectorSection>[
        WorkbenchInspectorSection(
          label: 'Source',
          fields: <WorkbenchInspectorField>[
            WorkbenchInspectorField(
              label: 'Project',
              value: selected.record.name,
            ),
            WorkbenchInspectorField(
              label: 'Folder',
              value: _availabilityLabel(selected.availability),
              status: available
                  ? WorkbenchInspectorStatus.success
                  : WorkbenchInspectorStatus.warning,
            ),
            WorkbenchInspectorField(
              label: 'Path',
              value: selected.record.folderPath,
            ),
            WorkbenchInspectorField(
              label: 'Pane',
              value: switch (_selectedProjectPane) {
                _SelectedProjectPane.project => 'Project',
                _SelectedProjectPane.history => 'History & audit',
                _SelectedProjectPane.startRun => 'Start run',
              },
            ),
          ],
        ),
      ],
    );
  }

  void _changeInspector(WorkbenchInspectorSnapshot snapshot) {
    if (!mounted || snapshot == _inspectorSnapshot) return;
    setState(() => _inspectorSnapshot = snapshot);
  }
}

final class _ToggleWorkbenchTerminalIntent extends Intent {
  const _ToggleWorkbenchTerminalIntent();
}

String _availabilityLabel(ProjectAvailability availability) =>
    switch (availability) {
      ProjectAvailability.available => 'Available',
      ProjectAvailability.missing => 'Missing',
      ProjectAvailability.inaccessible => 'Inaccessible',
      ProjectAvailability.notGitWorkingTree => 'Not a Git working tree',
      ProjectAvailability.notGitRoot => 'Not the Git root',
      ProjectAvailability.transientFailure => 'Check failed',
    };

final class _ProjectWorkbench extends StatelessWidget {
  const _ProjectWorkbench({
    required this.scaffoldKey,
    required this.navigator,
    required this.workspace,
    required this.destination,
    required this.projectName,
    required this.projectStatus,
    required this.statusTrailing,
    required this.onDestinationSelected,
    required this.inspectorSnapshot,
  });

  final GlobalKey<ScaffoldState> scaffoldKey;
  final Widget navigator;
  final Widget workspace;
  final _WorkbenchDestination destination;
  final String? projectName;
  final String? projectStatus;
  final Widget statusTrailing;
  final ValueChanged<_WorkbenchDestination> onDestinationSelected;
  final WorkbenchInspectorSnapshot inspectorSnapshot;

  @override
  Widget build(BuildContext context) {
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layoutClass = classifyWorkbench(constraints.maxWidth);
          return switch (layoutClass) {
            WorkbenchLayoutClass.wide => _wideWorkbench(context),
            WorkbenchLayoutClass.medium => _drawerWorkbench(
              context,
              showNavigator: true,
            ),
            WorkbenchLayoutClass.narrow => _drawerWorkbench(
              context,
              showNavigator: false,
            ),
          };
        },
      ),
    );
  }

  Widget _wideWorkbench(BuildContext context) {
    final tokens = MaestroThemeTokens.of(context);
    return Scaffold(
      key: scaffoldKey,
      backgroundColor: BifrostColors.of(context).ground,
      body: _panes(<Widget>[
        _navigatorPane(context),
        Expanded(child: _workspaceRegion(context, canInspect: false)),
        FocusTraversalOrder(
          order: _inspectorFocusOrder,
          child: SizedBox(
            key: const Key('workbench-inspector'),
            width: tokens.inspectorWidth,
            child: MaestroPane(
              child: _WorkbenchInspectorSurface(snapshot: inspectorSnapshot),
            ),
          ),
        ),
      ]),
      bottomNavigationBar: _statusStrip(),
    );
  }

  Widget _drawerWorkbench(BuildContext context, {required bool showNavigator}) {
    final tokens = MaestroThemeTokens.of(context);
    final isNarrow = !showNavigator;
    return Scaffold(
      key: scaffoldKey,
      backgroundColor: BifrostColors.of(context).ground,
      drawer: isNarrow && destination == _WorkbenchDestination.tasks
          ? Drawer(child: navigator)
          : null,
      endDrawer: Drawer(
        width: tokens.inspectorWidth,
        child: _WorkbenchInspectorSurface(
          snapshot: inspectorSnapshot,
          drawer: true,
        ),
      ),
      bottomNavigationBar: isNarrow
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _statusStrip(),
                FocusTraversalOrder(
                  order: _navigatorFocusOrder,
                  child: NavigationBar(
                    selectedIndex: destination.index,
                    onDestinationSelected: (index) => onDestinationSelected(
                      _WorkbenchDestination.values[index],
                    ),
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.folder_outlined),
                        label: 'Tasks',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.account_tree_outlined),
                        label: 'Automations',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.monitor_heart_outlined),
                        label: 'Health',
                      ),
                    ],
                  ),
                ),
              ],
            )
          : _statusStrip(),
      body: _panes(<Widget>[
        if (showNavigator) _navigatorPane(context),
        Expanded(
          child: _workspaceRegion(
            context,
            canInspect: true,
            canOpenNavigator:
                isNarrow && destination == _WorkbenchDestination.tasks,
          ),
        ),
      ]),
    );
  }

  /// The panes side by side on the ground, Bifrost's panel gap between them
  /// and at the window's sides.
  ///
  /// There is no gap above and below: the title bar and the status strip are
  /// ground themselves, and in the smallest window with the terminal open
  /// the workflow editor needs all the height between them.
  Widget _panes(List<Widget> panes) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: BifrostSizes.panelGap),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BifrostSizes.panelGap,
      children: panes,
    ),
  );

  Widget _navigatorPane(BuildContext context) => FocusTraversalOrder(
    order: _navigatorFocusOrder,
    child: SizedBox(
      key: const Key('workbench-navigator'),
      width: MaestroThemeTokens.of(context).navigatorWidth,
      child: MaestroPane(child: navigator),
    ),
  );

  /// The status strip, in the `Scaffold`'s bottom slot, above which a snack
  /// bar floats.
  Widget _statusStrip() => FocusTraversalOrder(
    order: _statusFocusOrder,
    child: WorkbenchStatusBar(
      key: const Key('workbench-status-bar'),
      projectName: projectName,
      projectStatus: projectStatus,
      terminalShortcut: 'Ctrl+` Terminal',
      trailing: statusTrailing,
    ),
  );

  Widget _workspaceRegion(
    BuildContext context, {
    required bool canInspect,
    bool canOpenNavigator = false,
  }) => _WorkbenchWorkspace(
    destination: destination,
    projectName: projectName,
    canInspect: canInspect,
    canOpenNavigator: canOpenNavigator,
    onShowInspector: () => scaffoldKey.currentState?.openEndDrawer(),
    onShowNavigator: () => scaffoldKey.currentState?.openDrawer(),
    child: workspace,
  );
}

final class _WorkbenchWorkspace extends StatelessWidget {
  const _WorkbenchWorkspace({
    required this.destination,
    required this.projectName,
    required this.canInspect,
    required this.canOpenNavigator,
    required this.onShowInspector,
    required this.onShowNavigator,
    required this.child,
  });

  final _WorkbenchDestination destination;
  final String? projectName;
  final bool canInspect;
  final bool canOpenNavigator;
  final VoidCallback onShowInspector;
  final VoidCallback onShowNavigator;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tokens = MaestroThemeTokens.of(context);
    final destinationLabel = switch (destination) {
      _WorkbenchDestination.tasks => 'Tasks',
      _WorkbenchDestination.automations => 'Automations',
      _WorkbenchDestination.health => 'Health',
    };
    final contextLabel =
        destination == _WorkbenchDestination.tasks && projectName != null
        ? '$destinationLabel · $projectName'
        : '$destinationLabel workspace';
    return MaestroPane(
      child: Material(
        key: const Key('workbench-workspace'),
        color: tokens.workspaceSurface,
        child: Column(
          children: <Widget>[
            MaestroSectionBar(
              title: Row(
                children: <Widget>[
                  if (canOpenNavigator) ...<Widget>[
                    FocusTraversalOrder(
                      order: _navigatorFocusOrder,
                      child: Semantics(
                        label: 'Show project navigator',
                        button: true,
                        child: MaestroStripButton(
                          tooltip: 'Show project navigator',
                          onPressed: onShowNavigator,
                          icon: Icons.menu,
                        ),
                      ),
                    ),
                    const SizedBox(width: BifrostSpace.s8),
                  ],
                  Expanded(child: Text(contextLabel)),
                ],
              ),
              actions: <Widget>[
                if (canInspect)
                  FocusTraversalOrder(
                    order: _inspectorFocusOrder,
                    child: Semantics(
                      label: 'Show context inspector',
                      button: true,
                      child: MaestroStripButton(
                        tooltip: 'Show context inspector',
                        onPressed: onShowInspector,
                        icon: Icons.view_sidebar_outlined,
                      ),
                    ),
                  ),
              ],
            ),
            const Divider(),
            Expanded(
              child: FocusTraversalOrder(
                order: _workspaceFocusOrder,
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _WorkbenchInspectorSurface extends StatelessWidget {
  const _WorkbenchInspectorSurface({
    required this.snapshot,
    this.drawer = false,
  });

  final WorkbenchInspectorSnapshot snapshot;
  final bool drawer;

  @override
  Widget build(BuildContext context) {
    final tokens = MaestroThemeTokens.of(context);
    final inspector = Material(
      key: drawer ? null : const Key('workbench-inspector-surface'),
      color: tokens.inspectorSurface,
      child: SafeArea(child: WorkbenchInspector(snapshot: snapshot)),
    );
    return drawer
        ? Semantics(
            label: 'Context inspector drawer',
            container: true,
            child: inspector,
          )
        : Semantics(
            label: 'Context inspector',
            container: true,
            child: inspector,
          );
  }
}

final class _WorkbenchMainPane extends StatelessWidget {
  const _WorkbenchMainPane({
    required this.destinationContent,
    required this.terminal,
  });

  final Widget destinationContent;
  final Widget? terminal;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      key: const Key('workbench-main-pane'),
      child: Column(
        children: <Widget>[
          Expanded(
            child: FocusTraversalOrder(
              order: _workspaceFocusOrder,
              child: destinationContent,
            ),
          ),
          if (terminal case final terminal?)
            FocusTraversalOrder(order: _terminalFocusOrder, child: terminal),
        ],
      ),
    );
  }
}

final class _WorkbenchSidebar extends ConsumerStatefulWidget {
  const _WorkbenchSidebar({
    required this.state,
    required this.destination,
    required this.onDestinationSelected,
    required this.onProjectSelected,
  });

  final ProjectWorkspaceState state;
  final _WorkbenchDestination destination;
  final ValueChanged<_WorkbenchDestination> onDestinationSelected;
  final ValueChanged<String> onProjectSelected;

  @override
  ConsumerState<_WorkbenchSidebar> createState() => _WorkbenchSidebarState();
}

final class _WorkbenchSidebarState extends ConsumerState<_WorkbenchSidebar> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final tokens = MaestroThemeTokens.of(context);
    final query = _query.trim().toLowerCase();
    final projects = query.isEmpty
        ? widget.state.projects
        : widget.state.projects
              .where(
                (project) => project.record.name.toLowerCase().contains(query),
              )
              .toList();
    final deletedProjects = query.isEmpty
        ? widget.state.deletedProjects
        : widget.state.deletedProjects
              .where((project) => project.name.toLowerCase().contains(query))
              .toList();
    return Material(
      key: const Key('workbench-sidebar'),
      color: tokens.navigatorSurface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const SizedBox(height: BifrostSpace.s8),
            _WorkbenchDestinationTile(
              label: 'Tasks',
              icon: Icons.task_alt_outlined,
              selected: widget.destination == _WorkbenchDestination.tasks,
              onTap: () =>
                  widget.onDestinationSelected(_WorkbenchDestination.tasks),
            ),
            _WorkbenchDestinationTile(
              label: 'Automations',
              icon: Icons.account_tree_outlined,
              selected: widget.destination == _WorkbenchDestination.automations,
              onTap: () => widget.onDestinationSelected(
                _WorkbenchDestination.automations,
              ),
            ),
            _WorkbenchDestinationTile(
              label: 'Health',
              icon: Icons.monitor_heart_outlined,
              selected: widget.destination == _WorkbenchDestination.health,
              onTap: () =>
                  widget.onDestinationSelected(_WorkbenchDestination.health),
            ),
            const Divider(height: BifrostSpace.s16),
            MaestroSectionBar(
              title: const Text('PROJECTS'),
              actions: <Widget>[
                Semantics(
                  label: 'Register project',
                  button: true,
                  child: MaestroStripButton(
                    tooltip: 'Register project',
                    onPressed:
                        widget.state.status == ProjectWorkspaceStatus.loading
                        ? null
                        : () => _ProjectSidebarActions.showRegistrationDialog(
                            context,
                            ref,
                          ),
                    icon: Icons.add,
                  ),
                ),
              ],
            ),
            Padding(
              // The field's label stands on its edge, half above it.
              padding: const EdgeInsets.fromLTRB(
                BifrostSpace.s12,
                BifrostSpace.s8,
                BifrostSpace.s12,
                BifrostSpace.s8,
              ),
              child: TextField(
                key: const Key('project-search'),
                decoration: const InputDecoration(
                  labelText: 'Search projects',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
            ),
            if (widget.state.status == ProjectWorkspaceStatus.loading)
              const LinearProgressIndicator(),
            Expanded(
              child: ListView(
                children: <Widget>[
                  if (projects.isEmpty)
                    _SidebarNote(
                      query.isEmpty
                          ? 'No active projects.'
                          : 'No matching active projects.',
                    )
                  else
                    for (final project in projects)
                      ListTile(
                        selected:
                            widget.state.selected?.record.id ==
                            project.record.id,
                        title: Text(project.record.name),
                        subtitle: project.folderActionsEnabled
                            ? null
                            : const Text('Unavailable'),
                        trailing: project.folderActionsEnabled
                            ? null
                            : Icon(
                                BifrostTone.warning.icon,
                                color: BifrostTone.warning.colorIn(
                                  BifrostColors.of(context),
                                ),
                              ),
                        onTap:
                            widget.state.status ==
                                ProjectWorkspaceStatus.loading
                            ? null
                            : () => widget.onProjectSelected(project.record.id),
                      ),
                  const Divider(height: BifrostSpace.s16),
                  const MaestroSectionBar(title: Text('Deleted projects')),
                  if (deletedProjects.isEmpty)
                    _SidebarNote(
                      query.isEmpty
                          ? 'No deleted projects.'
                          : 'No matching deleted projects.',
                    )
                  else
                    for (final project in deletedProjects)
                      ListTile(
                        title: Text(project.name),
                        subtitle: const Text('Maestro metadata retained'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Semantics(
                              label: 'Restore ${project.name}',
                              button: true,
                              child: MaestroStripButton(
                                tooltip: 'Restore ${project.name}',
                                onPressed:
                                    widget.state.status ==
                                        ProjectWorkspaceStatus.loading
                                    ? null
                                    : () => ref
                                          .read(
                                            projectControllerProvider.notifier,
                                          )
                                          .restore(project.id),
                                icon: Icons.restore,
                              ),
                            ),
                            Semantics(
                              label: 'Permanently delete ${project.name}',
                              button: true,
                              child: MaestroStripButton(
                                tooltip: 'Permanently delete ${project.name}',
                                onPressed:
                                    widget.state.status ==
                                        ProjectWorkspaceStatus.loading
                                    ? null
                                    : () =>
                                          _ProjectSidebarActions.confirmPermanentDeletion(
                                            context,
                                            ref,
                                            project.id,
                                            project.name,
                                          ),
                                icon: Icons.delete_forever_outlined,
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What one of the navigator's lists says when it has no row.
final class _SidebarNote extends StatelessWidget {
  const _SidebarNote(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: BifrostSpace.s16,
      vertical: BifrostSpace.s8,
    ),
    child: Text(
      words,
      style: Theme.of(context).textTheme.bodySmall
          ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
    ),
  );
}

final class _WorkbenchDestinationTile extends StatelessWidget {
  const _WorkbenchDestinationTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      selected: selected,
      leading: Icon(icon),
      title: Text(label),
      onTap: onTap,
    );
  }
}

final class _ProjectSidebarActions {
  const _ProjectSidebarActions._();

  static Future<void> confirmPermanentDeletion(
    BuildContext context,
    WidgetRef ref,
    String projectId,
    String projectName,
  ) async {
    final decision = await showMaestroDialog<PermanentDeletionDecision>(
      context: context,
      builder: (context) => BifrostDialogLayout(
        key: const Key('permanent-delete-project-dialog'),
        title: 'Permanently delete $projectName metadata?',
        content: const Text(
          'Affected Maestro records: the project metadata and its lifecycle '
          'audit relationship. Associated workflow links are removed, while '
          'the workflows remain editable. The source folder and files remain untouched. '
          'This cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () =>
                Navigator.pop(context, PermanentDeletionDecision.cancelled),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: MaestroThemeTokens.of(context).destructive,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () =>
                Navigator.pop(context, PermanentDeletionDecision.confirmed),
            child: const Text('Permanently delete metadata'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    await ref
        .read(projectControllerProvider.notifier)
        .permanentlyDelete(
          projectId,
          decision ?? PermanentDeletionDecision.cancelled,
        );
  }

  static Future<void> showRegistrationDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    await showMaestroDialog<void>(
      context: context,
      builder: (_) => _RegistrationDialog(
        onRegister: (name) =>
            ref.read(projectControllerProvider.notifier).register(name),
      ),
    );
  }
}

final class _RegistrationDialog extends StatefulWidget {
  const _RegistrationDialog({required this.onRegister});

  final Future<void> Function(String name) onRegister;

  @override
  State<_RegistrationDialog> createState() => _RegistrationDialogState();
}

final class _RegistrationDialogState extends State<_RegistrationDialog> {
  final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BifrostDialogLayout(
      key: const Key('register-project-dialog'),
      title: 'Register project',
      content: Semantics(
        textField: true,
        label: 'Project name',
        child: TextField(
          controller: _nameController,
          autofocus: true,
          decoration: const InputDecoration(labelText: 'Project name'),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final name = _nameController.text;
            Navigator.pop(context);
            widget.onRegister(name);
          },
          child: const Text('Choose folder and register'),
        ),
      ],
    );
  }
}

final class _ProjectWorkspaceMain extends StatelessWidget {
  const _ProjectWorkspaceMain({
    required this.actorId,
    required this.state,
    required this.pane,
    required this.onPaneSelected,
    required this.runStartBuilder,
    required this.runObservationBuilder,
    required this.historyBuilder,
  });

  final String actorId;
  final ProjectWorkspaceState state;
  final _SelectedProjectPane pane;
  final ValueChanged<_SelectedProjectPane> onPaneSelected;
  final RunStartWorkspaceBuilder? runStartBuilder;
  final RunStartWorkspaceBuilder? runObservationBuilder;
  final RunStartWorkspaceBuilder? historyBuilder;

  @override
  Widget build(BuildContext context) {
    final selected = state.selected;
    return selected == null
        ? _WorkbenchEmptyState(state: state)
        : _SelectedProjectWorkspace(
            actorId: actorId,
            state: state,
            pane: pane,
            onPaneSelected: onPaneSelected,
            runStartBuilder: runStartBuilder,
            runObservationBuilder: runObservationBuilder,
            historyBuilder: historyBuilder,
          );
  }
}

final class _WorkbenchEmptyState extends ConsumerWidget {
  const _WorkbenchEmptyState({required this.state});

  final ProjectWorkspaceState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        key: const Key('workbench-empty-state'),
        children: <Widget>[
          Expanded(
            child: Center(
              // The terminal can leave less room than large text needs.
              child: SingleChildScrollView(
                child: _EmptyWorkspaceNote(
                  icon: Icons.folder_outlined,
                  message: 'Select a project from the sidebar to begin.',
                  action: FilledButton.icon(
                    onPressed: state.status == ProjectWorkspaceStatus.loading
                        ? null
                        : () => _ProjectSidebarActions.showRegistrationDialog(
                            context,
                            ref,
                          ),
                    icon: const Icon(Icons.add),
                    label: const Text('Add Project'),
                  ),
                ),
              ),
            ),
          ),
          if (state.lifecycleFeedback case final feedback?)
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight / 2),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(BifrostSpace.s16),
                  child: _ProjectLifecycleMessage(feedback: feedback),
                ),
              ),
            ),
          if (state.failure case final failure?)
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: constraints.maxHeight / 2),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.all(BifrostSpace.s16),
                  child: _ProjectFailureMessage(failure: failure),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A state that is one sentence: an icon, the sentence as plain text, and
/// what the owner can do about it.
///
/// Drawn as Bifrost's empty state, which needs a title: a sentence there is a
/// bold heading, and is announced as one.
final class _EmptyWorkspaceNote extends StatelessWidget {
  const _EmptyWorkspaceNote({
    required this.icon,
    required this.message,
    required this.action,
  });

  final IconData icon;
  final String message;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final colors = BifrostColors.of(context);
    return Padding(
      padding: const EdgeInsets.all(BifrostSpace.s24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: BifrostSizes.formMax),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.container,
                  shape: BoxShape.circle,
                ),
                child: SizedBox.square(
                  dimension: BifrostSizes.control,
                  child: Icon(icon, color: colors.muted),
                ),
              ),
            ),
            const SizedBox(height: BifrostSpace.s12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: BifrostSpace.s16),
            action,
          ],
        ),
      ),
    );
  }
}

final class _SelectedProjectWorkspace extends ConsumerWidget {
  const _SelectedProjectWorkspace({
    required this.actorId,
    required this.state,
    required this.pane,
    required this.onPaneSelected,
    required this.runStartBuilder,
    required this.runObservationBuilder,
    required this.historyBuilder,
  });

  final String actorId;
  final ProjectWorkspaceState state;
  final _SelectedProjectPane pane;
  final ValueChanged<_SelectedProjectPane> onPaneSelected;
  final RunStartWorkspaceBuilder? runStartBuilder;
  final RunStartWorkspaceBuilder? runObservationBuilder;
  final RunStartWorkspaceBuilder? historyBuilder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = state.selected!;
    return ListView(
      // The pane is a panel gap in from its neighbour, so its content is as
      // far from that as it was when the panes touched.
      padding: const EdgeInsets.all(BifrostSpace.s16),
      children: <Widget>[
        Text(
          selected.record.name,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: BifrostSpace.s8),
        SelectableText(selected.record.folderPath, style: maestroMono(context)),
        const SizedBox(height: BifrostSpace.s16),
        LayoutBuilder(
          builder: (context, constraints) {
            final fullWidth = MediaQuery.sizeOf(context).width < 720;
            final projectTools = _projectToolsAction(fullWidth: fullWidth);
            final startRun = _startRunAction(selected, fullWidth: fullWidth);
            if (fullWidth) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  projectTools,
                  const SizedBox(height: BifrostSpace.s8),
                  startRun,
                ],
              );
            }
            return Wrap(
              spacing: BifrostSpace.s8,
              runSpacing: BifrostSpace.s8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[projectTools, startRun],
            );
          },
        ),
        const SizedBox(height: BifrostSpace.s16),
        if (pane == _SelectedProjectPane.history) ...<Widget>[
          if (historyBuilder != null)
            historyBuilder!(context, actorId, selected.record),
        ] else if (pane == _SelectedProjectPane.startRun) ...<Widget>[
          Semantics(
            label: selected.folderActionsEnabled
                ? 'Folder-dependent actions enabled'
                : 'Folder-dependent actions disabled',
            container: true,
            child: selected.folderActionsEnabled && runStartBuilder != null
                ? _compactRunPanel(
                    runStartBuilder!(context, actorId, selected.record),
                  )
                : const SizedBox(height: 1, width: double.infinity),
          ),
        ] else ...<Widget>[
          Align(
            alignment: Alignment.centerLeft,
            child: PopupMenuButton<SourcePreservationDecision>(
              tooltip: 'Project lifecycle actions',
              enabled: state.status != ProjectWorkspaceStatus.loading,
              onSelected: (decision) =>
                  _confirmSoftDeletion(context, ref, decision),
              itemBuilder: (_) =>
                  const <PopupMenuEntry<SourcePreservationDecision>>[
                    PopupMenuItem<SourcePreservationDecision>(
                      value: SourcePreservationDecision.confirmed,
                      child: Text('Move to Deleted'),
                    ),
                  ],
              borderRadius: _MenuButtonFace.corners,
              child: _MenuButtonFace(
                icon: Icons.more_horiz,
                label: 'Project lifecycle actions',
                enabled: state.status != ProjectWorkspaceStatus.loading,
              ),
            ),
          ),
          const SizedBox(height: BifrostSpace.s16),
          if (!selected.folderActionsEnabled) ...<Widget>[
            MaestroFeedback(
              tone: BifrostTone.warning,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text('Unavailable'),
                  Text(selected.remediation),
                ],
              ),
            ),
            const SizedBox(height: BifrostSpace.s12),
            Align(
              alignment: Alignment.centerLeft,
              child: Semantics(
                label: 'Refresh selected project',
                button: true,
                child: OutlinedButton.icon(
                  onPressed: state.status == ProjectWorkspaceStatus.loading
                      ? null
                      : () => ref
                            .read(projectControllerProvider.notifier)
                            .refreshSelected(),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh'),
                ),
              ),
            ),
            const SizedBox(height: BifrostSpace.s16),
          ],
          if (state.failure case final failure?
              when !{
                ProjectFailureCategory.folderMissing,
                ProjectFailureCategory.folderInaccessible,
                ProjectFailureCategory.notGitWorkingTree,
                ProjectFailureCategory.notGitRoot,
                ProjectFailureCategory.folderTransient,
              }.contains(failure.category)) ...<Widget>[
            _compactRunPanel(_ProjectFailureMessage(failure: failure)),
            const SizedBox(height: BifrostSpace.s16),
          ],
          if (state.lifecycleFeedback case final feedback?) ...<Widget>[
            _compactRunPanel(_ProjectLifecycleMessage(feedback: feedback)),
            const SizedBox(height: BifrostSpace.s16),
          ],
          Semantics(
            label: selected.folderActionsEnabled
                ? 'Folder-dependent actions enabled'
                : 'Folder-dependent actions disabled',
            container: true,
            child: const SizedBox(height: 1, width: double.infinity),
          ),
          if (runObservationBuilder != null)
            _compactRunPanel(
              runObservationBuilder!(context, actorId, selected.record),
            ),
        ],
      ],
    );
  }

  Widget _compactRunPanel(Widget child) {
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }

  Widget _projectToolsAction({required bool fullWidth}) {
    return PopupMenuButton<_SelectedProjectPane>(
      tooltip: 'Project tools',
      enabled: state.status != ProjectWorkspaceStatus.loading,
      onSelected: onPaneSelected,
      itemBuilder: (_) => const <PopupMenuEntry<_SelectedProjectPane>>[
        PopupMenuItem<_SelectedProjectPane>(
          value: _SelectedProjectPane.history,
          child: Text('History & audit'),
        ),
      ],
      borderRadius: _MenuButtonFace.corners,
      child: _MenuButtonFace(
        icon: Icons.build_outlined,
        label: 'Project tools',
        enabled: state.status != ProjectWorkspaceStatus.loading,
        fullWidth: fullWidth,
      ),
    );
  }

  Widget _startRunAction(ProjectSelection selected, {required bool fullWidth}) {
    final button = FilledButton.icon(
      onPressed:
          state.status == ProjectWorkspaceStatus.loading ||
              !selected.folderActionsEnabled ||
              runStartBuilder == null
          ? null
          : () => onPaneSelected(_SelectedProjectPane.startRun),
      icon: const Icon(Icons.play_arrow),
      label: const Text('Start run'),
    );
    return fullWidth ? SizedBox(width: double.infinity, child: button) : button;
  }

  Future<void> _confirmSoftDeletion(
    BuildContext context,
    WidgetRef ref,
    SourcePreservationDecision requested,
  ) async {
    if (requested != SourcePreservationDecision.confirmed) return;
    final decision = await showMaestroDialog<SourcePreservationDecision>(
      context: context,
      builder: (context) => BifrostDialogLayout(
        key: const Key('soft-delete-project-dialog'),
        title: 'Move project metadata to Deleted?',
        content: const Text(
          'Affected Maestro records: this project metadata and its lifecycle '
          'state. The source folder and files will remain untouched.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () =>
                Navigator.pop(context, SourcePreservationDecision.cancelled),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, SourcePreservationDecision.confirmed),
            child: const Text('Confirm metadata deletion'),
          ),
        ],
      ),
    );
    if (!context.mounted) return;
    await ref
        .read(projectControllerProvider.notifier)
        .softDelete(decision ?? SourcePreservationDecision.cancelled);
  }
}

/// The face of a button that opens one of the project's menus: the theme's
/// outlined button, enabled or not, which the menu's own ink and focus are
/// drawn under.
///
/// Not a chip: its edge is Bifrost's hairline, which hardly shows on the
/// pane, and this is a control. It has no fill, so the ink under it shows.
final class _MenuButtonFace extends StatelessWidget {
  const _MenuButtonFace({
    required this.icon,
    required this.label,
    required this.enabled,
    this.fullWidth = false,
  });

  /// The corners of the ink, for the menu's button around it.
  static final BorderRadius corners = BorderRadius.circular(BifrostRadius.pill);

  /// The size Material gives the icon of a labelled button.
  static const double _iconSize = 18;

  final IconData icon;
  final String label;
  final bool enabled;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButtonTheme.of(context).style;
    final states = <WidgetState>{if (!enabled) WidgetState.disabled};
    final foreground = style?.foregroundColor?.resolve(states);
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: StadiumBorder(
          side: style?.side?.resolve(states) ?? BorderSide.none,
        ),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: BifrostSizes.control,
          minWidth: fullWidth ? double.infinity : 0,
        ),
        child: Padding(
          padding: style?.padding?.resolve(states) ?? EdgeInsets.zero,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: _iconSize, color: foreground),
              const SizedBox(width: BifrostSpace.s8),
              Flexible(
                child: Text(
                  label,
                  style: style?.textStyle
                      ?.resolve(states)
                      ?.copyWith(color: foreground),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A project's message: its [tone]'s icon before its words, in a box with an
/// even edge. [boxKey] is the box's.
final class _ProjectMessageBox extends StatelessWidget {
  const _ProjectMessageBox({
    required this.boxKey,
    required this.tone,
    required this.child,
  });

  final Key boxKey;
  final BifrostTone tone;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      key: boxKey,
      decoration: BoxDecoration(
        color: tone == BifrostTone.error
            ? scheme.errorContainer
            : scheme.secondaryContainer,
        border: Border.all(color: tone.colorIn(BifrostColors.of(context))),
        borderRadius: BorderRadius.circular(BifrostRadius.field),
      ),
      child: Padding(
        padding: const EdgeInsets.all(BifrostSpace.s12),
        child: MaestroFeedback(tone: tone, child: child),
      ),
    );
  }
}

final class _ProjectLifecycleMessage extends StatelessWidget {
  const _ProjectLifecycleMessage({required this.feedback});

  final ProjectLifecycleFeedback feedback;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      liveRegion: true,
      label: _announcement,
      child: ExcludeSemantics(
        child: _ProjectMessageBox(
          boxKey: const Key('project-lifecycle-feedback'),
          tone: feedback.isSuccess ? BifrostTone.success : BifrostTone.error,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(feedback.message),
              if (feedback.remediation case final remediation?)
                Text(remediation),
              for (final label in feedback.activeRunLabels) Text(label),
              if (feedback.hasAdditionalActiveRuns)
                const Text('Additional active runs are not shown.'),
            ],
          ),
        ),
      ),
    );
  }

  String get _announcement => <String>[
    feedback.isSuccess
        ? 'Project lifecycle success'
        : 'Project lifecycle error',
    feedback.message,
    ?feedback.remediation,
    ...feedback.activeRunLabels,
    if (feedback.hasAdditionalActiveRuns)
      'Additional active runs are not shown.',
  ].join('. ');
}

final class _ProjectFailureMessage extends StatelessWidget {
  const _ProjectFailureMessage({required this.failure});

  final ProjectPresentationFailure failure;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: 'Project error',
      child: _ProjectMessageBox(
        boxKey: const Key('project-error-feedback'),
        tone: BifrostTone.error,
        child: Text('${failure.message}\n${failure.remediation}'),
      ),
    );
  }
}
