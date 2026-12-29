// The screens the screenshot harness draws, and the world they are drawn
// over.
//
// Every screen is the real `MaestroApp`, built through its public
// constructor over this file's fakes (the suite's own are private to their
// tests; `test_support/fakes` lends the foundation probe): no capture reads a
// disk, starts a shell or an agent, or reaches a network, and a capture
// changes only when the app does. Each screen is brought to its state the way
// the suite's widget tests bring it there: through the fakes, and the taps a
// user makes. The one exception is the startup failure, which only
// `runMaestroStartup` can draw: it is drawn through it, with a window that
// fails to open.
//
// The run, history and terminal panes come through `MaestroApp`'s builders,
// as `main.dart` composes them, over fakes: the run observation, control and
// delivery repositories, a run start controller whose start and execution are
// closures, an in-memory database for the history (its repository is a
// final class over drift), and terminal sessions that write ANSI text.
//
// The theme is the user's: the appearance preference the app reads says light
// or dark (`World.appearance`), never a theme wrapped around the app.
//
// The world's fakes are this file's own, and a screen sets them through the
// world's fields: the fields are public for the screens below, their types
// private to this file.
// ignore_for_file: library_private_types_in_public_api
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_app.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/core/errors/failure.dart';
import 'package:maestro/core/errors/result.dart';
import 'package:maestro/core/storage/database/maestro_database.dart' as db;
import 'package:maestro/features/appearance/application/appearance_preference_repository.dart';
import 'package:maestro/features/appearance/domain/appearance_mode.dart';
import 'package:maestro/features/appearance/presentation/appearance_controller.dart';
import 'package:maestro/features/authentication/application/authentication_service.dart';
import 'package:maestro/features/authentication/application/external_authentication_ports.dart';
import 'package:maestro/features/authentication/domain/authentication_models.dart';
import 'package:maestro/features/authentication/domain/external_authentication_models.dart';
import 'package:maestro/features/delivery/domain/delivery_record.dart';
import 'package:maestro/features/delivery/presentation/delivery_controller.dart';
import 'package:maestro/features/foundation/application/foundation_probe.dart';
import 'package:maestro/features/foundation/domain/foundation_status.dart';
import 'package:maestro/features/history/data/drift_history_repository.dart';
import 'package:maestro/features/history/data/retention_service.dart';
import 'package:maestro/features/history/presentation/history_controller.dart';
import 'package:maestro/features/history/presentation/history_panel.dart';
import 'package:maestro/features/projects/application/project_lifecycle_service.dart';
import 'package:maestro/features/projects/application/project_service.dart';
import 'package:maestro/features/projects/domain/project_models.dart';
import 'package:maestro/features/projects/presentation/project_tools_layout.dart';
import 'package:maestro/features/runs/application/control_run.dart';
import 'package:maestro/features/runs/application/observe_runs.dart';
import 'package:maestro/features/runs/application/run_interruption_reconciler.dart';
import 'package:maestro/features/runs/application/run_orchestrator.dart';
import 'package:maestro/features/runs/application/start_isolated_run.dart';
import 'package:maestro/features/runs/domain/run_control.dart';
import 'package:maestro/features/runs/domain/run_models.dart';
import 'package:maestro/features/runs/domain/run_observation.dart';
import 'package:maestro/features/runs/presentation/active_runs_panel.dart';
import 'package:maestro/features/runs/presentation/run_control_controller.dart';
import 'package:maestro/features/runs/presentation/run_observation_controller.dart';
import 'package:maestro/features/runs/presentation/run_start_controller.dart';
import 'package:maestro/features/runs/presentation/run_start_panel.dart';
import 'package:maestro/features/terminal/application/open_project_terminal.dart';
import 'package:maestro/features/terminal/application/terminal_port.dart';
import 'package:maestro/features/terminal/domain/terminal_launch_target.dart';
import 'package:maestro/features/terminal/domain/terminal_models.dart';
import 'package:maestro/features/terminal/presentation/project_terminal_controller.dart';
import 'package:maestro/features/terminal/presentation/project_terminal_drawer_controller.dart';
import 'package:maestro/features/terminal/presentation/workbench_terminal_dock.dart';
import 'package:maestro/features/terminal/presentation/workbench_terminal_manager.dart';
import 'package:maestro/features/updates/presentation/update_controller.dart';
import 'package:maestro/features/updates/presentation/update_panel.dart';
import 'package:maestro/features/workflows/application/agent_configuration_service.dart';
import 'package:maestro/features/workflows/application/workflow_design_service.dart';
import 'package:maestro/features/workflows/domain/workflow_models.dart';
import 'package:maestro/main.dart' as app;
import 'package:maestro/platform/agents/agent_cli_adapter.dart';
import 'package:maestro/platform/auth/authentication_port.dart';
import 'package:maestro/platform/common/capability.dart';
import 'package:maestro/platform/updates/manifest_verifier.dart';
import 'package:maestro/platform/updates/package_installer.dart';
import 'package:maestro/platform/updates/release_manifest.dart';
import 'package:maestro/platform/updates/update_downloader.dart';
import 'package:maestro/platform/updates/update_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import '../../test_support/fakes/fake_foundation_probe.dart';
import 'screenshot_support.dart';

/// Pumps the app into a screen's state, its stored theme [mode], and returns
/// the world it runs over.
typedef OpenScreen = Future<World> Function(
  WidgetTester tester,
  ThemeMode mode,
);

/// One screen of the set: how it is reached, and what it must show.
class Screen {
  /// Creates a screen.
  const Screen(
    this.name, {
    required this.open,
    required this.expects,
    this.platformTheme = false,
  });

  /// The capture's name, as the file names it.
  final String name;

  /// Pumps the app and brings it to this screen.
  final OpenScreen open;

  /// What the screen shows only in its state, each looked for in the window
  /// once the screen is open: a [String] is a text (or part of one), a
  /// [Key] a widget's key, a [Finder] what it finds. A capture without one of
  /// them fails, so a wrong state is never drawn as if it were the screen.
  final List<Object> expects;

  /// Whether the screen is drawn before the preferences are read (startup):
  /// its theme is then the platform's, which the capture sets to the theme
  /// asked for instead of the opposite one.
  final bool platformTheme;
}

// --- The fixture ------------------------------------------------------------
//
// One owner signed in with Windows credentials. Four projects: "Maestro" and
// "Heimdall API" available, "Orpheus" whose folder is missing, and one whose
// name no sidebar shows whole; "Legacy importer" sits in Deleted. Workflows
// are a reusable release workflow and a one-off audit. Runs, terminals,
// history and updates are set per screen.

/// The moment the fixture is set at.
final DateTime _now = DateTime.utc(2026, 12, 20, 18);

ProjectRecord _project(
  String id,
  String name,
  String folder, {
  DateTime? deletedAt,
}) => ProjectRecord(
  id: id,
  name: name,
  normalizedName: name.toLowerCase(),
  folderPath: folder,
  createdAt: DateTime.utc(2026, 11, 2),
  updatedAt: DateTime.utc(2026, 12, 18),
  deletedAt: deletedAt,
);

final ProjectRecord _maestro = _project(
  'project-maestro',
  'Maestro',
  '/home/owner/projects/maestro',
);
final ProjectRecord _heimdall = _project(
  'project-heimdall',
  'Heimdall API',
  '/home/owner/projects/heimdall-api',
);
final ProjectRecord _orpheus = _project(
  'project-orpheus',
  'Orpheus',
  '/media/archive/orpheus',
);
final ProjectRecord _longName = _project(
  'project-long',
  'Customer onboarding portal with the regional billing integrations',
  '/home/owner/projects/onboarding-portal',
);
final ProjectRecord _legacy = _project(
  'project-legacy',
  'Legacy importer',
  '/home/owner/projects/legacy-importer',
  deletedAt: DateTime.utc(2026, 12, 12),
);

const String _missingFolder = '/media/archive/orpheus';

WorkflowDefinition _releaseWorkflow({List<WorkflowStep>? steps}) =>
    WorkflowDefinition(
      id: 'workflow-release',
      revision: 3,
      kind: WorkflowKind.reusable,
      name: 'Release',
      unitType: WorkItemType.useCase,
      supervisedDelivery: true,
      createdAt: DateTime.utc(2026, 12, 1),
      updatedAt: DateTime.utc(2026, 12, 16),
      steps:
          steps ??
          const <WorkflowStep>[
            WorkflowStep(
              id: 'plan',
              position: 0,
              kind: WorkflowStepKind.plan,
              name: 'Plan',
              cli: 'claude-code',
              model: 'sonnet',
            ),
            WorkflowStep(
              id: 'execute',
              position: 1,
              kind: WorkflowStepKind.execute,
              name: 'Execute',
              cli: 'codex',
              model: 'gpt-5.4',
            ),
            WorkflowStep(
              id: 'review',
              position: 2,
              kind: WorkflowStepKind.review,
              name: 'Review',
              cli: 'claude-code',
              model: 'sonnet',
            ),
          ],
      projectIds: <String>[_maestro.id, _heimdall.id],
    );

WorkflowDefinition _auditWorkflow() => WorkflowDefinition(
  id: 'workflow-audit',
  revision: 1,
  kind: WorkflowKind.oneOff,
  name: 'Dependency audit',
  unitType: WorkItemType.freeFormTask,
  supervisedDelivery: false,
  createdAt: DateTime.utc(2026, 12, 10),
  updatedAt: DateTime.utc(2026, 12, 10),
  steps: const <WorkflowStep>[
    WorkflowStep(
      id: 'audit-execute',
      position: 0,
      kind: WorkflowStepKind.execute,
      name: 'Execute',
      cli: 'codex',
      model: 'gpt-5.4',
    ),
  ],
  projectIds: const <String>[],
);

/// A run of Maestro with the release workflow's three steps, on [step].
RunTopology _run(
  String runId,
  String label, {
  RunStatus status = RunStatus.running,
  int step = 1,
  RunStepStatus? stepStatus,
  DateTime? at,
}) {
  const names = <String>['Plan', 'Execute', 'Review'];
  const clis = <(String, String)>[
    ('claude-code', 'sonnet'),
    ('codex', 'gpt-5.4'),
    ('claude-code', 'sonnet'),
  ];
  final when = at ?? DateTime.utc(2026, 12, 20, 17, 42);
  return RunTopology(
    runId: runId,
    projectId: _maestro.id,
    label: label,
    status: status,
    currentStepPosition: step,
    createdAt: when,
    updatedAt: when,
    branchName: 'feature/$runId',
    worktreePath: '/home/owner/.local/share/maestro/worktrees/$runId',
    steps: <ObservedStep>[
      for (var index = 0; index < names.length; index++)
        ObservedStep(
          snapshotStepId: '$runId-step-$index',
          position: index,
          name: names[index],
          kind: names[index].toLowerCase(),
          status: index < step
              ? RunStepStatus.succeeded
              : index == step
              ? stepStatus ?? RunStepStatus.running
              : RunStepStatus.pending,
          attemptCount: index <= step ? 1 : 0,
          cli: clis[index].$1,
          model: clis[index].$2,
          latestAttemptId: index == step ? '$runId-attempt' : null,
        ),
    ],
  );
}

const List<(RunLogChannel, String)> _runOutput = <(RunLogChannel, String)>[
  (RunLogChannel.system, 'Step 2 of 3 started: Execute (codex · gpt-5.4)'),
  (RunLogChannel.stdout, 'Reading docs/requirements/UC-06.md'),
  (
    RunLogChannel.stdout,
    'Editing lib/features/runs/application/control_run.dart',
  ),
  (RunLogChannel.stderr, 'warning: 2 tests skipped on this platform'),
  (
    RunLogChannel.stdout,
    'flutter test test/features/runs: +128 ~2: All tests passed!',
  ),
  (RunLogChannel.system, 'Attempt result recorded (exit 0)'),
];

/// What the terminal's shell prints: a prompt, a command with coloured
/// output, bold, and the sixteen ANSI colours in one line, so that each can be
/// judged on the terminal's background; black, which is not meant to show
/// there, is drawn on a green fill too.
const String _shellOutput =
    '\x1b[1;32mowner@workstation\x1b[0m:\x1b[1;34m~/projects/maestro\x1b[0m\$ '
    'git status --short --branch\r\n'
    '## \x1b[32mfeature/bifrost-redesign\x1b[0m...\x1b[31morigin/develop\x1b[0m '
    '[ahead \x1b[1m3\x1b[0m]\r\n'
    ' \x1b[31mM\x1b[0m lib/app/maestro_theme.dart\r\n'
    '\x1b[32mA\x1b[0m  tool/screenshots/capture_test.dart\r\n'
    '\x1b[31m??\x1b[0m build/\r\n'
    '\x1b[1;32mowner@workstation\x1b[0m:\x1b[1;34m~/projects/maestro\x1b[0m\$ '
    'ansi-colours\r\n'
    '\x1b[30mblk \x1b[31mred \x1b[32mgrn \x1b[33myel \x1b[34mblu \x1b[35mmag '
    '\x1b[36mcyn \x1b[37mwht \x1b[90mBLK \x1b[91mRED \x1b[92mGRN \x1b[93mYEL '
    '\x1b[94mBLU \x1b[95mMAG \x1b[96mCYN \x1b[97mWHT\x1b[0m\r\n'
    '\x1b[1mbold\x1b[0m \x1b[3mitalic\x1b[0m \x1b[4munderline\x1b[0m '
    '\x1b[7minverse\x1b[0m \x1b[2mdim\x1b[0m '
    '\x1b[30;42mblack on green\x1b[0m\r\n'
    '\x1b[1;32mowner@workstation\x1b[0m:\x1b[1;34m~/projects/maestro\x1b[0m\$ ';

// --- The world --------------------------------------------------------------

/// Everything one capture runs over: the fakes, set by the screen before the
/// app is pumped, and the app's own controllers once it is.
final class World {
  /// A world whose stored appearance is [mode].
  World(this.mode);

  /// The theme the stored appearance preference chose.
  final ThemeMode mode;

  AppearanceMode get _storedAppearance =>
      mode == ThemeMode.dark ? AppearanceMode.dark : AppearanceMode.light;

  // Appearance.
  bool appearanceSaveFails = false;
  late final AppearanceController appearance;

  // Authentication: Windows credentials succeed unless a screen says.
  Result<void> windowsResult = const Success<void>(null);
  Completer<Result<void>>? windowsPending;
  final _Users _users = _Users();
  final _Verifiers _verifiers = _Verifiers();

  // Projects.
  final _Projects projects = _Projects();
  final _Folders folders = _Folders();
  final _ActiveRuns activeRuns = _ActiveRuns();

  // Workflows.
  final _Workflows workflows = _Workflows();

  // Health.
  List<FoundationProbe> probes = <FoundationProbe>[
    FakeFoundationProbe.ready('storage'),
    FakeFoundationProbe.ready('git'),
    FakeFoundationProbe.ready('claude-code'),
    FakeFoundationProbe.ready('codex'),
  ];

  // Runs: what the observation, control and delivery halves read.
  final _Observations observations = _Observations();
  final RunSummaryEvents summaries = RunSummaryEvents();
  final _Controls controls = _Controls();
  final _Execution execution = _Execution();
  final _Deliveries deliveries = _Deliveries();

  // Starting a run.
  List<RunRecoveryOffer> recoveryOffers = <RunRecoveryOffer>[];
  Completer<RunStartResult>? startPending;

  // Terminals: what each new session does, in order of creation.
  final _Terminals terminals = _Terminals();

  /// The terminal drawer of the workbench, once the app built it.
  ProjectTerminalDrawerController? drawer;

  // History: an in-memory database, seeded unless a screen says.
  bool seedHistory = true;
  db.MaestroDatabase? _database;

  // Updates.
  Result<SignedManifestPayload> updateFetch = Success<SignedManifestPayload>(
    SignedManifestPayload(
      manifest: Uint8List.fromList(utf8.encode('{}')),
      signature: Uint8List(64),
    ),
  );

  /// Adds [run] to what the observation half lists and the control half
  /// controls.
  void addRun(RunTopology run) {
    observations.runs.add(run);
    controls.statuses[run.runId] = run.status;
  }

  /// Pumps `MaestroApp` over this world, signed out.
  Future<World> pump(WidgetTester tester) async {
    appearance = AppearanceController(
      repository: _StoredAppearance(
        _storedAppearance,
        fails: appearanceSaveFails,
      ),
      initialMode: _storedAppearance,
    );
    addTearDown(appearance.dispose);
    final database = db.MaestroDatabase(NativeDatabase.memory());
    _database = database;
    addTearDown(database.close);
    if (seedHistory) await _seedHistory(database);

    final windows = _Windows(this);
    final authentication = AuthenticationService(
      users: _users,
      verifiers: _verifiers,
      hasher: const _Hasher(),
      audits: _users,
      operatingSystemAuthentication: windows,
      recoveryCodes: const _RecoveryCodes(),
      settings: const _AuthenticationSettings(),
      googleAuthorization: const _Google(),
      externalGateway: const _ExternalGateway(),
      newRecoveryCodeSet: () => NewRecoveryCodeSet.generate(Random(7)),
      clock: () => _now,
      newId: _ids.next,
      scheduleExpiry: (_, _) => () {},
    );
    final projectService = ProjectService(
      repository: projects,
      folderValidator: folders,
      clock: () => _now,
      newId: _ids.next,
    );
    final lifecycle = ProjectLifecycleService(
      repository: projects,
      store: _LifecycleStore(projects),
      activeRuns: activeRuns,
      clock: () => _now,
      newId: _ids.next,
    );
    final design = WorkflowDesignService(
      repository: workflows,
      projectReadiness: const _Readiness(),
      clock: () => _now,
      newId: _ids.next,
    );
    final agents = AgentConfigurationService(
      adapters: <AgentCliAdapter>[
        _Catalog(_catalog(AgentCliKind.claudeCode)),
        _Catalog(_catalog(AgentCliKind.codex)),
        _Catalog(_catalog(AgentCliKind.openCode)),
      ],
      workflowDesignService: design,
    );

    await tester.pumpWidget(
      MaestroApp(
        appearanceController: appearance,
        authenticationService: authentication,
        authenticationPort: windows,
        authenticationSettingsRepository: const _AuthenticationSettings(),
        projectService: projectService,
        projectLifecycleService: lifecycle,
        projectFolderPicker: const _Picker(),
        workflowDesignService: design,
        agentConfigurationService: agents,
        runStartBuilder: _runStart,
        runObservationBuilder: _runObservation,
        historyBuilder: _history,
        terminalBuilder: _terminal,
        foundationProbes: probes,
      ),
    );
    await _settle(tester);
    return this;
  }

  Widget _runStart(
    BuildContext context,
    String actorId,
    ProjectRecord project,
  ) => RunStartPanel(
    key: ValueKey<String>('run-start-${project.id}'),
    createController: () => RunStartController(
      actorId: actorId,
      project: project,
      loadWorkflows: () async => workflows.definitions
          .where((workflow) => workflow.projectIds.contains(project.id))
          .toList(),
      starter: (_) =>
          startPending?.future ??
          Future<RunStartResult>.value(
            const RunStartAccepted(
              runId: 'run-8d21',
              branchName: 'feature/run-8d21',
              worktreePath: '/home/owner/.local/share/maestro/worktrees/8d21',
            ),
          ),
      execute: (_) => Completer<void>().future,
      events: summaries,
      statusFor: (_) async => null,
      recoveryOffers: recoveryOffers,
      selectRecovery: (_, _) async {},
    ),
  );

  Widget _runObservation(
    BuildContext context,
    String actorId,
    ProjectRecord project,
  ) => ActiveRunsPanel(
    key: ValueKey<String>('run-observation-${project.id}'),
    createController: () => RunObservationController(
      projectId: project.id,
      observe: ObserveRuns(repository: observations),
      events: summaries,
    ),
    createControlController: () => RunControlController(
      control: ControlRun(
        repository: controls,
        execution: execution,
        worktrees: const _Worktrees(),
        newRecoveryId: _ids.next,
        now: () => _now,
      ),
    ),
    createDeliveryController: () => DeliveryController(repository: deliveries),
  );

  Widget _history(BuildContext context, String actorId, ProjectRecord project) {
    final database = _database!;
    return ProjectToolsLayout(
      children: <Widget>[
        HistoryPanel(
          key: ValueKey<String>('history-${project.id}'),
          createController: () =>
              HistoryController(repository: DriftHistoryRepository(database)),
          retentionService: RetentionService(
            database: database,
            clock: () => _now,
            newId: _ids.next,
          ),
          actorId: actorId,
        ),
        UpdatePanel(
          key: const ValueKey<String>('application-updates'),
          createController: () => UpdateController(
            service: UpdateService(
              installedVersion: '0.1.1',
              source: _UpdateSource(this),
              verifier: const _UpdateVerifier(),
              downloader: const _UpdateDownloader(),
              installer: const _UpdateInstaller(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _terminal(
    BuildContext context,
    String actorId,
    ProjectRecord? project,
    ProjectTerminalDrawerController drawerController,
    VoidCallback onWorkbenchFocusRequested,
  ) {
    drawer = drawerController;
    final target = project == null
        ? TerminalLaunchTarget.home(workingDirectory: '/home/owner')
        : TerminalLaunchTarget.project(
            projectName: project.name,
            workingDirectory: project.folderPath,
          );
    return WorkbenchTerminalDock(
      key: const ValueKey<String>('workbench-terminal-dock'),
      drawerController: drawerController,
      launchTarget: target,
      onWorkbenchFocusRequested: onWorkbenchFocusRequested,
      createManager: () => WorkbenchTerminalManager(
        factory: (entryTarget) => ProjectTerminalController(
          workingDirectory: entryTarget.workingDirectory ?? '',
          initialFailure: entryTarget.failure,
          terminal: Terminal(maxLines: 1000),
          open: terminals.open,
        ),
      ),
    );
  }
}

/// Ids for whatever the services create: stable, so every run draws the same.
final _Ids _ids = _Ids();

final class _Ids {
  var _next = 0;
  String next() => 'id-${(_next++).toString().padLeft(4, '0')}';
}

// --- Fakes ------------------------------------------------------------------

final class _StoredAppearance implements AppearancePreferenceRepository {
  _StoredAppearance(this._mode, {required this.fails});

  AppearanceMode _mode;
  final bool fails;

  @override
  Future<AppearanceMode> load() async => _mode;

  @override
  Future<void> save(AppearanceMode mode) async {
    if (fails) throw StateError('The settings database is read-only.');
    _mode = mode;
  }
}

final class _Windows implements AuthenticationPort {
  _Windows(this._world);

  final World _world;

  @override
  Future<Result<void>> authenticateCurrentUser() =>
      _world.windowsPending?.future ??
      Future<Result<void>>.value(_world.windowsResult);

  @override
  Future<Capability> probe() async => const Capability(
    id: 'operating-system-authentication',
    state: CapabilityState.available,
    message: 'Windows authentication is available.',
  );
}

final class _Users implements LocalUserRepository, AuditRepository {
  final List<LocalUser> users = <LocalUser>[];

  @override
  Future<FailedAuthenticationHistory> recentFailedAuthentications({
    required String target,
    required DateTime since,
  }) async => FailedAuthenticationHistory.none;

  @override
  Future<void> append(AuthenticationAuditEvent event) async {}

  @override
  Future<void> deleteEvent(String eventId) async {}

  @override
  Future<void> delete(String userId) async =>
      users.removeWhere((user) => user.id == userId);

  @override
  Future<LocalUser?> findByEmail(NormalizedEmail email) async =>
      users.where((user) => user.email == email).firstOrNull;

  @override
  Future<LocalUser?> findOperatingSystemUser() async => users
      .where(
        (user) =>
            user.authenticationMethod == AuthenticationMethod.operatingSystem,
      )
      .firstOrNull;

  @override
  Future<void> save(LocalUser user) async {
    users
      ..removeWhere((existing) => existing.id == user.id)
      ..add(user);
  }

  @override
  Future<void> updateLastAuthenticatedAt(String userId, DateTime value) async {}
}

final class _Verifiers implements PasswordVerifierStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String verifier) async =>
      values[key] = verifier;
}

final class _Hasher implements PasswordHasher {
  const _Hasher();

  @override
  Future<String> create(String password) async => 'verifier:$password';

  @override
  Future<bool> verify(String verifier, String password) async =>
      verifier == 'verifier:$password';
}

final class _RecoveryCodes implements RecoveryCodeRepository {
  const _RecoveryCodes();

  @override
  Future<bool> consumeUnusedDigest(
    String userId,
    String digest,
    DateTime consumedAt,
  ) async => false;

  @override
  Future<void> saveAll(String userId, List<StoredRecoveryCode> codes) async {}
}

final class _AuthenticationSettings
    implements AuthenticationSettingsRepository {
  const _AuthenticationSettings();

  @override
  Future<ExternalAuthenticationConfiguration?> load() async => null;

  @override
  Future<void> save(ExternalAuthenticationConfiguration configuration) async {}
}

final class _Google implements GoogleBrowserAuthorization {
  const _Google();

  @override
  Future<GoogleIdToken> authorize(
    ExternalAuthenticationConfiguration configuration,
  ) async => throw StateError('No browser in a capture.');

  @override
  Future<void> cancelActiveAuthorization() async {}
}

final class _ExternalGateway implements ExternalAuthenticationGateway {
  const _ExternalGateway();

  @override
  Future<ExternalTokenGrant> signInWithGoogle({
    required String scopeId,
    required String idToken,
  }) async => throw StateError('No network in a capture.');
}

final class _Projects implements ProjectRepository {
  final List<ProjectRecord> records = <ProjectRecord>[];

  /// Holds the next catalog read until completed.
  Completer<void>? listPending;

  /// Holds the next single read (a selection, a refresh) until completed.
  Completer<void>? findPending;

  @override
  Future<ProjectRecord?> findById(String id) async {
    if (findPending case final pending?) await pending.future;
    return records.where((record) => record.id == id).firstOrNull;
  }

  @override
  Future<ProjectRecord?> findByNormalizedName(String normalizedName) async =>
      records
          .where((record) => record.normalizedName == normalizedName)
          .firstOrNull;

  @override
  Future<List<ProjectRecord>> listRetained() async {
    if (listPending case final pending?) await pending.future;
    return List<ProjectRecord>.of(records);
  }

  @override
  Future<Result<void>> save(ProjectRecord record) async {
    records.add(record);
    return const Success<void>(null);
  }

  void replace(ProjectRecord record) {
    final index = records.indexWhere((value) => value.id == record.id);
    records[index] = record;
  }
}

final class _Folders implements ProjectFolderValidator {
  @override
  Future<ProjectFolderValidation> validate(ProjectFolder folder) async =>
      folder.path == _missingFolder
      ? ProjectFolderValidation.unavailable(ProjectAvailability.missing)
      : ProjectFolderValidation.available(folder);
}

final class _Picker implements ProjectFolderPicker {
  const _Picker();

  @override
  Future<String?> chooseFolder() async => '/home/owner/projects/chosen';
}

final class _ActiveRuns implements ActiveProjectRunReader {
  List<ActiveProjectRun> runs = <ActiveProjectRun>[];

  @override
  Future<List<ActiveProjectRun>> listActiveForProject(String projectId) async =>
      List<ActiveProjectRun>.of(runs);
}

final class _LifecycleStore implements ProjectLifecycleStore {
  _LifecycleStore(this._projects);

  final _Projects _projects;

  @override
  Future<void> softDelete({
    required ProjectRecord project,
    required ProjectRecord updated,
    required ProjectLifecycleAuditEvent audit,
  }) async => _projects.replace(updated);

  @override
  Future<void> restore({
    required ProjectRecord project,
    required ProjectRecord updated,
    required ProjectLifecycleAuditEvent audit,
  }) async => _projects.replace(updated);

  @override
  Future<void> permanentlyDelete({
    required ProjectRecord project,
    required ProjectLifecycleAuditEvent audit,
  }) async =>
      _projects.records.removeWhere((record) => record.id == project.id);
}

final class _Workflows implements WorkflowRepository {
  final List<WorkflowDefinition> definitions = <WorkflowDefinition>[];

  @override
  Future<WorkflowDefinition?> findById(String id) async =>
      definitions.where((definition) => definition.id == id).firstOrNull;

  @override
  Future<List<WorkflowDefinition>> list() async =>
      List<WorkflowDefinition>.of(definitions);

  @override
  Future<WorkflowRepositorySaveResult> save({
    required WorkflowDefinition definition,
    required int? expectedRevision,
  }) async {
    definitions
      ..removeWhere((existing) => existing.id == definition.id)
      ..add(definition);
    return WorkflowRepositorySaved(definition);
  }
}

final class _Readiness implements ProjectExecutionReadinessReader {
  const _Readiness();

  @override
  Future<ProjectExecutionAvailability> availability(String projectId) async =>
      ProjectExecutionAvailability.available;
}

final class _Catalog implements AgentCliAdapter {
  const _Catalog(this.catalog);

  final AgentCliCatalog catalog;

  @override
  AgentCliKind get kind => catalog.kind;

  @override
  Future<AgentCliCatalog> discover() async => catalog;
}

AgentCliCatalog _catalog(AgentCliKind kind) => AgentCliCatalog(
  kind: kind,
  installation: AgentCliInstallation.available,
  session: AgentCliSession.authenticated,
  modelVerification: kind == AgentCliKind.claudeCode
      ? AgentModelVerification.cliOnly
      : AgentModelVerification.accountVerified,
  models: switch (kind) {
    AgentCliKind.claudeCode => const <String>['sonnet', 'opus'],
    AgentCliKind.codex => const <String>['gpt-5.4', 'gpt-5.4-mini'],
    AgentCliKind.openCode => const <String>['default'],
  },
  guidance: 'Signed in.',
);

/// A probe whose check never finishes: the health page's loading state.
final class _PendingProbe implements FoundationProbe {
  @override
  String get id => 'storage';

  @override
  Future<FoundationCheck> probe() => Completer<FoundationCheck>().future;
}

final class _Observations implements RunObservationRepository {
  final List<RunTopology> runs = <RunTopology>[];
  final Map<String, List<(RunLogChannel, String)>> output =
      <String, List<(RunLogChannel, String)>>{};

  /// Holds the next run list until completed.
  Completer<void>? listPending;

  /// How many segments the tail shows: fewer than there are leaves earlier
  /// output to load.
  int tailLimit = ObserveRuns.defaultWindowSize;

  @override
  Future<List<RunTopology>> listObservable(String projectId) async {
    if (listPending case final pending?) await pending.future;
    return List<RunTopology>.unmodifiable(runs);
  }

  @override
  Future<RunTopology?> topologyFor(String runId) async =>
      runs.where((run) => run.runId == runId).firstOrNull;

  @override
  Future<ObservedOutput> readOutputTail({
    required String runId,
    required String attemptId,
    int limit = ObserveRuns.defaultWindowSize,
  }) async {
    final segments = output[attemptId] ?? const <(RunLogChannel, String)>[];
    final count = min(limit, tailLimit);
    final start = max(0, segments.length - count);
    return _window(segments, start, segments.length);
  }

  @override
  Future<ObservedOutput> readOutputBefore({
    required String runId,
    required String attemptId,
    required int beforeSequenceExclusive,
    int limit = ObserveRuns.defaultWindowSize,
  }) async {
    final segments = output[attemptId] ?? const <(RunLogChannel, String)>[];
    final end = beforeSequenceExclusive.clamp(0, segments.length);
    return _window(segments, max(0, end - limit), end);
  }

  @override
  Future<ObservedOutput> readOutputAfter({
    required String runId,
    required String attemptId,
    required int afterSequenceExclusive,
    int limit = ObserveRuns.defaultWindowSize,
  }) async {
    final segments = output[attemptId] ?? const <(RunLogChannel, String)>[];
    final start = (afterSequenceExclusive + 1).clamp(0, segments.length);
    return _window(segments, start, min(segments.length, start + limit));
  }

  static ObservedOutput _window(
    List<(RunLogChannel, String)> segments,
    int start,
    int end,
  ) {
    if (start >= end) return ObservedOutput.empty;
    return ObservedOutput(
      chunks: <RunOutputChunk>[
        for (var index = start; index < end; index++)
          RunOutputChunk(
            channel: segments[index].$1,
            bytes: Uint8List.fromList(utf8.encode(segments[index].$2)),
          ),
      ],
      hasEarlier: start > 0,
      firstSequence: start,
      lastSequence: end - 1,
    );
  }
}

final class _Controls implements RunControlRepository {
  final Map<String, RunStatus> statuses = <String, RunStatus>{};
  RunRecoveryEvidence? evidence;

  @override
  Future<RunControlView?> controlViewOf(String runId) async => RunControlView(
    runId: runId,
    status: statuses[runId] ?? RunStatus.running,
    currentStepPosition: 1,
    updatedAt: DateTime.utc(2026, 12, 20, 17, 42),
    worktreePath: '/home/owner/.local/share/maestro/worktrees/$runId',
  );

  @override
  Future<void> requestPauseRun(String runId, DateTime at) async =>
      statuses[runId] = RunStatus.pauseRequested;

  @override
  Future<void> resumeRun(String runId, DateTime at) async =>
      statuses[runId] = RunStatus.running;

  @override
  Future<void> cancelRun({
    required String runId,
    required DateTime at,
    required String Function() newLogId,
  }) async => statuses[runId] = RunStatus.canceled;

  @override
  Future<void> recordCancellationIncomplete({
    required String runId,
    required DateTime at,
    required String Function() newLogId,
  }) async {}

  @override
  Future<RunRecoveryEvidence?> recoveryEvidenceFor(String runId) async =>
      evidence;

  @override
  Future<void> beginRecovery({
    required RunRecoveryRequest request,
    required int targetPosition,
    required DateTime at,
    DateTime? expectedRunUpdatedAt,
  }) async {}
}

final class _Execution implements RunExecutionControl {
  CancellationOutcome cancellation = CancellationOutcome.cancelled;

  @override
  void requestPause(String runId) {}

  @override
  void cancelPause(String runId) {}

  @override
  Future<CancellationOutcome> requestCancel(String runId) async => cancellation;

  @override
  Future<void>? activeExecution(String runId) => null;

  @override
  Future<void> execute(
    String runId, {
    RecoveryContextPolicy contextPolicy = RecoveryContextPolicy.preserved,
  }) async {}
}

final class _Worktrees implements RunWorktreeProbe {
  const _Worktrees();

  @override
  Future<bool> exists(String worktreePath) async => true;
}

final class _Deliveries implements DeliveryRecordRepository {
  final Map<String, DeliveryRecord> records = <String, DeliveryRecord>{};

  @override
  Future<DeliveryRecord?> findByRunId(String runId) async => records[runId];

  @override
  Future<void> save(DeliveryRecord record) async =>
      records[record.runId] = record;
}

/// What one terminal session does when it is opened.
enum _Shell { running, starting, exited, rejected }

final class _Terminals {
  /// What the sessions do, in the order they are created; past the end,
  /// they run.
  final List<_Shell> shells = <_Shell>[];
  final List<_Session> sessions = <_Session>[];
  var _opened = 0;

  Future<TerminalOpenResult> open({
    required String workingDirectory,
    required int columns,
    required int rows,
  }) {
    final shell = _opened < shells.length ? shells[_opened] : _Shell.running;
    _opened++;
    switch (shell) {
      case _Shell.starting:
        return Completer<TerminalOpenResult>().future;
      case _Shell.rejected:
        return Future<TerminalOpenResult>.value(
          const TerminalOpenResult.rejected(
            TerminalFailure(
              code: TerminalFailure.folderUnavailableCode,
              message: 'The project folder is unavailable.',
              remediation:
                  'Restore the folder or choose another project, then open '
                  'a new terminal.',
            ),
          ),
        );
      case _Shell.running:
      case _Shell.exited:
        final session = _Session(exits: shell == _Shell.exited);
        sessions.add(session);
        return Future<TerminalOpenResult>.value(
          TerminalOpenResult.opened(session),
        );
    }
  }

  /// Ends the sessions made to exit, once their output has been read.
  void exitThoseThatExit() {
    for (final session in sessions) {
      if (session.exits) session.exitWith(0);
    }
  }
}

final class _Session implements TerminalSession {
  _Session({required this.exits}) {
    // A single-subscription stream holds the text until the controller
    // listens, as a shell's first prompt waits in its pseudo-terminal.
    _output.add(Uint8List.fromList(utf8.encode(_shellOutput)));
    if (exits) {
      _output.add(Uint8List.fromList(utf8.encode('exit\r\n')));
    }
  }

  final bool exits;
  final StreamController<Uint8List> _output = StreamController<Uint8List>();
  final Completer<TerminalExit> _exit = Completer<TerminalExit>();

  @override
  Stream<Uint8List> get output => _output.stream;

  @override
  Future<TerminalExit> get exit => _exit.future;

  @override
  Future<void> write(Uint8List bytes) async {}

  @override
  Future<void> resize({required int columns, required int rows}) async {}

  @override
  Future<TerminalClosure> close() async {
    exitWith(0);
    return TerminalClosure.closed;
  }

  void exitWith(int code) {
    if (!_exit.isCompleted) _exit.complete(TerminalExit(code));
  }
}

final class _UpdateSource implements UpdateManifestSource {
  _UpdateSource(this._world);

  final World _world;

  @override
  Future<Result<SignedManifestPayload>> fetch() async => _world.updateFetch;
}

final class _UpdateVerifier implements ReleaseManifestVerifier {
  const _UpdateVerifier();

  @override
  Result<VerifiedReleaseManifest> verify(
    Uint8List manifestBytes,
    Uint8List signature,
  ) {
    final artifact = ReleaseArtifact(
      platform: 'linux',
      architecture: 'x64',
      packageType: 'appimage',
      url: Uri.parse(
        'https://git.example.org/maestro/releases/0.2.0/maestro.AppImage',
      ),
      size: 48213760,
      sha256:
          '9f2c4be1a07d6e3f58c1b2a4d9e0f7a6b5c4d3e2f1a0b9c8d7e6f5a4b3c2d1e0',
    );
    return Success<VerifiedReleaseManifest>(
      VerifiedReleaseManifest(
        manifest: ReleaseManifest(
          version: '0.2.0',
          publishedAt: DateTime.utc(2026, 12, 19, 9, 30),
          keyExpiresAt: DateTime.utc(2027, 12, 31),
          artifacts: <ReleaseArtifact>[artifact],
        ),
        artifact: artifact,
      ),
    );
  }
}

final class _UpdateDownloader implements UpdateDownloader {
  const _UpdateDownloader();

  @override
  Future<Result<StagedUpdate>> download(ReleaseArtifact artifact) async =>
      const FailureResult<StagedUpdate>(
        PlatformFailure(
          code: 'update.download.unavailable',
          message: 'No download in a capture.',
        ),
      );
}

final class _UpdateInstaller implements PackageInstaller {
  const _UpdateInstaller();

  @override
  Future<Result<void>> install(StagedUpdate update) async =>
      const FailureResult<void>(
        PlatformFailure(
          code: 'update.install.unavailable',
          message: 'No installer in a capture.',
        ),
      );
}

// --- History ----------------------------------------------------------------

/// Three finished runs of Maestro, the failed one with its whole evidence:
/// the snapshot, two attempts, their output and the audit trail.
Future<void> _seedHistory(db.MaestroDatabase database) async {
  final finished = <(String, String, String, DateTime)>[
    (
      'run-7f3a',
      'Release notes for 0.2.0',
      'succeeded',
      DateTime.utc(2026, 12, 20, 11, 5),
    ),
    (
      'run-6c1e',
      'UC-06 Delivery retries',
      'failed',
      DateTime.utc(2026, 12, 19, 16, 40),
    ),
    (
      'run-5b90',
      'Refactor the terminal dock',
      'canceled',
      DateTime.utc(2026, 12, 18, 9, 12),
    ),
  ];
  for (final (id, label, status, at) in finished) {
    await database
        .into(database.workflowRuns)
        .insert(
          db.WorkflowRunsCompanion.insert(
            id: id,
            label: label,
            status: status,
            currentStepPosition: 1,
            createdAt: at.subtract(const Duration(minutes: 25)),
            updatedAt: at,
          ),
        );
  }

  const runId = 'run-6c1e';
  final at = DateTime.utc(2026, 12, 19, 16, 15);
  await database
      .into(database.runSnapshots)
      .insert(
        db.RunSnapshotsCompanion.insert(
          runId: runId,
          schemaVersion: 1,
          canonicalPayload: const JsonEncoder.withIndent('  ')
              .convert(<String, Object?>{
                'workflow': 'Release',
                'revision': 3,
                'workItem': 'UC-06',
                'delivery': 'supervised',
                'steps': <Object?>[
                  <String, Object?>{'name': 'Plan', 'cli': 'claude-code'},
                  <String, Object?>{'name': 'Execute', 'cli': 'codex'},
                ],
              }),
          createdAt: at,
        ),
      );
  for (final (index, name, cli, model) in <(int, String, String, String)>[
    (0, 'Plan', 'claude-code', 'sonnet'),
    (1, 'Execute', 'codex', 'gpt-5.4'),
  ]) {
    await database
        .into(database.runSnapshotSteps)
        .insert(
          db.RunSnapshotStepsCompanion.insert(
            id: '$runId-step-$index',
            runId: runId,
            sourceWorkflowStepId: name.toLowerCase(),
            position: index,
            kind: name.toLowerCase(),
            name: name,
            cli: Value<String?>(cli),
            model: Value<String?>(model),
            configuration: '{}',
          ),
        );
  }
  for (final (index, status, exitCode) in <(int, String, int)>[
    (0, 'succeeded', 0),
    (1, 'failed', 1),
  ]) {
    final started = at.add(Duration(minutes: 10 * index));
    await database
        .into(database.runAttempts)
        .insert(
          db.RunAttemptsCompanion.insert(
            id: '$runId-attempt-$index',
            runId: runId,
            snapshotStepId: '$runId-step-$index',
            attemptNumber: 1,
            status: status,
            startedAt: started,
            completedAt: Value<DateTime?>(
              started.add(const Duration(minutes: 9)),
            ),
            exitCode: Value<int?>(exitCode),
            failureCode: Value<String?>(
              exitCode == 0 ? null : 'step.exit_nonzero',
            ),
          ),
        );
  }
  for (final (index, attempt, channel, text) in <(int, int, String, String)>[
    (0, 0, 'stdout', 'Plan written to .maestro/plan.md (6 tasks).'),
    (1, 1, 'stdout', 'Running flutter test test/features/delivery'),
    (2, 1, 'stderr', 'Expected: <2> retries, Actual: <3>'),
  ]) {
    final bytes = utf8.encode(text);
    await database
        .into(database.runLogSegments)
        .insert(
          db.RunLogSegmentsCompanion.insert(
            id: '$runId-log-$index',
            runId: runId,
            attemptId: '$runId-attempt-$attempt',
            snapshotStepId: '$runId-step-$attempt',
            sequence: index,
            channel: channel,
            bytes: Uint8List.fromList(bytes),
            originalByteLength: bytes.length,
            createdAt: at.add(Duration(minutes: 10 * attempt + 3)),
          ),
        );
  }
  for (final (index, action, outcome) in <(int, String, String)>[
    (0, 'run.started', 'success'),
    (1, 'run.step_failed', 'failed'),
  ]) {
    await database
        .into(database.auditEvents)
        .insert(
          db.AuditEventsCompanion.insert(
            id: '$runId-audit-$index',
            actorId: 'id-0000',
            action: action,
            target: runId,
            outcome: outcome,
            occurredAt: at.add(Duration(minutes: 20 * index)),
            details: '{}',
          ),
        );
  }
}

// --- Driving ----------------------------------------------------------------

/// Waits for the screen to come to rest, for ten seconds of frames at most:
/// a screen that never does is a fault, not a wait.
Future<void> _settle(WidgetTester tester) => tester.pumpAndSettle(
  const Duration(milliseconds: 100),
  EnginePhase.sendSemanticsUpdate,
  const Duration(seconds: 10),
);

/// A second of frames, for a screen that never rests (a spinner, an
/// indeterminate progress bar).
Future<void> _frames(WidgetTester tester) async {
  for (var frame = 0; frame < 10; frame++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Taps [target], scrolled into view first only where it is not in view.
Future<void> _tap(
  WidgetTester tester,
  Finder target, {
  bool settle = true,
}) async {
  if (target.evaluate().isEmpty) {
    throw StateError('Nothing to tap: $target');
  }
  if (target.hitTestable().evaluate().isEmpty) {
    await tester.ensureVisible(target.first);
    await _frames(tester);
  }
  await tester.tap(target.first);
  if (settle) {
    await _settle(tester);
  } else {
    await _frames(tester);
  }
}

/// Scrolls [target] into view.
Future<void> _reveal(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target.first);
  await _settle(tester);
}

/// Scrolls the list holding [within] until [target] is built and in view:
/// a lazy list builds what is far below only once scrolled near it.
Future<void> _scrollTo(
  WidgetTester tester,
  Finder target, {
  required Finder within,
}) async {
  await tester.scrollUntilVisible(
    target,
    200,
    scrollable: find
        .ancestor(of: within.first, matching: find.byType(Scrollable))
        .first,
  );
  await _settle(tester);
}

/// The app over [world], signed out.
Future<World> _signedOut(
  WidgetTester tester,
  ThemeMode mode, [
  void Function(World world)? before,
]) {
  final world = World(mode);
  before?.call(world);
  return world.pump(tester);
}

/// The workbench over the usual projects, signed in with Windows credentials.
Future<World> _workbench(
  WidgetTester tester,
  ThemeMode mode, {
  void Function(World world)? before,
  bool projects = true,
  bool settles = true,
}) async {
  final world = World(mode);
  if (projects) {
    world.projects.records.addAll(<ProjectRecord>[
      _maestro,
      _heimdall,
      _orpheus,
      _longName,
      _legacy,
    ]);
  }
  world.workflows.definitions.addAll(<WorkflowDefinition>[
    _releaseWorkflow(),
    _auditWorkflow(),
  ]);
  before?.call(world);
  await world.pump(tester);
  await _tap(tester, find.text('Sign in with Windows'), settle: settles);
  return world;
}

/// The workbench with [project] selected.
Future<World> _selected(
  WidgetTester tester,
  ThemeMode mode, {
  ProjectRecord? project,
  void Function(World world)? before,
  bool settles = true,
}) async {
  final world = await _workbench(tester, mode, before: before);
  await _tap(
    tester,
    find.descendant(
      of: find.byKey(const Key('workbench-sidebar')),
      matching: find.text((project ?? _maestro).name),
    ),
    settle: settles,
  );
  return world;
}

/// Maestro selected, its runs listed as [runs] are.
Future<World> _runs(
  WidgetTester tester,
  ThemeMode mode,
  void Function(World world) runs, {
  bool settles = true,
}) => _selected(tester, mode, before: runs, settles: settles);

/// Maestro selected and its history and audit tools open.
Future<World> _tools(
  WidgetTester tester,
  ThemeMode mode, {
  void Function(World world)? before,
}) async {
  final world = await _selected(tester, mode, before: before);
  await _tap(tester, find.byTooltip('Project tools'));
  await _tap(tester, find.text('History & audit'));
  return world;
}

/// The Automations destination.
Future<World> _automations(
  WidgetTester tester,
  ThemeMode mode, {
  void Function(World world)? before,
}) async {
  final world = await _workbench(tester, mode, before: before);
  await _tap(tester, find.text('Automations').first);
  return world;
}

/// Maestro selected and the terminal drawer shown.
Future<World> _terminal(
  WidgetTester tester,
  ThemeMode mode,
  List<_Shell> shells, {
  int newTabs = 0,
  bool settles = true,
}) async {
  final world = await _selected(
    tester,
    mode,
    before: (world) => world.terminals.shells.addAll(shells),
  );
  world.drawer!.show();
  await (settles ? _settle(tester) : _frames(tester));
  for (var tab = 0; tab < newTabs; tab++) {
    await _tap(tester, find.byKey(const Key('new-terminal')), settle: settles);
  }
  return world;
}

final List<Screen> screens = <Screen>[
  // --- Authentication -------------------------------------------------------
  Screen(
    'auth-sign-in',
    open: _signedOut,
    expects: const <Object>[
      'Local authentication',
      'Sign in with Windows',
      'Your local workspace for projects, workflows, and runs.',
    ],
  ),
  Screen(
    'auth-error',
    open: (tester, mode) async {
      final world = await _signedOut(
        tester,
        mode,
        (world) => world.windowsResult = const FailureResult<void>(
          SecurityFailure(
            code: 'authentication.operating_system.denied',
            message: 'Operating-system authentication was denied.',
          ),
        ),
      );
      await _tap(tester, find.text('Sign in with Windows'));
      return world;
    },
    expects: const <Object>[
      'Authentication was not successful.',
      Key('authentication-error-feedback'),
    ],
  ),
  Screen(
    'auth-busy',
    open: (tester, mode) async {
      final world = await _signedOut(
        tester,
        mode,
        (world) => world.windowsPending = Completer<Result<void>>(),
      );
      await _tap(tester, find.text('Sign in with Windows'), settle: false);
      return world;
    },
    expects: <Object>[find.byType(CircularProgressIndicator)],
  ),
  Screen(
    'auth-create-account',
    open: (tester, mode) async {
      final world = await _signedOut(tester, mode);
      await _tap(
        tester,
        find.widgetWithText(TextButton, 'Create local account'),
      );
      return world;
    },
    expects: const <Object>[
      'Password must contain at least 8 characters.',
      'Choose a strong, unique password.',
    ],
  ),
  Screen(
    'auth-recover',
    open: (tester, mode) async {
      final world = await _signedOut(tester, mode);
      await _tap(
        tester,
        find.widgetWithText(TextButton, 'Recover local account'),
      );
      return world;
    },
    expects: const <Object>['Recovery code', 'Confirm new password'],
  ),
  Screen(
    'auth-recover-mismatch',
    open: (tester, mode) async {
      final world = await _signedOut(tester, mode);
      await _tap(
        tester,
        find.widgetWithText(TextButton, 'Recover local account'),
      );
      for (final (label, value) in <(String, String)>[
        ('Recovery email address', 'owner@example.com'),
        ('Recovery code', 'K7QF-2M9D-XA4P'),
        ('New password', 'a-new-long-passphrase'),
        ('Confirm new password', 'a-new-long-passfrase'),
      ]) {
        await tester.enterText(find.widgetWithText(TextField, label), value);
      }
      await _tap(
        tester,
        find.widgetWithText(FilledButton, 'Recover local account'),
      );
      return world;
    },
    expects: const <Object>['New passwords do not match.'],
  ),
  Screen(
    'auth-external-settings',
    open: (tester, mode) async {
      final world = await _signedOut(tester, mode);
      await _tap(tester, find.text('Authentication settings'));
      await _reveal(tester, find.text('Save authentication settings'));
      return world;
    },
    expects: const <Object>[
      'Google OAuth client ID',
      'Save authentication settings',
    ],
  ),
  Screen(
    'auth-recovery-codes',
    open: (tester, mode) async {
      final world = await _signedOut(tester, mode);
      await _tap(
        tester,
        find.widgetWithText(TextButton, 'Create local account'),
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Email address'),
        'owner@example.com',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Password'),
        'correct-horse-battery-staple',
      );
      await _tap(
        tester,
        find.widgetWithText(FilledButton, 'Create local account'),
      );
      return world;
    },
    expects: const <Object>[
      'Record your recovery codes',
      'Acknowledge recovery codes',
    ],
  ),
  Screen(
    'auth-appearance-menu',
    open: (tester, mode) async {
      final world = await _signedOut(tester, mode);
      await _tap(tester, find.byTooltip('Appearance'));
      return world;
    },
    expects: const <Object>['System', 'Light', 'Dark'],
  ),
  Screen(
    'auth-appearance-failed',
    // The selector sits in the window's title bar, above every Scaffold. On
    // the sign-in page no Scaffold is there to show the snack bar (the app
    // reports "no descendant Scaffolds" and shows nothing), so the state is
    // drawn signed in, where the workbench's Scaffold shows it.
    open: (tester, mode) async {
      final world = await _workbench(
        tester,
        mode,
        before: (world) => world.appearanceSaveFails = true,
      );
      await _tap(tester, find.byTooltip('Appearance'));
      await _tap(
        tester,
        find.text(mode == ThemeMode.dark ? 'Light' : 'Dark').last,
        settle: false,
      );
      return world;
    },
    expects: const <Object>['Appearance preference could not be saved.'],
  ),
  Screen(
    'startup-failure',
    platformTheme: true,
    open: (tester, mode) async {
      Widget? failure;
      await app.runMaestroStartup(
        readinessSignal: null,
        initializeWindow: () async =>
            throw StateError('The window could not be created.'),
        runApplication: (widget) => failure = widget,
      );
      await tester.pumpWidget(failure!);
      await _settle(tester);
      return World(mode);
    },
    expects: const <Object>['Maestro could not initialize local security'],
  ),

  // --- The workbench --------------------------------------------------------
  Screen(
    'workbench-no-projects',
    open: (tester, mode) => _workbench(tester, mode, projects: false),
    expects: const <Object>[
      'Select a project from the sidebar to begin.',
      'No active projects.',
    ],
  ),
  Screen(
    'workbench-loading',
    open: (tester, mode) => _workbench(
      tester,
      mode,
      before: (world) => world.projects.listPending = Completer<void>(),
      settles: false,
    ),
    expects: const <Object>['Updating...'],
  ),
  Screen(
    'workbench-projects',
    open: _workbench,
    expects: <Object>[
      'Select a project from the sidebar to begin.',
      _heimdall.name,
      _orpheus.name,
      'Deleted projects',
    ],
  ),
  Screen(
    'workbench-search-none',
    open: (tester, mode) async {
      final world = await _workbench(tester, mode);
      await tester.enterText(find.byKey(const Key('project-search')), 'zebra');
      await _settle(tester);
      return world;
    },
    expects: const <Object>[
      'No matching active projects.',
      'No matching deleted projects.',
    ],
  ),
  Screen(
    'workbench-deleted',
    open: (tester, mode) => _workbench(
      tester,
      mode,
      before: (world) => world.projects.records.add(
        _project(
          'project-sandbox',
          'Agent sandbox',
          '/home/owner/projects/agent-sandbox',
          deletedAt: DateTime.utc(2026, 12, 19),
        ),
      ),
    ),
    expects: const <Object>[
      'Deleted projects',
      'Agent sandbox',
      'Maestro metadata retained',
    ],
  ),
  Screen(
    'workbench-project',
    open: (tester, mode) => _selected(tester, mode),
    expects: <Object>[
      _maestro.folderPath,
      'Start run',
      'Project lifecycle actions',
    ],
  ),
  Screen(
    'workbench-project-unavailable',
    open: (tester, mode) => _selected(tester, mode, project: _orpheus),
    expects: const <Object>['Refresh', 'Unavailable'],
  ),
  Screen(
    'workbench-lifecycle-done',
    open: (tester, mode) async {
      final world = await _workbench(tester, mode);
      await _tap(tester, find.byTooltip('Restore ${_legacy.name}'));
      return world;
    },
    expects: const <Object>[
      Key('project-lifecycle-feedback'),
      'Project metadata restored',
    ],
  ),
  Screen(
    'workbench-registration-refused',
    open: (tester, mode) async {
      final world = await _workbench(tester, mode);
      await _tap(tester, find.byTooltip('Register project'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Project name'),
        _maestro.name,
      );
      await _tap(tester, find.text('Choose folder and register'));
      return world;
    },
    expects: const <Object>[Key('project-error-feedback')],
  ),
  Screen(
    'workbench-lifecycle-error',
    open: (tester, mode) async {
      final world = await _workbench(
        tester,
        mode,
        before: (world) => world.activeRuns.runs = const <ActiveProjectRun>[
          ActiveProjectRun(id: 'run-41aa', label: 'Nightly dependency audit'),
        ],
      );
      await _tap(tester, find.byTooltip('Permanently delete ${_legacy.name}'));
      await _tap(tester, find.text('Permanently delete metadata'));
      return world;
    },
    expects: const <Object>[
      Key('project-lifecycle-feedback'),
      'Active runs still reference this project',
      'Nightly dependency audit',
    ],
  ),
  Screen(
    'workbench-tools-menu',
    open: (tester, mode) async {
      final world = await _selected(tester, mode);
      await _tap(tester, find.byTooltip('Project tools'));
      return world;
    },
    expects: const <Object>['History & audit'],
  ),
  Screen(
    'workbench-lifecycle-menu',
    open: (tester, mode) async {
      final world = await _selected(tester, mode);
      await _tap(tester, find.byTooltip('Project lifecycle actions'));
      return world;
    },
    expects: const <Object>['Move to Deleted'],
  ),
  Screen(
    'workbench-inspector-drawer',
    open: (tester, mode) async {
      final world = await _selected(tester, mode);
      // The inspector is a drawer under 1200 pixels, and a pane above.
      final show = find.byTooltip('Show context inspector');
      if (show.evaluate().isNotEmpty) await _tap(tester, show);
      return world;
    },
    expects: <Object>[
      find.byWidgetPredicate(
        (widget) =>
            widget is Drawer || widget.key == const Key('workbench-inspector'),
      ),
    ],
  ),
  Screen(
    'workbench-status-busy',
    open: (tester, mode) async {
      final world = await _selected(tester, mode);
      world.projects.findPending = Completer<void>();
      await _tap(
        tester,
        find.descendant(
          of: find.byKey(const Key('workbench-sidebar')),
          matching: find.text(_heimdall.name),
        ),
        settle: false,
      );
      return world;
    },
    expects: const <Object>[Key('workbench-status-busy'), 'Updating...'],
  ),
  Screen(
    'dialog-register',
    open: (tester, mode) async {
      final world = await _workbench(tester, mode);
      await _tap(tester, find.byTooltip('Register project'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Project name'),
        'Fortuna API',
      );
      await _settle(tester);
      return world;
    },
    expects: const <Object>[
      Key('register-project-dialog'),
      'Choose folder and register',
    ],
  ),
  Screen(
    'dialog-soft-delete',
    open: (tester, mode) async {
      final world = await _selected(tester, mode);
      await _tap(tester, find.byTooltip('Project lifecycle actions'));
      await _tap(tester, find.text('Move to Deleted'));
      return world;
    },
    expects: const <Object>[
      Key('soft-delete-project-dialog'),
      'Confirm metadata deletion',
    ],
  ),
  Screen(
    'dialog-permanent-delete',
    open: (tester, mode) async {
      final world = await _workbench(tester, mode);
      await _tap(tester, find.byTooltip('Permanently delete ${_legacy.name}'));
      return world;
    },
    expects: const <Object>[
      Key('permanent-delete-project-dialog'),
      'Permanently delete metadata',
    ],
  ),

  // --- Runs -----------------------------------------------------------------
  Screen(
    'run-start',
    open: (tester, mode) async {
      final world = await _selected(tester, mode);
      await _tap(tester, find.text('Start run'));
      return world;
    },
    expects: const <Object>[Key('run-start-section'), 'Start isolated run'],
  ),
  Screen(
    'run-start-recovery',
    open: (tester, mode) async {
      final world = await _selected(
        tester,
        mode,
        before: (world) => world.recoveryOffers = <RunRecoveryOffer>[
          RunRecoveryOffer(
            runId: 'run-0412',
            projectId: _maestro.id,
            interruptedAttemptId: 'run-0412-attempt',
            evidenceUpdatedAt: DateTime.utc(2026, 12, 20, 8, 3),
            actions: const <RecoveryAction>{
              RecoveryAction.retryWithPreservedContext,
              RecoveryAction.rerunStepFresh,
              RecoveryAction.restartWorkflow,
            },
          ),
        ],
      );
      await _tap(tester, find.text('Start run'));
      return world;
    },
    expects: const <Object>['Interrupted run run-0412', 'Restart workflow'],
  ),
  Screen(
    'run-start-starting',
    open: (tester, mode) async {
      final world = await _selected(
        tester,
        mode,
        before: (world) => world.startPending = Completer<RunStartResult>(),
      );
      await _tap(tester, find.text('Start run'));
      await tester.enterText(find.byKey(const Key('run-work-item')), 'UC-06');
      await _tap(tester, find.byKey(const Key('start-run')), settle: false);
      return world;
    },
    expects: const <Object>['Starting…'],
  ),
  Screen(
    'runs-loading',
    open: (tester, mode) => _runs(
      tester,
      mode,
      (world) => world.observations.listPending = Completer<void>(),
      settles: false,
    ),
    expects: const <Object>[Key('runs-loading')],
  ),
  Screen(
    'runs-empty',
    open: (tester, mode) async {
      final world = await _runs(tester, mode, (_) {});
      await _reveal(tester, find.byKey(const Key('runs-empty')));
      return world;
    },
    expects: const <Object>[
      'No runs yet. Start a workflow run to observe it here.',
    ],
  ),
  Screen(
    'runs-running',
    open: (tester, mode) async {
      final world = await _runs(tester, mode, (world) {
        world
          ..addRun(_run('run-9e4b', 'UC-06 Delivery retries'))
          ..observations.output['run-9e4b-attempt'] = _runOutput;
      });
      await _reveal(tester, find.text('Output'));
      return world;
    },
    expects: const <Object>[
      'UC-06 Delivery retries',
      'warning: 2 tests skipped on this platform',
      Key('run-control-pause'),
    ],
  ),
  Screen(
    'runs-paused',
    open: (tester, mode) async {
      final world = await _runs(tester, mode, (world) {
        world
          ..addRun(
            _run(
              'run-9e4b',
              'UC-06 Delivery retries',
              status: RunStatus.paused,
              step: 2,
              stepStatus: RunStepStatus.pending,
            ),
          )
          ..observations.output['run-9e4b-attempt'] = _runOutput;
      });
      await _reveal(tester, find.byKey(const Key('run-control-resume')));
      return world;
    },
    expects: const <Object>['Controls', Key('run-control-resume')],
  ),
  Screen(
    'runs-retry',
    open: (tester, mode) async {
      final world = await _runs(tester, mode, (world) {
        world
          ..addRun(
            _run(
              'run-9e4b',
              'UC-06 Delivery retries',
              status: RunStatus.failed,
              stepStatus: RunStepStatus.failed,
            ),
          )
          ..controls.evidence = RunRecoveryEvidence(
            runId: 'run-9e4b',
            status: RunStatus.failed,
            updatedAt: DateTime.utc(2026, 12, 20, 17, 42),
            affectedStepPosition: 1,
            affectedAttemptId: 'run-9e4b-attempt',
            hasPreservedContext: false,
          );
      });
      await _tap(tester, find.byKey(const Key('run-control-retry')));
      await _reveal(tester, find.byKey(const Key('close-retry')));
      return world;
    },
    expects: const <Object>[
      'Choose a retry scope',
      Key('retry-scope-restartWorkflow'),
    ],
  ),
  Screen(
    'runs-control-failure',
    open: (tester, mode) async {
      final world = await _runs(tester, mode, (world) {
        world
          ..addRun(_run('run-9e4b', 'UC-06 Delivery retries'))
          ..execution.cancellation = CancellationOutcome.incomplete;
      });
      await _tap(tester, find.byKey(const Key('run-control-cancel')));
      // The run finished meanwhile: pausing it is refused.
      world.controls.statuses['run-9e4b'] = RunStatus.succeeded;
      await _tap(tester, find.byKey(const Key('run-control-pause')));
      await _reveal(tester, find.byKey(const Key('run-control-failure')));
      return world;
    },
    expects: const <Object>[Key('run-control-failure')],
  ),
  Screen(
    'runs-output-degraded',
    open: (tester, mode) async {
      final world = await _runs(tester, mode, (world) {
        world
          ..addRun(_run('run-9e4b', 'UC-06 Delivery retries'))
          ..observations.output['run-9e4b-attempt'] = _runOutput
          ..observations.tailLimit = 3;
      });
      world.summaries.add(
        const RunLogSummary(
          runId: 'run-9e4b',
          attemptId: 'run-9e4b-attempt',
          lastSequence: 5,
          durability: OutputDurability.degraded,
        ),
      );
      await _settle(tester);
      await _reveal(tester, find.byKey(const Key('output-degraded')));
      return world;
    },
    expects: const <Object>[Key('output-degraded'), Key('load-earlier-output')],
  ),
  Screen(
    'runs-finished',
    open: (tester, mode) => _runs(tester, mode, (world) {
      world
        ..addRun(
          _run(
            'run-7f3a',
            'Release notes for 0.2.0',
            status: RunStatus.succeeded,
            step: 2,
            stepStatus: RunStepStatus.succeeded,
          ),
        )
        ..addRun(
          _run(
            'run-6c1e',
            'UC-06 Delivery retries',
            status: RunStatus.failed,
            stepStatus: RunStepStatus.failed,
            at: DateTime.utc(2026, 12, 19, 16, 40),
          ),
        )
        ..addRun(
          _run(
            'run-5b90',
            'Refactor the terminal dock',
            status: RunStatus.canceled,
            step: 0,
            stepStatus: RunStepStatus.interrupted,
            at: DateTime.utc(2026, 12, 18, 9, 12),
          ),
        );
    }),
    expects: const <Object>[
      'Release notes for 0.2.0',
      'UC-06 Delivery retries',
      'Refactor the terminal dock',
    ],
  ),
  Screen(
    'delivery-supervised',
    open: (tester, mode) async {
      final world = await _runs(tester, mode, (world) {
        world
          ..addRun(
            _run(
              'run-7f3a',
              'Release notes for 0.2.0',
              status: RunStatus.deliveryPending,
              step: 2,
              stepStatus: RunStepStatus.succeeded,
            ),
          )
          ..deliveries.records['run-7f3a'] = _delivery(
            'run-7f3a',
            review: DeliveryReviewOutcome.requestedChanges,
            findings: const <String>[
              'CHANGELOG.md: the entry names the wrong version.',
            ],
          );
      });
      await _reveal(tester, find.byKey(const Key('delivery-section')));
      return world;
    },
    expects: const <Object>[
      Key('delivery-pr-url'),
      Key('delivery-review'),
      'Review requested changes',
    ],
  ),
  Screen(
    'delivery-merged',
    open: (tester, mode) async {
      final world = await _runs(tester, mode, (world) {
        world
          ..addRun(
            _run(
              'run-7f3a',
              'Release notes for 0.2.0',
              status: RunStatus.succeeded,
              step: 2,
              stepStatus: RunStepStatus.succeeded,
            ),
          )
          ..deliveries.records['run-7f3a'] = _delivery(
            'run-7f3a',
            review: DeliveryReviewOutcome.approved,
            findings: const <String>[
              'Follow-up: the screenshots in the README predate 0.2.0.',
            ],
            merged: true,
          );
      });
      await _reveal(tester, find.byKey(const Key('delivery-section')));
      return world;
    },
    expects: const <Object>[
      Key('delivery-merge-commit'),
      Key('delivery-guidance'),
      'Autonomous delivery completed.',
    ],
  ),

  // --- The terminal ---------------------------------------------------------
  Screen(
    'terminal-starting',
    open: (tester, mode) => _terminal(tester, mode, const <_Shell>[
      _Shell.starting,
    ], settles: false),
    expects: const <Object>[Key('terminal-starting')],
  ),
  Screen(
    'terminal-running',
    open: (tester, mode) =>
        _terminal(tester, mode, const <_Shell>[_Shell.running]),
    expects: <Object>[find.byType(TerminalView), Key('terminal-session-count')],
  ),
  Screen(
    'terminal-tabs',
    open: (tester, mode) async {
      final world = await _terminal(
        tester,
        mode,
        const <_Shell>[
          _Shell.exited,
          _Shell.rejected,
          _Shell.starting,
          _Shell.running,
        ],
        newTabs: 3,
        settles: false,
      );
      world.terminals.exitThoseThatExit();
      await _frames(tester);
      return world;
    },
    expects: const <Object>['4 terminals', 'Maestro 4'],
  ),
  Screen(
    'terminal-exited',
    open: (tester, mode) async {
      final world = await _terminal(tester, mode, const <_Shell>[
        _Shell.exited,
      ]);
      world.terminals.exitThoseThatExit();
      await _settle(tester);
      return world;
    },
    expects: const <Object>[Key('terminal-exit'), 'exited with code 0'],
  ),
  Screen(
    'terminal-failure',
    open: (tester, mode) =>
        _terminal(tester, mode, const <_Shell>[_Shell.rejected]),
    expects: const <Object>[
      Key('terminal-failure'),
      'The project folder is unavailable.',
    ],
  ),

  // --- Automations ----------------------------------------------------------
  Screen(
    'workflows-empty',
    open: (tester, mode) => _automations(
      tester,
      mode,
      before: (world) => world.workflows.definitions.clear(),
    ),
    expects: const <Object>['No saved workflows.'],
  ),
  Screen(
    'workflows-list',
    open: _automations,
    expects: const <Object>['Release', 'Dependency audit', 'Revision 3'],
  ),
  Screen(
    'workflow-new',
    open: (tester, mode) async {
      final world = await _automations(tester, mode);
      await _tap(tester, find.byTooltip('Create workflow'));
      await _tap(tester, find.text('New reusable workflow'));
      return world;
    },
    expects: const <Object>['Create workflow', 'Work-item approach'],
  ),
  Screen(
    'workflow-steps',
    open: (tester, mode) async {
      final world = await _automations(
        tester,
        mode,
        before: (world) => world.workflows.definitions
          ..removeWhere((workflow) => workflow.id == 'workflow-release')
          ..add(
            _releaseWorkflow(
              steps: const <WorkflowStep>[
                WorkflowStep(
                  id: 'plan',
                  position: 0,
                  kind: WorkflowStepKind.plan,
                  name: 'Plan',
                  cli: 'claude-code',
                  model: 'sonnet',
                ),
                WorkflowStep(
                  id: 'execute',
                  position: 1,
                  kind: WorkflowStepKind.execute,
                  name: 'Execute',
                  cli: 'codex',
                  model: 'gpt-5.4',
                ),
                WorkflowStep(
                  id: 'docs',
                  position: 2,
                  kind: WorkflowStepKind.custom,
                  name: 'Update the documentation',
                  cli: 'claude-code',
                  model: 'opus',
                ),
                WorkflowStep(
                  id: 'review',
                  position: 3,
                  kind: WorkflowStepKind.review,
                  name: 'Review',
                  cli: 'claude-code',
                  model: 'sonnet',
                ),
              ],
            ),
          ),
      );
      await _tap(
        tester,
        find.byKey(const ValueKey('workflow-workflow-release')),
      );
      await _scrollTo(
        tester,
        find.text('Update the documentation'),
        within: find.text('Steps'),
      );
      return world;
    },
    expects: const <Object>['Update the documentation'],
  ),
  Screen(
    'workflow-create-menu',
    open: (tester, mode) async {
      final world = await _automations(tester, mode);
      await _tap(tester, find.byTooltip('Create workflow'));
      return world;
    },
    expects: const <Object>['New reusable workflow', 'New one-off workflow'],
  ),
  Screen(
    'workflow-saved',
    open: (tester, mode) async {
      final world = await _automations(tester, mode);
      await _tap(
        tester,
        find.byKey(const ValueKey('workflow-workflow-release')),
      );
      await _tap(tester, find.widgetWithText(FilledButton, 'Save workflow'));
      await _reveal(tester, find.byKey(const Key('workflow-success-feedback')));
      return world;
    },
    expects: const <Object>[Key('workflow-success-feedback')],
  ),
  Screen(
    'workflow-error',
    open: (tester, mode) async {
      final world = await _automations(tester, mode);
      await _tap(
        tester,
        find.byKey(const ValueKey('workflow-workflow-release')),
      );
      await tester.enterText(find.byKey(const ValueKey('step-name-plan')), '');
      await _tap(tester, find.widgetWithText(FilledButton, 'Save workflow'));
      await _reveal(tester, find.byKey(const Key('workflow-error-feedback')));
      return world;
    },
    expects: const <Object>[
      Key('workflow-error-feedback'),
      'The workflow has invalid required values.',
    ],
  ),

  // --- Health ---------------------------------------------------------------
  Screen(
    'health-loading',
    open: (tester, mode) async {
      final world = await _workbench(
        tester,
        mode,
        before: (world) => world.probes = <FoundationProbe>[_PendingProbe()],
      );
      await _tap(tester, find.text('Health').first, settle: false);
      return world;
    },
    expects: <Object>[find.byType(CircularProgressIndicator)],
  ),
  Screen(
    'health-ready',
    open: (tester, mode) async {
      final world = await _workbench(tester, mode);
      await _tap(tester, find.text('Health').first);
      return world;
    },
    // With its checks all passing the page lists them; "Foundation ready"
    // alone is what it shows with no check at all, which no build has.
    expects: const <Object>['System diagnostics: ready'],
  ),
  Screen(
    'health-warning',
    open: (tester, mode) async {
      final world = await _workbench(
        tester,
        mode,
        before: (world) => world.probes = <FoundationProbe>[
          FakeFoundationProbe.ready('storage'),
          FakeFoundationProbe.degraded(
            'codex',
            'Sign in to Codex with `codex login`, then refresh.',
          ),
        ],
      );
      await _tap(tester, find.text('Health').first);
      return world;
    },
    expects: const <Object>['System diagnostics: degraded'],
  ),
  Screen(
    'health-degraded',
    open: (tester, mode) async {
      final world = await _workbench(
        tester,
        mode,
        before: (world) => world.probes = <FoundationProbe>[
          FakeFoundationProbe.ready('storage'),
          FakeFoundationProbe.ready('git'),
          FakeFoundationProbe.degraded(
            'codex',
            'Sign in to Codex with `codex login`, then refresh.',
          ),
          FakeFoundationProbe.blocked(
            'claude-code',
            'Install Claude Code and put it on PATH.',
          ),
        ],
      );
      await _tap(tester, find.text('Health').first);
      return world;
    },
    expects: const <Object>[
      'Sign in to Codex with `codex login`, then refresh.',
    ],
  ),

  // --- History and updates --------------------------------------------------
  Screen(
    'history-retention',
    open: _tools,
    expects: const <Object>['Retention settings', 'Release notes for 0.2.0'],
  ),
  Screen(
    'history-evidence',
    open: (tester, mode) async {
      final world = await _tools(tester, mode);
      await _tap(tester, find.text('UC-06 Delivery retries'));
      await _reveal(tester, find.text('Immutable run evidence'));
      return world;
    },
    expects: const <Object>['Immutable run evidence', 'Attempts: 2'],
  ),
  Screen(
    'history-empty',
    open: (tester, mode) =>
        _tools(tester, mode, before: (world) => world.seedHistory = false),
    expects: const <Object>['No history matches your filters.'],
  ),
  Screen(
    'updates-available',
    open: (tester, mode) async {
      final world = await _tools(tester, mode);
      await _tap(tester, find.text('Check for updates'));
      await _reveal(tester, find.text('Download and install'));
      return world;
    },
    expects: const <Object>[
      'Version 0.2.0',
      'Decline update',
      'Download and install',
    ],
  ),
  Screen(
    'updates-error',
    open: (tester, mode) async {
      final world = await _tools(
        tester,
        mode,
        before: (world) =>
            world.updateFetch = const FailureResult<SignedManifestPayload>(
              PlatformFailure(
                code: 'update.manifest.unreachable',
                message: 'The release manifest could not be downloaded.',
              ),
            ),
      );
      await _tap(tester, find.text('Check for updates'));
      await _reveal(tester, find.textContaining('Try again later'));
      return world;
    },
    expects: const <Object>[
      'The release manifest could not be downloaded. Try again later.',
    ],
  ),
];

DeliveryRecord _delivery(
  String runId, {
  required DeliveryReviewOutcome review,
  required List<String> findings,
  bool merged = false,
}) => DeliveryRecord(
  runId: runId,
  repository: 'artur-rios/maestro',
  issueNumber: 118,
  branchName: 'feature/$runId',
  headCommit: '4be17c2',
  pullRequestNumber: 121,
  pullRequestUrl: 'https://github.com/artur-rios/maestro/pull/121',
  reviewerIdentity: 'claude-code · sonnet',
  reviewOutcome: review,
  findings: findings,
  mergeCommit: merged ? '9d0e6a1' : null,
  issueClosed: merged,
  branchDeleted: merged,
  failureCode: null,
  remediation: null,
  createdAt: DateTime.utc(2026, 12, 20, 16),
  updatedAt: DateTime.utc(2026, 12, 20, 17, 30),
  completedAt: merged ? DateTime.utc(2026, 12, 20, 17, 30) : null,
);

/// Pumps [screen] in the theme [mode], stored in the preferences as a user
/// stores it.
Future<void> openScreen(
  WidgetTester tester,
  Screen screen,
  ThemeMode mode,
) async {
  final world = await screen.open(tester, mode);
  if (!screen.platformTheme &&
      flutterThemeMode(world.appearance.mode) != mode) {
    throw StateError('The appearance preference $mode did not apply.');
  }
}

/// The expectations of [screen] that the window does not show as it is
/// about to be drawn.
List<String> missingFromWindow(WidgetTester tester, Screen screen) => <String>[
  for (final expected in screen.expects)
    if (!_finder(expected)
        .evaluate()
        .any((element) => isInWindow(tester, element)))
      '$expected',
];

Finder _finder(Object expected) => switch (expected) {
  final String text => find.textContaining(text, findRichText: true),
  final Key key => find.byKey(key),
  final Finder finder => finder,
  _ => throw ArgumentError.value(
    expected,
    'expected',
    'a String, a Key or a Finder',
  ),
};
