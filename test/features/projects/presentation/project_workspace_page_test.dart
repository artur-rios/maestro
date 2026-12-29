import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/app/maestro_window_chrome.dart';
import 'package:maestro/app/workbench_inspector.dart';
import 'package:maestro/app/workbench_inspector_model.dart';
import 'package:maestro/core/errors/result.dart';
import 'package:maestro/core/storage/database/maestro_database.dart'
    hide DeliveryRecord, WorkflowStep;
import 'package:maestro/features/delivery/domain/delivery_record.dart';
import 'package:maestro/features/delivery/presentation/delivery_controller.dart';
import 'package:maestro/features/history/data/drift_history_repository.dart';
import 'package:maestro/features/history/presentation/history_controller.dart';
import 'package:maestro/features/history/presentation/history_panel.dart';
import 'package:maestro/features/projects/application/project_lifecycle_service.dart';
import 'package:maestro/features/projects/application/project_service.dart';
import 'package:maestro/features/projects/domain/project_models.dart';
import 'package:maestro/features/projects/presentation/project_controller.dart';
import 'package:maestro/features/projects/presentation/project_tools_layout.dart';
import 'package:maestro/features/projects/presentation/project_workspace_page.dart';
import 'package:maestro/features/runs/application/control_run.dart';
import 'package:maestro/features/runs/application/observe_runs.dart';
import 'package:maestro/features/runs/application/run_orchestrator.dart';
import 'package:maestro/features/runs/domain/run_control.dart';
import 'package:maestro/features/runs/domain/run_models.dart';
import 'package:maestro/features/runs/domain/run_observation.dart';
import 'package:maestro/features/runs/presentation/active_runs_panel.dart';
import 'package:maestro/features/runs/presentation/run_control_controller.dart';
import 'package:maestro/features/runs/presentation/run_observation_controller.dart';
import 'package:maestro/features/terminal/application/open_project_terminal.dart';
import 'package:maestro/features/terminal/application/terminal_port.dart';
import 'package:maestro/features/terminal/domain/terminal_launch_target.dart';
import 'package:maestro/features/terminal/domain/terminal_models.dart';
import 'package:maestro/features/terminal/presentation/project_terminal_controller.dart';
import 'package:maestro/features/terminal/presentation/project_terminal_drawer_controller.dart';
import 'package:maestro/features/terminal/presentation/workbench_terminal_dock.dart';
import 'package:maestro/features/terminal/presentation/workbench_terminal_manager.dart';
import 'package:maestro/features/workflows/application/workflow_design_service.dart';
import 'package:maestro/features/workflows/domain/workflow_models.dart';
import 'package:maestro/features/workflows/presentation/workflow_controller.dart';
import 'package:maestro/platform/window/desktop_window_port.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

import '../../../../test_support/contrast.dart';

void main() {
  testWidgets(
    'GivenRegistrationDialog_WhenOpened_ThenCompactDesktopDialogKeepsFocus',
    (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      final register = find.bySemanticsLabel('Register project');
      for (
        var press = 0;
        press < 10 && !_primaryFocusIsWithin(tester, register);
        press++
      ) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(_primaryFocusIsWithin(tester, register), isTrue);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      final dialog = find.byKey(const Key('register-project-dialog'));
      expect(dialog, findsOneWidget);
      expect(tester.getSize(dialog).width, lessThanOrEqualTo(440));
      expect(
        tester
            .widget<EditableText>(
              find.descendant(of: dialog, matching: find.byType(EditableText)),
            )
            .focusNode
            .hasFocus,
        isTrue,
      );
      final title = find.descendant(
        of: dialog,
        matching: find.text('Register project'),
      );
      final field = find.descendant(
        of: dialog,
        matching: find.byType(TextField),
      );
      expect(
        tester.getTopLeft(field).dy - tester.getBottomLeft(title).dy,
        closeTo(16, 0.01),
      );
      expect(tester.takeException(), isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_primaryFocusIsWithin(tester, register), isTrue);
    },
  );

  testWidgets(
    'GivenLifecycleDialogs_WhenOpened_ThenTheyStayCompactAndOnlyPermanentDeletionIsDestructive',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Project lifecycle actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to Deleted'));
      await tester.pumpAndSettle();

      final softDialog = find.byKey(const Key('soft-delete-project-dialog'));
      expect(softDialog, findsOneWidget);
      expect(tester.getSize(softDialog).width, lessThanOrEqualTo(440));
      final softAction = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Confirm metadata deletion'),
      );
      expect(
        softAction.style?.backgroundColor?.resolve(<WidgetState>{}),
        isNot(MaestroThemeTokens.of(tester.element(softDialog)).destructive),
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Project lifecycle actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to Deleted'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm metadata deletion'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Permanently delete Demo'));
      await tester.pumpAndSettle();

      final permanentDialog = find.byKey(
        const Key('permanent-delete-project-dialog'),
      );
      expect(permanentDialog, findsOneWidget);
      expect(tester.getSize(permanentDialog).width, lessThanOrEqualTo(440));
      final permanentAction = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Permanently delete metadata'),
      );
      expect(
        permanentAction.style?.backgroundColor?.resolve(<WidgetState>{}),
        MaestroThemeTokens.of(tester.element(permanentDialog)).destructive,
      );
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in <double>[1500, 980, 600]) {
    testWidgets(
      'GivenSelectedWorkbenchAt${width.toInt()}Pixels_WhenRendered_ThenActionsStayInsideTheView',
      (tester) async {
        tester.view.physicalSize = Size(width, 760);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final repository = _Repository()..records.add(_record());

        await tester.pumpWidget(
          _app(
            repository: repository,
            runStartBuilder: (_, _, _) => const Text('Run start content'),
          ),
        );
        await tester.pumpAndSettle();
        if (width == 600) {
          await tester.tap(find.bySemanticsLabel('Show project navigator'));
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Demo').first);
        await tester.pumpAndSettle();
        if (width == 600) {
          Navigator.of(
            tester.element(find.bySemanticsLabel('Show context inspector')),
          ).pop();
          await tester.pumpAndSettle();
        }

        _expectContainedAndHitTestable(tester, find.byTooltip('Project tools'));
        _expectContainedAndHitTestable(tester, find.text('Start run'));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'GivenNarrowWorkbench_WhenDialogsAndDrawersOpen_ThenActionsRemainVisible',
    (tester) async {
      tester.view.physicalSize = const Size(600, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = _Repository()..records.add(_deletedRecord());
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Show project navigator'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Register project'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Choose folder and register'), findsOneWidget);
      _expectContainedAndHitTestable(
        tester,
        find.text('Choose folder and register'),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Permanently delete Demo'));
      await tester.pumpAndSettle();
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Permanently delete metadata'), findsOneWidget);
      _expectContainedAndHitTestable(
        tester,
        find.text('Permanently delete metadata'),
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      Navigator.of(
        tester.element(find.bySemanticsLabel('Show context inspector')),
      ).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Show context inspector'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Context inspector drawer'), findsOneWidget);
      expect(find.text('Project details'), findsOneWidget);
      _expectContainedAndHitTestable(tester, find.text('Project details'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GivenNarrowWorkbench_WhenTabbing_ThenNavigationPrecedesWorkspaceInspectorAndTerminal',
    (tester) async {
      tester.view.physicalSize = const Size(600, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          terminalBuilder: (_, _, _, _, _) => const TextButton(
            key: Key('terminal-focus-action'),
            onPressed: _noop,
            child: Text('Terminal action'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Show project navigator'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      Navigator.of(
        tester.element(find.bySemanticsLabel('Show context inspector')),
      ).pop();
      await tester.pumpAndSettle();

      final landmarks = <Finder>[
        find.widgetWithText(NavigationDestination, 'Tasks'),
        find.byTooltip('Project tools'),
        find.bySemanticsLabel('Show context inspector'),
        find.byKey(const Key('terminal-focus-action')),
      ];
      final visited = <int>[];
      for (
        var press = 0;
        press < 40 && visited.length < landmarks.length;
        press++
      ) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        for (var index = 0; index < landmarks.length; index++) {
          if (!visited.contains(index) &&
              _primaryFocusIsWithin(tester, landmarks[index])) {
            visited.add(index);
          }
        }
      }

      expect(visited, <int>[0, 1, 2, 3]);
    },
  );

  testWidgets(
    'GivenMediumWorkbench_WhenTabbing_ThenNavigatorWorkspaceInspectorAndTerminalFollowVisualRegions',
    (tester) async {
      tester.view.physicalSize = const Size(980, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          terminalBuilder: (_, _, _, _, _) => const TextButton(
            key: Key('terminal-focus-action'),
            onPressed: _noop,
            child: Text('Terminal action'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();

      final landmarks = <Finder>[
        find.bySemanticsLabel('Register project'),
        find.byTooltip('Project tools'),
        find.bySemanticsLabel('Show context inspector'),
        find.byKey(const Key('terminal-focus-action')),
      ];
      final visited = <int>[];
      for (
        var press = 0;
        press < 40 && visited.length < landmarks.length;
        press++
      ) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        for (var index = 0; index < landmarks.length; index++) {
          if (!visited.contains(index) &&
              _primaryFocusIsWithin(tester, landmarks[index])) {
            visited.add(index);
          }
        }
      }

      expect(visited, <int>[0, 1, 2, 3]);
    },
  );

  testWidgets(
    'GivenTerminalDockRequestsWorkbenchFocus_WhenInvoked_ThenStableWorkbenchNodeReceivesPrimaryFocus',
    (tester) async {
      late VoidCallback requestWorkbenchFocus;
      final terminalFocusNode = FocusNode(debugLabel: 'test terminal');
      addTearDown(terminalFocusNode.dispose);
      await tester.pumpWidget(
        _app(
          terminalBuilder: (_, _, _, _, requestFocus) {
            requestWorkbenchFocus = requestFocus;
            return Focus(
              focusNode: terminalFocusNode,
              child: const TextButton(
                key: Key('terminal-focus-action'),
                onPressed: _noop,
                child: Text('Terminal action'),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();
      final focusBefore = tester
          .widget<Focus>(find.byKey(const Key('workbench-focus')))
          .focusNode!;

      terminalFocusNode.requestFocus();
      await tester.pump();
      expect(focusBefore.hasPrimaryFocus, isFalse);

      requestWorkbenchFocus();
      await tester.pump();
      expect(focusBefore.hasPrimaryFocus, isTrue);

      await tester.tap(find.text('Health'));
      await tester.pumpAndSettle();
      final focusAfter = tester
          .widget<Focus>(find.byKey(const Key('workbench-focus')))
          .focusNode!;
      expect(focusAfter, same(focusBefore));
    },
  );

  testWidgets(
    'GivenRunInspector_WhenHistorySelected_ThenProjectHistoryContextReplacesIt',
    (tester) async {
      tester.view.physicalSize = const Size(1500, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          runObservationBuilder: (_, _, _) => const _RunInspectorProbe(),
          historyBuilder: (_, _, _) => const Text('History content'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      expect(find.text('Run details'), findsOneWidget);

      await tester.tap(find.text('Project tools'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History & audit'));
      await tester.pumpAndSettle();

      expect(find.text('Run details'), findsNothing);
      expect(find.bySemanticsLabel('Pane: History & audit'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenRunInspector_WhenStartRunSelected_ThenProjectStartContextReplacesIt',
    (tester) async {
      tester.view.physicalSize = const Size(1500, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          runObservationBuilder: (_, _, _) => const _RunInspectorProbe(),
          runStartBuilder: (_, _, _) => const Text('Run start content'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      expect(find.text('Run details'), findsOneWidget);

      await tester.tap(find.text('Start run'));
      await tester.pumpAndSettle();

      expect(find.text('Run details'), findsNothing);
      expect(find.bySemanticsLabel('Pane: Start run'), findsOneWidget);
    },
  );

  testWidgets('GivenWideWorkbench_WhenShown_ThenThreePanesArePersistent', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1500, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('workbench-navigator')), findsOneWidget);
    expect(find.byKey(const Key('workbench-workspace')), findsOneWidget);
    expect(find.byKey(const Key('workbench-inspector')), findsOneWidget);
    expect(find.byKey(const Key('workbench-status-bar')), findsOneWidget);
    expect(find.text('Project details'), findsOneWidget);
    expect(
      find.text('Select a project to inspect its source and workspace.'),
      findsOneWidget,
    );
    expect(
      tester.getSize(find.byKey(const Key('workbench-navigator'))).width,
      280,
    );
    expect(
      tester.getSize(find.byKey(const Key('workbench-inspector'))).width,
      320,
    );
    expect(
      tester.getSize(find.byKey(const Key('workbench-status-bar'))).height,
      24,
    );
  });

  testWidgets(
    'GivenSelectedProject_WhenWorkbenchShown_ThenStatusBarReportsContext',
    (tester) async {
      final repository = _Repository()..records.add(_record());

      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('workbench-status-bar')), findsOneWidget);
      expect(find.text('Demo'), findsWidgets);
      expect(find.text('Available'), findsWidgets);
      expect(find.text('Ctrl+` Terminal'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenNoSelectedProject_WhenWorkbenchShown_ThenStatusBarReportsTruthfulState',
    (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('No project selected'), findsOneWidget);
      expect(find.text('Ctrl+` Terminal'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenWorkbenchStatus_WhenSemanticsRead_ThenContextIsAnnouncedOnce',
    (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      final semantics = tester.getSemantics(
        find.byKey(const Key('workbench-status-bar')),
      );
      expect(
        semantics.label,
        'Workbench status. No project selected. Ctrl+` Terminal.',
      );
    },
  );

  testWidgets(
    'GivenProjectCatalogUpdating_WhenWorkbenchShown_ThenStatusBarReportsBusyContext',
    (tester) async {
      final catalogGate = Completer<void>();
      final repository = _Repository()..nextListRetained = catalogGate;
      addTearDown(() {
        if (!catalogGate.isCompleted) catalogGate.complete();
      });

      await tester.pumpWidget(_app(repository: repository));
      await tester.pump();

      expect(find.text('Updating...'), findsOneWidget);

      catalogGate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Updating...'), findsNothing);
    },
  );

  testWidgets(
    'GivenMediumWorkbench_WhenInspectorRequested_ThenEndDrawerOpens',
    (tester) async {
      tester.view.physicalSize = const Size(980, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workbench-navigator')), findsOneWidget);
      expect(find.byKey(const Key('workbench-inspector')), findsNothing);

      await tester.tap(find.bySemanticsLabel('Show context inspector'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Context inspector drawer'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenNarrowWorkbench_WhenInspectorRequested_ThenEndDrawerOpens',
    (tester) async {
      tester.view.physicalSize = const Size(500, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('workbench-navigator')), findsNothing);
      expect(find.byKey(const Key('workbench-workspace')), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Show context inspector'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Context inspector drawer'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenSelectedProject_WhenInspectorShown_ThenSourceAndPaneArePublished',
    (tester) async {
      tester.view.physicalSize = const Size(1500, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repository = _Repository()..records.add(_record());
      final validator = _Validator();

      await tester.pumpWidget(
        _app(repository: repository, validator: validator),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Project: Demo'), findsOneWidget);
      expect(find.bySemanticsLabel('Folder: Available'), findsOneWidget);
      expect(find.bySemanticsLabel(r'Path: C:\missing\demo'), findsOneWidget);
      expect(find.bySemanticsLabel('Pane: Project'), findsOneWidget);

      validator.availability = ProjectAvailability.missing;
      final workspaceElement = tester.element(
        find.byKey(const Key('workbench-workspace')),
      );
      await ProviderScope.containerOf(workspaceElement)
          .read(projectControllerProvider.notifier)
          .refreshSelected();
      await tester.pumpAndSettle();
      expect(
        ProviderScope.containerOf(workspaceElement)
            .read(projectControllerProvider)
            .selected
            ?.availability,
        ProjectAvailability.missing,
      );
      expect(find.bySemanticsLabel('Folder: Missing'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenProjectSearch_WhenQueryEntered_ThenOnlyMatchingProjectRowsAreRendered',
    (tester) async {
      final repository = _Repository()
        ..records.addAll(<ProjectRecord>[
          _record(),
          _record(id: 'two', name: 'Second'),
          _deletedRecord(id: 'deleted', name: 'Archived Demo'),
        ]);
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.bySemanticsLabel('Search projects'),
        'second',
      );
      await tester.pump();

      expect(find.text('Second'), findsOneWidget);
      expect(find.text('Demo'), findsNothing);
      expect(find.text('Archived Demo'), findsNothing);
      expect(repository.records, hasLength(3));

      await tester.enterText(
        find.bySemanticsLabel('Search projects'),
        'archived',
      );
      await tester.pump();

      expect(find.text('Second'), findsNothing);
      expect(find.text('Archived Demo'), findsOneWidget);
      expect(repository.records, hasLength(3));
    },
  );

  testWidgets(
    'GivenAuthenticatedWorkspace_WhenWorkflowsSelected_ThenSharedEditorIsShown',
    (tester) async {
      tester.view.physicalSize = const Size(1500, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app(workflowService: _workflowService()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Automations'));
      await tester.pumpAndSettle();
      expect(find.text('Create workflow'), findsOneWidget);
      expect(find.text('Plan'), findsOneWidget);
      await _scrollTo(tester, find.text('Execute'));
      expect(find.text('Execute'), findsOneWidget);
      await _scrollTo(tester, find.text('Review'));
      expect(find.text('Review'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAnEmptyWorkbench_WhenShown_ThenSidebarAndEmptyStateAreVisible',
    (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.text('Tasks'), findsOneWidget);
      expect(find.text('Automations'), findsOneWidget);
      expect(find.text('Health'), findsOneWidget);
      expect(find.byKey(const Key('workbench-sidebar')), findsOneWidget);
      expect(find.byKey(const Key('workbench-empty-state')), findsOneWidget);
      expect(
        find.text('Select a project from the sidebar to begin.'),
        findsOneWidget,
      );
      expect(find.text('Foundation diagnostics'), findsNothing);
      expect(find.bySemanticsLabel('Register project'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenHealthDestination_WhenSelected_ThenFoundationDiagnosticsAreShown',
    (tester) async {
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Health'));
      await tester.pumpAndSettle();

      expect(find.text('Foundation diagnostics'), findsOneWidget);
      expect(find.byKey(const Key('workbench-empty-state')), findsNothing);
    },
  );

  testWidgets(
    'GivenSelectedProject_WhenShown_ThenHistoryOpensOnlyFromProjectTools',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          historyBuilder: (_, _, project) => Text(
            'History content for ${project.name}',
            key: const Key('history-content-probe'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('history-content-probe')), findsNothing);
      expect(find.text('Project lifecycle actions'), findsOneWidget);

      await tester.tap(find.text('Project tools'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History & audit'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('history-content-probe')), findsOneWidget);
      expect(find.text('Project lifecycle actions'), findsNothing);
    },
  );

  testWidgets(
    'GivenProductionHistoryComposition_WhenOpened_ThenUnboundedToolsLayoutDoesNotCrash',
    (tester) async {
      final database = MaestroDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      final repository = _Repository()..records.add(_record());

      await tester.pumpWidget(
        _app(
          repository: repository,
          historyBuilder: (_, _, project) => ProjectToolsLayout(
            children: <Widget>[
              HistoryPanel(
                key: ValueKey<String>('history-${project.id}'),
                createController: () => HistoryController(
                  repository: DriftHistoryRepository(database),
                ),
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Project tools'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History & audit'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('history-section')), findsOneWidget);
    },
  );

  testWidgets(
    'GivenSelectedProject_WhenShown_ThenRunFormIsHiddenUntilStartRunIsSelected',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          runStartBuilder: (_, _, project) => Text(
            'Run workflow for ${project.name}',
            key: const Key('run-workflow'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('run-workflow')), findsNothing);

      await tester.tap(find.text('Start run'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('run-workflow')), findsOneWidget);
    },
  );

  testWidgets(
    'GivenNarrowSelectedProject_WhenShown_ThenProjectActionsUseFullWidthAccessibleTargets',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(500, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          runStartBuilder: (_, _, project) => Text(
            'Run workflow for ${project.name}',
            key: const Key('run-workflow'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      tester.state<ScaffoldState>(find.byType(Scaffold).first).closeDrawer();
      await tester.pumpAndSettle();

      final projectTools = find.byTooltip('Project tools');
      final startRun = find.widgetWithText(FilledButton, 'Start run');
      expect(tester.takeException(), isNull);
      expect(tester.getSize(projectTools).width, 452);
      expect(tester.getSize(startRun).width, 452);
      expect(tester.getSize(projectTools).height, greaterThanOrEqualTo(40));
      expect(tester.getSize(startRun).height, greaterThanOrEqualTo(40));

      await tester.tap(startRun);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('run-workflow')), findsOneWidget);
    },
  );

  testWidgets(
    'GivenWorkbenchBoundaryWidth_WhenProjectSelected_ThenActionsRemainFullWidth',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(700, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          runStartBuilder: (_, _, project) => Text(
            'Run workflow for ${project.name}',
            key: const Key('run-workflow'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      tester.state<ScaffoldState>(find.byType(Scaffold).first).openDrawer();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      tester.state<ScaffoldState>(find.byType(Scaffold).first).closeDrawer();
      await tester.pumpAndSettle();

      final projectTools = find.byTooltip('Project tools');
      final startRun = find.widgetWithText(FilledButton, 'Start run');
      expect(tester.takeException(), isNull);
      expect(tester.getSize(projectTools).width, 652);
      expect(tester.getSize(startRun).width, 652);
      expect(tester.getSize(projectTools).height, greaterThanOrEqualTo(44));
      expect(tester.getSize(startRun).height, greaterThanOrEqualTo(44));
    },
  );

  testWidgets(
    'GivenResponsiveProjectWorkspace_WhenRunContentChanges_ThenPanelsShareCompactDesktopGeometryAndNarrowFullWidth',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1500, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          runStartBuilder: (_, _, _) => const SizedBox(
            key: Key('run-start-geometry-probe'),
            width: double.infinity,
            height: 40,
          ),
          runObservationBuilder: (_, _, _) => const SizedBox(
            key: Key('active-runs-geometry-probe'),
            width: double.infinity,
            height: 40,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();

      final activeRuns = find.byKey(const Key('active-runs-geometry-probe'));
      expect(tester.getSize(activeRuns).width, 640);
      final desktopLeft = tester.getTopLeft(activeRuns).dx;

      tester.view.physicalSize = const Size(500, 900);
      await tester.pumpAndSettle();
      expect(tester.getSize(activeRuns).width, 452);

      tester.view.physicalSize = const Size(1500, 900);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Start run'));
      await tester.pumpAndSettle();

      final startRun = find.byKey(const Key('run-start-geometry-probe'));
      expect(tester.getSize(startRun).width, 640);
      expect(tester.getTopLeft(startRun).dx, desktopLeft);

      tester.view.physicalSize = const Size(500, 900);
      await tester.pumpAndSettle();
      expect(tester.getSize(startRun).width, 452);
    },
  );

  testWidgets(
    'GivenHistoryPane_WhenAnotherProjectIsSelected_ThenProjectPaneIsRestored',
    (tester) async {
      final repository = _Repository()
        ..records.addAll(<ProjectRecord>[
          _record(),
          _record(id: 'two', name: 'Second', folderPath: r'C:\projects\second'),
        ]);
      await tester.pumpWidget(
        _app(
          repository: repository,
          historyBuilder: (_, _, project) => Text(
            'History content for ${project.name}',
            key: const Key('history-content-probe'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Project tools'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History & audit'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Second').first);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('history-content-probe')), findsNothing);
      expect(find.text('Project lifecycle actions'), findsOneWidget);
      expect(find.text(r'C:\projects\second'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenHistoryPane_WhenAnotherProjectIsRegistered_ThenProjectPaneIsRestored',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          picker: const _Picker(r'C:\projects\second'),
          historyBuilder: (_, _, project) => Text(
            'History content for ${project.name}',
            key: const Key('history-content-probe'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Project tools'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History & audit'));
      await tester.pumpAndSettle();

      await _register(tester, 'Second');

      expect(find.byKey(const Key('history-content-probe')), findsNothing);
      expect(find.text('Project lifecycle actions'), findsOneWidget);
      expect(find.text(r'C:\projects\second'), findsOneWidget);
    },
  );

  testWidgets('GivenNoProject_WhenCtrlBackquotePressed_ThenHomeTerminalOpens', (
    tester,
  ) async {
    final probe = _GlobalTerminalProbe();
    await tester.pumpWidget(_app(terminalBuilder: probe.build));
    await tester.pumpAndSettle();

    await _toggleTerminalShortcut(tester);

    expect(probe.buildCallCount, greaterThan(0));
    expect(probe.lastAvailableProject, isNull);
    expect(find.text('Home terminal'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets(
    'GivenOpenAssociatedWorkflow_WhenProjectPermanentlyDeleted_ThenRemountReconcilesBeforeEditSave',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final projects = _Repository()..records.add(_deletedRecord());
      final workflows = _WorkflowRepository()
        ..definitions.add(_workflowDefinition(projectIds: const ['one']))
        ..validProjectIds.add('one');
      final lifecycleStore = _LifecycleStore(projects)
        ..onPermanentDelete = workflows.cascadeProject;
      await tester.pumpWidget(
        _app(
          repository: projects,
          lifecycleStore: lifecycleStore,
          workflowService: _workflowService(workflows),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Automations'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
      await tester.pumpAndSettle();
      await _scrollTo(
        tester,
        find.byKey(const ValueKey('workflow-project-one')),
      );
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey('workflow-project-one')),
            )
            .value,
        isTrue,
      );

      await tester.tap(find.text('Tasks'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Permanently delete Demo'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('source folder and files remain untouched'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Associated workflow links are removed'),
        findsOneWidget,
      );
      await tester.tap(find.text('Permanently delete metadata'));
      await tester.pumpAndSettle();
      expect(lifecycleStore.sourceMutationCalls, 0);

      await tester.tap(find.text('Automations'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('workflow-name-workflow-id-reusable')),
        'Release after deletion',
      );
      final save = find.widgetWithText(FilledButton, 'Save workflow');
      await _scrollTo(tester, save);
      await tester.tap(save.hitTestable());
      await tester.pumpAndSettle();

      expect(workflows.definitions.single.revision, 4);
      expect(workflows.definitions.single.projectIds, isEmpty);
      expect(workflows.definitions.single.name, 'Release after deletion');
      expect(
        find.bySemanticsLabel(RegExp(r'^Workflow success')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenWorkflowEditedWhileProjectCatalogLoads_WhenCatalogBecomesReady_ThenRetainedAssociationsArePreserved',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final catalogGate = Completer<void>();
      final projects = _Repository()
        ..records.addAll([_record(), _deletedRecord(id: 'two')])
        ..nextListRetained = catalogGate;
      final workflows = _WorkflowRepository()
        ..definitions.add(_workflowDefinition(projectIds: const ['one', 'two']))
        ..validProjectIds.addAll(['one', 'two']);
      await tester.pumpWidget(
        _app(
          repository: projects,
          workflowService: _workflowService(workflows),
        ),
      );
      await tester.pump();
      await tester.tap(find.text('Automations'));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
      await tester.pump();
      await tester.enterText(
        find.byKey(const ValueKey('workflow-name-workflow-id-reusable')),
        'Edited while loading',
      );

      catalogGate.complete();
      await tester.pumpAndSettle();
      await _scrollTo(
        tester,
        find.byKey(const ValueKey('workflow-project-one')),
      );
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey('workflow-project-one')),
            )
            .value,
        isTrue,
      );
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey('workflow-project-two')),
            )
            .value,
        isTrue,
      );
      await _scrollTo(tester, find.text('Save workflow'));
      await tester.tap(find.text('Save workflow'));
      await tester.pumpAndSettle();

      expect(workflows.definitions.single.revision, 4);
      expect(workflows.definitions.single.name, 'Edited while loading');
      expect(
        workflows.definitions.single.projectIds,
        unorderedEquals(['one', 'two']),
      );
    },
  );

  testWidgets(
    'GivenReadyEmptyProjectCatalog_WhenWorkflowSaved_ThenAbsentAssociationsAreRemoved',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final workflows = _WorkflowRepository()
        ..definitions.add(_workflowDefinition(projectIds: const ['gone']));
      await tester.pumpWidget(
        _app(workflowService: _workflowService(workflows)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Automations'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('workflow-name-workflow-id-reusable')),
        'Saved against empty catalog',
      );
      await _scrollTo(tester, find.text('Save workflow'));
      await tester.tap(find.text('Save workflow'));
      await tester.pumpAndSettle();

      expect(workflows.definitions.single.revision, 4);
      expect(workflows.definitions.single.projectIds, isEmpty);
    },
  );

  testWidgets(
    'GivenPendingPicker_WhenWorkspaceIsRemoved_ThenCompletionNeverInvokesProjectService',
    (tester) async {
      final repository = _Repository();
      final service = _service(repository: repository);
      final picker = _CompletingPicker();
      await tester.pumpWidget(
        _host(service: service, picker: picker, showWorkspace: true),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Register project'));
      await tester.pumpAndSettle();
      await tester.enterText(find.bySemanticsLabel('Project name'), 'Demo');
      await tester.tap(find.text('Choose folder and register'));
      await tester.pump();

      await tester.pumpWidget(
        _host(service: service, picker: picker, showWorkspace: false),
      );
      picker.complete(r'C:\projects\demo');
      await tester.pumpAndSettle();

      expect(repository.records, isEmpty);
    },
  );

  testWidgets(
    'GivenRegisterPastServiceBoundary_WhenWorkspaceIsRemoved_ThenRecordMayPersistWithoutStaleSelection',
    (tester) async {
      final saveCompletion = Completer<Result<void>>();
      final repository = _Repository()
        ..nextSave = saveCompletion
        ..saveStarted = Completer<void>();
      final service = _service(repository: repository);
      const picker = _Picker(r'C:\projects\demo');
      await tester.pumpWidget(
        _host(service: service, picker: picker, showWorkspace: true),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Register project'));
      await tester.pumpAndSettle();
      await tester.enterText(find.bySemanticsLabel('Project name'), 'Demo');
      await tester.tap(find.text('Choose folder and register'));
      await tester.pump();
      await repository.saveStarted!.future;

      await tester.pumpWidget(
        _host(service: service, picker: picker, showWorkspace: false),
      );
      saveCompletion.complete(const Success<void>(null));
      await tester.pumpAndSettle();
      expect(repository.records, hasLength(1));

      await tester.pumpWidget(
        _host(service: service, picker: picker, showWorkspace: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Foundation diagnostics'), findsNothing);
      expect(find.byKey(const Key('workbench-empty-state')), findsOneWidget);
      expect(find.text(r'C:\projects\demo'), findsNothing);
    },
  );

  testWidgets(
    'GivenPendingSelection_WhenWorkspaceIsRemoved_ThenLateCompletionCannotSelectFreshWorkspace',
    (tester) async {
      final record = _record();
      final repository = _Repository()..records.add(record);
      final service = _service(repository: repository);
      const picker = _Picker(null);
      await tester.pumpWidget(
        _host(service: service, picker: picker, showWorkspace: true),
      );
      await tester.pumpAndSettle();
      final selectionCompletion = Completer<ProjectRecord?>();
      repository.nextFind = selectionCompletion;
      await tester.tap(find.text('Demo'));
      await tester.pump();

      await tester.pumpWidget(
        _host(service: service, picker: picker, showWorkspace: false),
      );
      selectionCompletion.complete(record);
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        _host(service: service, picker: picker, showWorkspace: true),
      );
      await tester.pumpAndSettle();
      expect(find.text('Foundation diagnostics'), findsNothing);
      expect(find.byKey(const Key('workbench-empty-state')), findsOneWidget);
      expect(find.text(record.folderPath), findsNothing);
    },
  );

  testWidgets('GivenValidRegistration_WhenFolderChosen_ThenProjectIsSelected', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(picker: const _Picker(r'C:\my projects\demo')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Register project'));
    await tester.pumpAndSettle();
    await tester.enterText(find.bySemanticsLabel('Project name'), 'Demo');
    await tester.tap(find.text('Choose folder and register'));
    await tester.pumpAndSettle();
    expect(find.text('Demo'), findsWidgets);
    expect(find.text(r'C:\my projects\demo'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Folder-dependent actions enabled'),
      findsOneWidget,
    );
  });

  testWidgets(
    'GivenTasksDestination_WhenCtrlBackquotePressed_ThenGlobalDockOpens',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      final probe = _GlobalTerminalProbe();
      await tester.pumpWidget(
        _app(repository: repository, terminalBuilder: probe.build),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();

      await _toggleTerminalShortcut(tester);

      expect(probe.lastAvailableProject?.name, 'Demo');
      expect(find.text('Global terminal for Demo'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAutomationsDestination_WhenCtrlBackquotePressed_ThenGlobalDockOpens',
    (tester) async {
      final probe = _GlobalTerminalProbe();
      await tester.pumpWidget(
        _app(workflowService: _workflowService(), terminalBuilder: probe.build),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Automations'));
      await tester.pumpAndSettle();

      await _toggleTerminalShortcut(tester);

      expect(find.text('Global terminal'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenHealthDestination_WhenCtrlBackquotePressed_ThenGlobalDockOpens',
    (tester) async {
      final probe = _GlobalTerminalProbe();
      await tester.pumpWidget(_app(terminalBuilder: probe.build));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Health'));
      await tester.pumpAndSettle();

      await _toggleTerminalShortcut(tester);

      expect(find.text('Global terminal'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenUnavailableSelectedProject_WhenCtrlBackquotePressed_ThenHomeTerminalOpens',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      final validator = _Validator()
        ..availability = ProjectAvailability.missing;
      final probe = _GlobalTerminalProbe();
      await tester.pumpWidget(
        _app(
          repository: repository,
          validator: validator,
          terminalBuilder: probe.build,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();

      await _toggleTerminalShortcut(tester);

      expect(probe.buildCallCount, greaterThan(0));
      expect(probe.lastAvailableProject, isNull);
      expect(find.text('Home terminal'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenARealFocusedTerminal_WhenCtrlBackquotePressed_ThenTheDrawerHides',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      final probe = _WorkbenchTerminalProbe();
      await tester.pumpWidget(
        _app(repository: repository, terminalBuilder: probe.build),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      await _toggleTerminalShortcut(tester);
      await tester.pumpAndSettle();
      final terminalView = find.byType(TerminalView);
      expect(terminalView, findsOneWidget);
      await tester.tap(terminalView);
      await tester.pump(const Duration(milliseconds: 301));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      final result = tester.widget<TerminalView>(terminalView).onKeyEvent!(
        tester.binding.focusManager.primaryFocus!,
        const KeyDownEvent(
          physicalKey: PhysicalKeyboardKey.backquote,
          logicalKey: LogicalKeyboardKey.backquote,
          timeStamp: Duration.zero,
        ),
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();

      expect(result, KeyEventResult.handled);
      expect(find.byKey(const Key('terminal-drawer')), findsNothing);
      expect(probe.openRequests, hasLength(1));
      expect(probe.sessions.single.closeCallCount, 0);
    },
  );

  testWidgets(
    'GivenRunningGlobalTerminal_WhenDestinationsChange_ThenSessionStaysVisible',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      final probe = _WorkbenchTerminalProbe();
      await tester.pumpWidget(
        _app(
          repository: repository,
          workflowService: _workflowService(),
          terminalBuilder: probe.build,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      await _toggleTerminalShortcut(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Automations'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('terminal-drawer')), findsOneWidget);
      expect(probe.sessions.single.closeCallCount, 0);

      await tester.tap(find.text('Health'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('terminal-drawer')), findsOneWidget);
      expect(probe.openRequests, hasLength(1));
      expect(probe.sessions.single.closeCallCount, 0);
    },
  );

  for (final (size, windowed, scale, room) in <(Size, bool, double, double)>[
    // The room the editor's form had before the redesign of its page.
    (const Size(800, 600), false, 1, 11),
    (const Size(900, 640), true, 1, 15),
    (const Size(900, 640), true, 1.5, 15),
    (const Size(900, 640), true, 2, 15),
  ]) {
    testWidgets(
      'GivenA${size.width.toInt()}By${size.height.toInt()}WindowAndTextAt${scale}TimesItsSize_WhenAWorkflowIsSavedOverTheTerminal_ThenTheEditorKeepsItsRoomAndNothingOverflows',
      (tester) async {
        _useWindow(tester, size);
        _useTextScale(tester, scale);
        final repository = _Repository()..records.add(_record());
        final workflows = _WorkflowRepository()
          ..definitions.add(_workflowDefinition(projectIds: const []));
        await tester.pumpWidget(
          _app(
            windowed: windowed,
            repository: repository,
            workflowService: _workflowService(workflows),
            terminalBuilder: _WorkbenchTerminalProbe().build,
          ),
        );
        await tester.pumpAndSettle();
        await _toggleTerminalShortcut(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Automations'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final form = find
            .descendant(
              of: find.byKey(const Key('workflow-editor-section')),
              matching: find.byType(ListView),
            )
            .last;
        expect(tester.getSize(form).height, greaterThanOrEqualTo(room));

        await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save workflow'));
        await tester.pumpAndSettle();
        expect(workflows.definitions.single.revision, 4);
        expect(
          find.byKey(const Key('workflow-success-feedback')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  // What a save's message showed over the terminal before the redesign of its
  // page is the least it may show: the first message's line began 16 under the
  // bar, the second's 16 under the end of the first's.
  for (final (size, refused, whole) in <(Size, bool, bool)>[
    (const Size(900, 640), false, false),
    (const Size(900, 663), false, true),
    (const Size(900, 690), false, true),
    (const Size(900, 640), true, false),
    (const Size(900, 685), true, false),
    (const Size(900, 723), true, false),
    (const Size(1280, 720), true, false),
    (const Size(1280, 800), true, true),
  ]) {
    testWidgets(
      'GivenA${size.width.toInt()}By${size.height.toInt()}Window_WhenASaveIs${refused ? 'Refused' : 'Made'}OverTheTerminal_ThenItsMessageShowsAtLeastAsMuchAsBeforeTheRedesign',
      (tester) async {
        _useWindow(tester, size);
        final workflows = _WorkflowRepository()
          ..definitions.add(_workflowDefinition(projectIds: const []));
        await tester.pumpWidget(
          _app(
            windowed: true,
            repository: _Repository()..records.add(_record()),
            workflowService: _workflowService(workflows),
            terminalBuilder: _WorkbenchTerminalProbe().build,
          ),
        );
        await tester.pumpAndSettle();
        await _toggleTerminalShortcut(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Automations'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
        await tester.pumpAndSettle();
        final page = find.byKey(const Key('workflow-editor-section'));
        if (refused) {
          ProviderScope.containerOf(tester.element(page))
              .read(workflowControllerProvider.notifier)
              .setName('');
          await tester.pumpAndSettle();
        }
        await tester.tap(find.text('Save workflow'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final box = find.byKey(
          Key(
            refused ? 'workflow-error-feedback' : 'workflow-success-feedback',
          ),
        );
        final viewport = tester.getRect(
          find
              .ancestor(of: box, matching: find.byType(SingleChildScrollView))
              .first,
        );
        double shown(Finder part) {
          final seen = tester.getRect(part).intersect(viewport);
          return math.max(0, seen.height);
        }

        expect(shown(box), greaterThan(0), reason: 'never a blank strip');
        final room =
            tester.getRect(page).bottom -
            tester
                .getRect(find.widgetWithText(FilledButton, 'Save workflow'))
                .bottom -
            1;
        final first = find.descendant(
          of: box,
          matching: find.textContaining(
            refused ? 'Correct the highlighted fields' : 'Workflow saved.',
          ),
        );
        final firstHeight = tester.getSize(first).height;
        expect(
          shown(first),
          greaterThanOrEqualTo((room - 16).clamp(0, firstHeight)),
          reason: "the first message's text, with $room under the bar",
        );
        if (whole) expect(shown(first), firstHeight);
        if (!refused) return;

        final second = find.text('The workflow has invalid required values.');
        final secondHeight = tester.getSize(second).height;
        expect(
          shown(second),
          greaterThanOrEqualTo(
            (room - 16 - firstHeight - 16).clamp(0, secondHeight),
          ),
          reason: "the second message's text, with $room under the bar",
        );
        if (whole) expect(shown(second), secondHeight);
        if (shown(second) > 0) expect(shown(first), firstHeight);

        // What does not fit is reached by scrolling.
        await tester.ensureVisible(second);
        await tester.pumpAndSettle();
        expect(shown(second), greaterThan(0));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'GivenRunningProjectTerminal_WhenProjectChanges_ThenExistingSessionSurvives',
    (tester) async {
      final repository = _Repository()
        ..records.addAll(<ProjectRecord>[
          _record(folderPath: r'C:\projects\demo'),
          _record(id: 'two', name: 'Second', folderPath: r'C:\projects\second'),
        ]);
      final probe = _WorkbenchTerminalProbe();
      await tester.pumpWidget(
        _app(repository: repository, terminalBuilder: probe.build),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      await _toggleTerminalShortcut(tester);
      await tester.pumpAndSettle();
      final firstSession = probe.sessions.single;

      await tester.tap(find.text('Second').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('terminal-drawer')), findsOneWidget);
      await tester.tap(find.byKey(const Key('new-terminal')));
      await tester.pumpAndSettle();

      expect(probe.createManagerCallCount, 1);
      expect(firstSession.closeCallCount, 0);
      expect(
        probe.openRequests.map((request) => request.workingDirectory),
        <String>[r'C:\projects\demo', r'C:\projects\second'],
      );
    },
  );

  testWidgets(
    'GivenVisibleGlobalTerminal_WhenProjectPaneChanges_ThenSessionStaysVisible',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      final probe = _WorkbenchTerminalProbe();
      await tester.pumpWidget(
        _app(
          repository: repository,
          terminalBuilder: probe.build,
          historyBuilder: (_, _, _) => const Text('History content'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      await _toggleTerminalShortcut(tester);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Project tools'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('History & audit'));
      await tester.pumpAndSettle();

      expect(find.text('History content'), findsOneWidget);
      expect(find.byKey(const Key('terminal-drawer')), findsOneWidget);
      expect(probe.openRequests, hasLength(1));
      expect(probe.sessions.single.closeCallCount, 0);
    },
  );

  testWidgets(
    'GivenRunningGlobalTerminal_WhenWorkspaceDisposes_ThenSessionCloses',
    (tester) async {
      final probe = _WorkbenchTerminalProbe();
      await tester.pumpWidget(_app(terminalBuilder: probe.build));
      await tester.pumpAndSettle();
      await _toggleTerminalShortcut(tester);
      await tester.pumpAndSettle();
      final session = probe.sessions.single;

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(session.closeCallCount, 1);
    },
  );

  testWidgets(
    'GivenGlobalTerminal_WhenBuilt_ThenItIsBottomDockedOutsideProjectScrolling',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _app(
          terminalBuilder: (_, _, _, _, _) => const SizedBox(
            key: Key('terminal-dock-probe'),
            width: double.infinity,
            height: 80,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final mainPane = find.byKey(const Key('workbench-main-pane'));
      final terminal = find.byKey(const Key('terminal-dock-probe'));
      expect(mainPane, findsOneWidget);
      expect(terminal, findsOneWidget);
      expect(
        find.ancestor(of: terminal, matching: find.byType(Scrollable)),
        findsNothing,
      );
      expect(
        tester.getBottomRight(terminal).dy,
        tester.getBottomRight(mainPane).dy,
      );
      expect(tester.getTopLeft(terminal).dx, tester.getTopLeft(mainPane).dx);
      expect(
        tester.getBottomRight(terminal).dx,
        tester.getBottomRight(mainPane).dx,
      );
    },
  );

  testWidgets(
    'GivenUnavailableSelection_WhenShown_ThenRefreshGuidanceAndDisabledActionsAreVisible',
    (tester) async {
      final record = _record();
      final repository = _Repository()..records.add(record);
      final validator = _Validator()
        ..availability = ProjectAvailability.missing;
      await tester.pumpWidget(
        _app(repository: repository, validator: validator),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      expect(find.text('Unavailable'), findsWidgets);
      expect(
        find.bySemanticsLabel('Folder-dependent actions disabled'),
        findsOneWidget,
      );
      expect(find.textContaining('Restore the folder'), findsOneWidget);
      expect(find.bySemanticsLabel('Refresh selected project'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenInvalidFolder_WhenRegistrationFails_ThenSafeAf01GuidanceIsVisible',
    (tester) async {
      final validator = _Validator()
        ..availability = ProjectAvailability.notGitWorkingTree;
      await tester.pumpWidget(
        _app(
          validator: validator,
          picker: const _Picker(r'C:\secret path\token-123'),
        ),
      );
      await tester.pumpAndSettle();
      await _register(tester, 'Demo');

      expect(find.textContaining('not a Git working tree'), findsOneWidget);
      expect(find.textContaining('token-123'), findsNothing);
    },
  );

  testWidgets(
    'GivenDuplicateName_WhenRegistrationFails_ThenAf02GuidanceIsVisible',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(
        _app(
          repository: repository,
          picker: const _Picker(r'C:\projects\another'),
        ),
      );
      await tester.pumpAndSettle();
      await _register(tester, 'demo');

      expect(find.textContaining('already uses this name'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenSelectedProject_WhenLifecycleMenuOpened_ThenAffectedRecordsAndSourcePreservationAreExplained',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Project lifecycle actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to Deleted'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Affected Maestro records'), findsOneWidget);
      expect(find.textContaining('project metadata'), findsWidgets);
      expect(
        find.textContaining('source folder and files will remain untouched'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenMissingSourceProject_WhenSoftDeleted_ThenItMovesToDeletedAndSuccessIsAnnounced',
    (tester) async {
      final repository = _Repository()..records.add(_record());
      final validator = _Validator()
        ..availability = ProjectAvailability.missing;
      await tester.pumpWidget(
        _app(repository: repository, validator: validator),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Project lifecycle actions'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Move to Deleted'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm metadata deletion'));
      await tester.pumpAndSettle();

      expect(find.text('Deleted projects'), findsOneWidget);
      expect(find.bySemanticsLabel('Restore Demo'), findsOneWidget);
      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^Project lifecycle success.*Project metadata moved to Deleted.*Source files were not changed',
          ),
        ),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp(r'C:\\missing\\demo')), findsNothing);
      expect(
        find.textContaining('Source files were not changed'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenDeletedProject_WhenRestored_ThenItReturnsToActiveProjects',
    (tester) async {
      final repository = _Repository()..records.add(_deletedRecord());
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Restore Demo'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Restore Demo'), findsNothing);
      expect(find.text('Demo'), findsWidgets);
      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^Project lifecycle success.*Project metadata restored.*Source files were not accessed',
          ),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenPermanentDeletionDialog_WhenCancelled_ThenDeletedRecordRemains',
    (tester) async {
      final repository = _Repository()..records.add(_deletedRecord());
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Permanently delete Demo'));
      await tester.pumpAndSettle();
      expect(find.textContaining('cannot be undone'), findsOneWidget);
      expect(
        find.textContaining('source folder and files remain untouched'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Associated workflow links are removed'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Restore Demo'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenActiveRuns_WhenPermanentDeletionConfirmed_ThenRunLabelsAreAnnounced',
    (tester) async {
      final repository = _Repository()..records.add(_deletedRecord());
      final activeRuns = _ActiveRuns()
        ..runs = List<ActiveProjectRun>.generate(
          ActiveProjectRuns.maximumVisible + 1,
          (index) => ActiveProjectRun(
            id: 'run-$index',
            label: index == 0
                ? 'Release validation'
                : 'Active run ${index + 1}',
          ),
        );
      await tester.pumpWidget(
        _app(repository: repository, activeRuns: activeRuns),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Permanently delete Demo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Permanently delete metadata'));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(
          RegExp(
            r'^Project lifecycle error.*Active runs still reference this project.*Finish or remove the listed runs.*Release validation.*Additional active runs are not shown',
          ),
        ),
        findsOneWidget,
      );
      expect(find.text('Release validation'), findsOneWidget);
      expect(
        find.text('Additional active runs are not shown.'),
        findsOneWidget,
      );
      final feedback = find.byKey(const Key('project-lifecycle-feedback'));
      expect(feedback, findsOneWidget);
      expect(
        (tester.widget<DecoratedBox>(feedback).decoration as BoxDecoration)
            .border,
        isNotNull,
      );
      expect(find.bySemanticsLabel('Restore Demo'), findsOneWidget);
    },
  );

  for (final size in const <Size>[
    Size(900, 640),
    Size(980, 900),
    Size(1500, 900),
  ]) {
    testWidgets(
      'GivenTheWindowAt${size.width.toInt()}By${size.height.toInt()}_WhenTheWorkbenchIsShown_ThenItsPanesFloatOnTheGround',
      (tester) async {
        _useWindow(tester, size);
        await tester.pumpWidget(_app(windowed: true));
        await tester.pumpAndSettle();
        const gap = BifrostSizes.panelGap;
        final titleBar = tester.getRect(
          find.byKey(const Key('maestro-title-bar')),
        );
        final strip = tester.getRect(
          find.byKey(const Key('workbench-status-bar')),
        );
        final navigator = tester.getRect(
          find.byKey(const Key('workbench-navigator')),
        );
        final workspace = tester.getRect(
          find.byKey(const Key('workbench-workspace')),
        );
        final inspector = find.byKey(const Key('workbench-inspector'));
        final wide = size.width >= 1200;

        expect(gap, 8);
        expect(titleBar, Rect.fromLTWH(0, 0, size.width, 36));
        expect(strip, Rect.fromLTWH(0, size.height - 24, size.width, 24));
        expect(navigator.left, gap);
        expect(navigator.width, 280);
        expect(workspace.left, navigator.right + gap);
        expect(inspector, wide ? findsOneWidget : findsNothing);
        if (wide) {
          final pane = tester.getRect(inspector);
          expect(pane.left, workspace.right + gap);
          expect(pane.width, 320);
          expect(pane.right, size.width - gap);
        } else {
          expect(workspace.right, size.width - gap);
        }
        for (final pane in <Rect>[
          navigator,
          workspace,
          if (wide) tester.getRect(inspector),
        ]) {
          expect(pane.top, titleBar.bottom);
          expect(pane.bottom, strip.top);
        }

        final colors = BifrostColors.of(
          tester.element(find.byKey(const Key('workbench-workspace'))),
        );
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          colors.ground,
        );
        final panes = find.byType(BifrostPanel);
        expect(panes, findsNWidgets(wide ? 3 : 2));
        for (final key in <String>[
          'workbench-sidebar',
          'workbench-workspace',
          if (wide) 'workbench-inspector-surface',
        ]) {
          expect(
            find.ancestor(of: find.byKey(Key(key)), matching: panes),
            findsOneWidget,
            reason: key,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTheMinimumWindowAndTextAt${scale}TimesItsSize_WhenARunGoesAndTheTerminalIsOpen_ThenNothingOverflowsAndTheWorkspaceKeepsItsRoom',
      (tester) async {
        _useWindow(tester, const Size(900, 640));
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final repository = _Repository()..records.add(_record());
        await tester.pumpWidget(
          _app(
            windowed: true,
            repository: repository,
            terminalBuilder: _WorkbenchTerminalProbe().build,
            runStartBuilder: (_, _, _) => const SizedBox(height: 40),
            runObservationBuilder: (_, _, _) => const Column(
              children: <Widget>[
                Text('Build, in progress'),
                LinearProgressIndicator(value: 0.4),
                SizedBox(height: 600),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Demo').first);
        await tester.pumpAndSettle();
        await _toggleTerminalShortcut(tester);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        for (final action in <Finder>[
          find.byTooltip('Show context inspector'),
          find.byTooltip('New terminal'),
          find.byTooltip('Kill active terminal'),
          find.byTooltip('Collapse terminal dock'),
        ]) {
          _expectContainedAndHitTestable(tester, action);
        }
        expect(
          tester.getSize(find.byTooltip('Show context inspector')),
          const Size.square(36),
        );
        expect(
          tester.getSize(find.byKey(const Key('workbench-status-bar'))).height,
          24,
        );

        // What the released app gave the workspace: the window less the
        // title bar (36), the toolbar and its line (37) and the status strip
        // (24). The project's page had that less the terminal (300) and
        // 24 px of padding above and below.
        expect(
          tester.getSize(find.byKey(const Key('workbench-main-pane'))).height,
          greaterThanOrEqualTo(640 - 36 - 37 - 24),
        );
        final page = tester.widget<ListView>(_workspacePage());
        final room =
            tester.getSize(_workspacePage()).height -
            page.padding!.resolve(TextDirection.ltr).vertical;
        expect(room, greaterThanOrEqualTo(640 - 36 - 37 - 300 - 24 - 48));
      },
    );
  }

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTheMinimumWindowAndTextAt${scale}TimesItsSize_WhenARealRunIsReadBesideTheTerminal_ThenAllOfItIsReachedWithoutAnOverflow',
      (tester) async {
        _useWindow(tester, const Size(900, 640));
        _useTextScale(tester, scale);
        await tester.pumpWidget(
          _app(
            windowed: true,
            repository: _Repository()..records.add(_record()),
            terminalBuilder: _WorkbenchTerminalProbe().build,
            runObservationBuilder: (_, _, _) => _runningRun(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Demo').first);
        await tester.pumpAndSettle();
        await _toggleTerminalShortcut(tester);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final page = _workspacePage();
        expect(
          tester.getSize(page).height -
              tester.widget<ListView>(page).padding!.vertical,
          greaterThanOrEqualTo(640 - 36 - 37 - 300 - 24 - 48),
        );
        final position = tester
            .state<ScrollableState>(
              find
                  .descendant(of: page, matching: find.byType(Scrollable))
                  .first,
            )
            .position;
        // An overflow is reported when it is painted: every part of the page
        // is brought into view once.
        while (position.pixels < position.maxScrollExtent) {
          position.jumpTo(
            math.min(position.pixels + 80, position.maxScrollExtent),
          );
          await tester.pump();
          expect(tester.takeException(), isNull, reason: '${position.pixels}');
        }
        for (final part in <Finder>[
          find.byKey(const Key('refresh-runs')),
          find.byKey(const Key('run-row-run-1')),
          find.byKey(const Key('run-control-pause')),
          find.byKey(const Key('run-control-cancel')),
          find.byKey(const Key('delivery-status')),
          find.byKey(const Key('run-step-step-1')),
        ]) {
          await tester.ensureVisible(part);
          await tester.pumpAndSettle();
          _expectContainedAndHitTestable(tester, part);
        }
        for (final action in <Finder>[
          find.byTooltip('Show context inspector'),
          find.byTooltip('New terminal'),
          find.byTooltip('Kill active terminal'),
          find.byTooltip('Collapse terminal dock'),
        ]) {
          _expectContainedAndHitTestable(tester, action);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'GivenTheMinimumWindow_WhenARunsOutputIsRead_ThenTheRunsRowIsStillInView',
    (tester) async {
      _useWindow(tester, const Size(900, 640));
      await tester.pumpWidget(
        _app(
          windowed: true,
          repository: _Repository()..records.add(_record()),
          runObservationBuilder: (_, _, _) => _runningRun(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Output'));
      await tester.pumpAndSettle();

      // The test font's letters are twice as wide as the application's: what
      // is one line there wraps here, and is taken off.
      double wrapped(Iterable<Finder> line, double height) {
        final box = line
            .map(tester.getRect)
            .reduce((a, b) => a.expandToInclude(b));
        return math.max(0, box.height - height);
      }

      final extra =
          wrapped(<Finder>[
            for (final action in RunControlAction.values)
              find.byKey(Key('run-control-${action.name}')),
            find.text('Controls'),
          ], BifrostSizes.control) +
          wrapped(<Finder>[find.byKey(const Key('delivery-status'))], 22);
      final page = tester.getRect(_workspacePage());
      final row = tester.getRect(find.byKey(const Key('run-row-run-1')));
      final output = tester.getRect(find.byKey(const Key('run-output-run-1')));
      expect(output.bottom, lessThanOrEqualTo(page.bottom));
      expect(row.top + extra, greaterThanOrEqualTo(page.top));
    },
  );

  for (final (chosen, system) in const <(ThemeMode, Brightness)>[
    (ThemeMode.dark, Brightness.light),
    (ThemeMode.light, Brightness.dark),
  ]) {
    testWidgets(
      'GivenThe${chosen.name}ThemeChosenOnA${system.name}System_WhenTheWorkbenchIsUsed_ThenEverySurfaceFollowsTheChoice',
      (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = system;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        _useWindow(tester, const Size(1500, 900));
        final colors = maestroTheme(
          chosen == ThemeMode.dark ? Brightness.dark : Brightness.light,
        ).extension<BifrostColors>()!;
        final repository = _Repository()..records.add(_record());
        await tester.pumpWidget(
          _app(themeMode: chosen, windowed: true, repository: repository),
        );
        await tester.pumpAndSettle();

        // The window at 1500: the ground and the three panes.
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          colors.ground,
        );
        expect(
          _colourOf(tester, const Key('maestro-title-bar')),
          colors.ground,
        );
        for (final key in <String>[
          'workbench-sidebar',
          'workbench-workspace',
          'workbench-inspector-surface',
        ]) {
          expect(
            tester.widget<Material>(find.byKey(Key(key))).color,
            colors.background,
            reason: key,
          );
        }

        // A menu and the snack bar.
        final theme = Theme.of(
          tester.element(find.byKey(const Key('workbench-workspace'))),
        );
        await tester.tap(find.text('Demo').first);
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel('Project lifecycle actions'));
        await tester.pumpAndSettle();
        final menu = find.ancestor(
          of: find.text('Move to Deleted'),
          matching: find.byType(Material),
        );
        expect(
          tester
              .widgetList<Material>(menu)
              .where((material) => material.type == MaterialType.card)
              .map((material) => material.color),
          contains(theme.popupMenuTheme.color),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        ScaffoldMessenger.of(
          tester.element(find.byKey(const Key('workbench-workspace'))),
        ).showSnackBar(const SnackBar(content: Text('A notice')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<Material>(
                find
                    .ancestor(
                      of: find.text('A notice'),
                      matching: find.byType(Material),
                    )
                    .first,
              )
              .color,
          colors.inverse,
        );

        // The two drawers, each in the window that has it.
        tester.view.physicalSize = const Size(600, 900);
        await tester.pumpAndSettle();
        for (final (opener, key) in <(String, Finder)>[
          (
            'Show project navigator',
            find.byKey(const Key('workbench-sidebar')),
          ),
          (
            'Show context inspector',
            find.bySemanticsLabel('Context inspector drawer'),
          ),
        ]) {
          await tester.tap(find.bySemanticsLabel(opener));
          await tester.pumpAndSettle();
          final drawer = find.byType(Drawer);
          expect(key, findsOneWidget, reason: opener);
          expect(
            tester
                .widgetList<Material>(
                  find.descendant(of: drawer, matching: find.byType(Material)),
                )
                .where((material) => material.type == MaterialType.canvas)
                .map((material) => material.color)
                .toSet(),
            {colors.background},
            reason: opener,
          );
          tester.state<ScaffoldState>(find.byType(Scaffold))
            ..closeDrawer()
            ..closeEndDrawer();
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'GivenARunningTerminalAndTheInspectorsDrawerOpen_WhenTheWindowIsDraggedAcrossItsSteps_ThenTheSessionIsKept',
    (tester) async {
      _useWindow(tester, const Size(1500, 900));
      final probe = _WorkbenchTerminalProbe();
      await tester.pumpWidget(
        _app(windowed: true, terminalBuilder: probe.build),
      );
      await tester.pumpAndSettle();
      await _toggleTerminalShortcut(tester);
      await tester.pumpAndSettle();
      final dock = tester.state(find.byType(WorkbenchTerminalDock));
      expect(find.byType(TerminalView), findsOneWidget);

      tester.view.physicalSize = const Size(980, 900);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Show context inspector'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Context inspector drawer'), findsOneWidget);
      for (final width in <double>[1500, 980, 700, 980, 1500]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpAndSettle();

        expect(
          tester.state(find.byType(WorkbenchTerminalDock)),
          same(dock),
          reason: 'at $width',
        );
        expect(find.byType(TerminalView), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'at $width');
      }
      expect(probe.createManagerCallCount, 1);
      expect(probe.openRequests, hasLength(1));
      expect(probe.sessions.single.closeCallCount, 0);

      await _toggleTerminalShortcut(tester);
      await tester.pumpAndSettle();
      expect(find.byType(TerminalView), findsNothing);
      await _toggleTerminalShortcut(tester);
      await tester.pumpAndSettle();
      expect(find.byType(TerminalView), findsOneWidget);
      expect(probe.openRequests, hasLength(1));
    },
  );

  for (final width in <double>[980, 1500]) {
    testWidgets(
      'GivenTheWindowAt${width.toInt()}Pixels_WhenTabbingFromTheTitleBar_ThenTheRegionsFollowInOrder',
      (tester) async {
        _useWindow(tester, Size(width, 900));
        final repository = _Repository()..records.add(_record());
        await tester.pumpWidget(
          _app(
            windowed: true,
            repository: repository,
            terminalBuilder: (_, _, _, _, _) => const TextButton(
              key: Key('terminal-focus-action'),
              onPressed: _noop,
              child: Text('Terminal action'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Demo').first);
        await tester.pumpAndSettle();

        final landmarks = <Finder>[
          find.byTooltip('Close Maestro'),
          find.bySemanticsLabel('Register project'),
          find.byTooltip('Project tools'),
          if (width < 1200) find.bySemanticsLabel('Show context inspector'),
          find.byKey(const Key('terminal-focus-action')),
        ];
        Focus.of(
          tester.element(
            find.descendant(
              of: find.widgetWithIcon(IconButton, Icons.minimize),
              matching: find.byIcon(Icons.minimize),
            ),
          ),
        ).requestFocus();
        await tester.pump();
        final visited = <int>[];
        for (
          var press = 0;
          press < 40 && visited.length < landmarks.length;
          press++
        ) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pump();
          for (var index = 0; index < landmarks.length; index++) {
            if (!visited.contains(index) &&
                _primaryFocusIsWithin(tester, landmarks[index])) {
              visited.add(index);
            }
          }
        }

        expect(visited, [for (var i = 0; i < landmarks.length; i++) i]);
      },
    );
  }

  testWidgets(
    'GivenTheNavigator_WhenItsRowsAreShown_ThenTheyKeepTheirCompactHeight',
    (tester) async {
      _useWindow(tester, const Size(900, 640));
      final repository = _Repository()..records.add(_record());
      final validator = _Validator();
      await tester.pumpWidget(
        _app(repository: repository, validator: validator),
      );
      await tester.pumpAndSettle();
      final sidebar = find.byKey(const Key('workbench-sidebar'));
      double rowOf(String title) => tester
          .getSize(
            find.descendant(
              of: sidebar,
              matching: find.widgetWithText(ListTile, title),
            ),
          )
          .height;

      for (final title in <String>['Tasks', 'Automations', 'Health', 'Demo']) {
        expect(rowOf(title), 36, reason: title);
      }

      validator.availability = ProjectAvailability.missing;
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: sidebar, matching: find.text('Unavailable')),
        findsOneWidget,
      );
      expect(rowOf('Demo'), 44, reason: 'the released app\'s two-line row');
    },
  );

  testWidgets(
    'GivenTheMinimumWindow_WhenASnackBarIsShown_ThenTheStatusStripStaysInView',
    (tester) async {
      _useWindow(tester, const Size(900, 640));
      await tester.pumpWidget(_app(windowed: true));
      await tester.pumpAndSettle();

      ScaffoldMessenger.of(
        tester.element(find.byKey(const Key('workbench-workspace'))),
      ).showSnackBar(const SnackBar(content: Text('A notice')));
      await tester.pumpAndSettle();

      final strip = tester.getRect(
        find.byKey(const Key('workbench-status-bar')),
      );
      final notice = tester.getRect(
        find
            .ancestor(
              of: find.text('A notice'),
              matching: find.byType(Material),
            )
            .first,
      );
      expect(notice.bottom, lessThanOrEqualTo(strip.top));
    },
  );

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenAListLongEnoughToScrollAndTextAt${scale}TimesItsSize_WhenItIsScrolled_ThenRowsOfAKindKeepOneHeightAndTheSearchStaysInView',
      (tester) async {
        _useWindow(tester, const Size(900, 640));
        _useTextScale(tester, scale);
        final validator = _Validator()..missingFolders.add('/projects/9');
        final repository = _Repository()
          ..records.addAll(<ProjectRecord>[
            for (var i = 0; i < 20; i++)
              _record(id: 'p$i', name: 'App $i', folderPath: '/projects/$i'),
            for (var i = 0; i < 3; i++)
              _deletedRecord(id: 'd$i', name: 'Old $i'),
          ]);
        await tester.pumpWidget(
          _app(windowed: true, repository: repository, validator: validator),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        final sidebar = find.byKey(const Key('workbench-sidebar'));
        Finder row(String title) => find.descendant(
          of: sidebar,
          matching: find.widgetWithText(ListTile, title, skipOffstage: false),
          skipOffstage: false,
        );
        final pinned = <Finder>[
          find.byKey(const Key('project-search')),
          find.bySemanticsLabel('Register project'),
        ];
        final places = [for (final finder in pinned) tester.getRect(finder)];
        final list = find.descendant(
          of: sidebar,
          matching: find.byType(ListView),
        );
        final active = <double>{};
        final deleted = <double>{};
        double? unavailable;
        void measure() {
          for (var i = 0; i < 20; i++) {
            if (row('App $i').evaluate().isEmpty) continue;
            final height = tester.getSize(row('App $i')).height;
            i == 9 ? unavailable = height : active.add(height);
          }
          for (var i = 0; i < 3; i++) {
            if (row('Old $i').evaluate().isEmpty) continue;
            deleted.add(tester.getSize(row('Old $i')).height);
          }
        }

        measure();
        final position = tester
            .state<ScrollableState>(
              find
                  .descendant(of: list, matching: find.byType(Scrollable))
                  .first,
            )
            .position;
        expect(position.maxScrollExtent, greaterThan(0));
        while (position.pixels < position.maxScrollExtent) {
          await tester.drag(list, const Offset(0, -150));
          await tester.pumpAndSettle();
          measure();
        }

        expect(active, hasLength(1));
        expect(deleted, hasLength(1));
        if (scale == 1) {
          expect(active.single, 36);
          // The released app's row of two lines.
          expect(unavailable, 44);
        }
        // Not 44: the test font's letters are as wide as they are high, and
        // set the line under a deleted project's name on more lines than the
        // application's font does. The row is as high as its words, though,
        // and not as its two buttons.
        final words = find.descendant(
          of: row('Old 2'),
          matching: find.byType(Text),
        );
        expect(words, findsNWidgets(2));
        expect(
          deleted.single,
          closeTo(
            tester.getSize(words.at(0)).height +
                tester.getSize(words.at(1)).height +
                2 * BifrostSpace.s4,
            1,
          ),
        );
        for (final (index, finder) in pinned.indexed) {
          expect(tester.getRect(finder), places[index]);
          _expectContainedAndHitTestable(tester, finder);
        }
        final last = row('Old 2');
        expect(
          tester.getRect(last).bottom,
          lessThanOrEqualTo(tester.getRect(list).bottom),
        );
        for (final action in <String>[
          'Restore Old 2',
          'Permanently delete Old 2',
        ]) {
          _expectContainedAndHitTestable(tester, find.byTooltip(action));
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'GivenTheNavigator_WhenShown_ThenItsHeadingsAreHeavierThanItsRows',
    (tester) async {
      _useWindow(tester, const Size(900, 640));
      final repository = _Repository()
        ..records.addAll(<ProjectRecord>[
          _record(),
          _deletedRecord(id: 'two', name: 'Old'),
        ]);
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();
      int weightOf(String text) => _styleOf(
        tester,
        find.descendant(
          of: find.byKey(const Key('workbench-sidebar')),
          matching: find.text(text),
        ),
      ).fontWeight!.value;

      final headings = <int>{
        weightOf('PROJECTS'),
        weightOf('Deleted projects'),
      };
      expect(headings, hasLength(1), reason: 'the two headings look alike');
      for (final row in <String>['Tasks', 'Health', 'Demo', 'Old']) {
        expect(weightOf(row), lessThan(headings.single), reason: row);
      }
    },
  );

  testWidgets(
    'GivenASelectedProject_WhenItsRowIsShown_ThenOnlyItIsSelectedToAScreenReader',
    (tester) async {
      final repository = _Repository()
        ..records.addAll(<ProjectRecord>[
          _record(),
          _record(id: 'two', name: 'Other', folderPath: '/projects/other'),
        ]);
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      Tristate selected(String title) => tester
          .getSemantics(
            find.descendant(
              of: find.byKey(const Key('workbench-sidebar')),
              matching: find.widgetWithText(ListTile, title),
            ),
          )
          .flagsCollection
          .isSelected;

      expect(selected('Demo'), Tristate.isTrue);
      expect(selected('Other'), isNot(Tristate.isTrue));
      expect(selected('Tasks'), Tristate.isTrue);
      expect(selected('Health'), isNot(Tristate.isTrue));
    },
  );

  testWidgets('GivenTheProjectSearch_WhenShown_ThenItsLookIsTheThemes', (
    tester,
  ) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    final search = find.byKey(const Key('project-search'));
    final field = tester.widget<TextField>(search);
    final decoration = field.decoration!;

    expect(field.style, isNull);
    expect(decoration.isDense, isNull);
    expect(decoration.border, isNull);
    expect(decoration.contentPadding, isNull);
    expect((decoration.prefixIcon! as Icon).size, isNull);
    expect(tester.getSize(search).height, BifrostSizes.control);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenThe${brightness.name}Theme_WhenAProjectsMenusAreShown_ThenTheirButtonsHaveAnEdgeAndAControlsHeight',
      (tester) async {
        _useWindow(tester, const Size(900, 640));
        final repository = _Repository()..records.add(_record());
        await tester.pumpWidget(
          _app(
            repository: repository,
            themeMode: brightness == Brightness.dark
                ? ThemeMode.dark
                : ThemeMode.light,
            runStartBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Demo').first);
        await tester.pumpAndSettle();
        final surface = BifrostColors.of(
          tester.element(find.byKey(const Key('workbench-workspace'))),
        ).background;

        for (final tooltip in <String>[
          'Project tools',
          'Project lifecycle actions',
        ]) {
          final menu = find.byTooltip(tooltip);
          expect(tester.getSize(menu).height, BifrostSizes.control);
          final edge = _edgeOf(tester, menu);
          expect(
            contrastRatio(edge.color, surface),
            greaterThanOrEqualTo(iconContrast),
            reason: tooltip,
          );
        }
        // A button's box takes in its tap target, which a menu's has none of.
        expect(
          tester.getCenter(find.byTooltip('Project tools')).dy,
          tester.getCenter(find.widgetWithText(FilledButton, 'Start run')).dy,
        );
      },
    );
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenThe${brightness.name}Theme_WhenAProjectsMenuHasTheKeyboardFocus_ThenItsIconAndWordsShowOnTheFocus',
      (tester) async {
        _useWindow(tester, const Size(900, 640));
        final strategy = FocusManager.instance.highlightStrategy;
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        addTearDown(() => FocusManager.instance.highlightStrategy = strategy);
        final repository = _Repository()..records.add(_record());
        await tester.pumpWidget(
          _app(
            repository: repository,
            themeMode: brightness == Brightness.dark
                ? ThemeMode.dark
                : ThemeMode.light,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Demo').first);
        await tester.pumpAndSettle();

        for (final (label, icon) in _projectMenus) {
          final menu = find.byTooltip(label);
          final words = find.descendant(of: menu, matching: find.text(label));
          Focus.of(tester.element(words)).requestFocus();
          await tester.pumpAndSettle();
          expect(_primaryFocusIsWithin(tester, menu), isTrue);
          final theme = Theme.of(tester.element(menu));
          expect(
            Material.of(tester.element(words)),
            paints..rrect(color: theme.focusColor),
            reason: 'the focus is drawn under $label',
          );
          final focused = Color.alphaBlend(
            theme.focusColor,
            BifrostColors.of(tester.element(menu)).background,
          );
          final glyph = find.descendant(of: menu, matching: find.byIcon(icon));
          expect(
            contrastRatio(_styleOf(tester, glyph).color!, focused),
            greaterThanOrEqualTo(iconContrast),
            reason: "$label's icon",
          );
          expect(
            contrastRatio(_styleOf(tester, words).color!, focused),
            greaterThanOrEqualTo(textContrast),
            reason: label,
          );
        }
      },
    );
  }

  testWidgets(
    'GivenAProjectBeingLoaded_WhenItsMenusAreDisabled_ThenTheyAreDimmedAsAnOutlinedButtonIs',
    (tester) async {
      _useWindow(tester, const Size(900, 640));
      final repository = _Repository()
        ..records.addAll(<ProjectRecord>[
          _record(),
          _record(id: 'two', name: 'Other', folderPath: '/projects/other'),
        ]);
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      void expectLook(Set<WidgetState> states) {
        for (final (label, icon) in _projectMenus) {
          final menu = find.byTooltip(label);
          final style = OutlinedButtonTheme.of(tester.element(menu)).style!;
          final foreground = style.foregroundColor!.resolve(states);
          expect(
            _styleOf(
              tester,
              find.descendant(of: menu, matching: find.byIcon(icon)),
            ).color,
            foreground,
            reason: "$label's icon, $states",
          );
          expect(
            _styleOf(
              tester,
              find.descendant(of: menu, matching: find.text(label)),
            ).color,
            foreground,
            reason: '$label, $states',
          );
          expect(
            _edgeOf(tester, menu),
            style.side!.resolve(states),
            reason: "$label's edge, $states",
          );
        }
      }

      expectLook(const <WidgetState>{});
      final pending = Completer<ProjectRecord?>();
      repository.nextFind = pending;
      await tester.tap(find.text('Other').first);
      await tester.pump();
      expect(find.text('Updating...'), findsOneWidget);
      expectLook(const <WidgetState>{WidgetState.disabled});

      pending.complete(repository.records.last);
      await tester.pumpAndSettle();
      expectLook(const <WidgetState>{});
    },
  );

  testWidgets(
    'GivenAnUnavailableProject_WhenAMessageIsShownUnderRefresh_ThenTheIconsLineUpAndTheGapIsSingle',
    (tester) async {
      _useWindow(tester, const Size(1500, 900));
      final repository = _Repository()
        ..records.addAll(<ProjectRecord>[
          _record(),
          _deletedRecord(id: 'two', name: 'Old'),
        ]);
      await tester.pumpWidget(
        _app(
          repository: repository,
          validator: _Validator()..availability = ProjectAvailability.missing,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Demo').first);
      await tester.pumpAndSettle();
      final folder = tester
          .widget<WorkbenchInspector>(find.byType(WorkbenchInspector))
          .snapshot
          .sections
          .single
          .fields
          .singleWhere((field) => field.label == 'Folder');
      expect(
        folder.status,
        WorkbenchInspectorStatus.warning,
        reason: 'as the row and the page say it',
      );

      final refresh = find.widgetWithText(OutlinedButton, 'Refresh');
      final icons = <double>{
        for (final (label, icon) in _projectMenus)
          tester
              .getRect(
                find.descendant(
                  of: find.byTooltip(label),
                  matching: find.byIcon(icon),
                ),
              )
              .left,
        tester
            .getRect(
              find.descendant(
                of: refresh,
                matching: find.byIcon(Icons.refresh),
              ),
            )
            .left,
      };
      expect(icons, hasLength(1));

      await tester.tap(find.bySemanticsLabel('Restore Old'));
      await tester.pumpAndSettle();
      final button = find
          .descendant(of: refresh, matching: find.byType(Material))
          .first;
      final slack =
          (tester.getSize(refresh).height - tester.getSize(button).height) / 2;
      expect(
        tester
                .getRect(find.byKey(const Key('project-lifecycle-feedback')))
                .top -
            tester.getRect(button).bottom -
            slack,
        BifrostSpace.s16,
      );
    },
  );

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenAnUnavailableProjectAndTextAt${scale}TimesItsSize_WhenItsPageIsShown_ThenItsStateIsAMessageAndRefreshIsReached',
      (tester) async {
        _useWindow(tester, const Size(900, 640));
        _useTextScale(tester, scale);
        final repository = _Repository()
          ..records.add(
            _record(
              name: 'Customer onboarding portal with regional integrations',
              folderPath: '/projects/${'a-long-folder-name/' * 6}portal',
            ),
          );
        await tester.pumpWidget(
          _app(
            windowed: true,
            repository: repository,
            validator: _Validator()..availability = ProjectAvailability.missing,
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Customer onboarding').first);
        await tester.pumpAndSettle();

        final page = _workspacePage();
        final path = tester.widget<SelectableText>(
          find.descendant(of: page, matching: find.byType(SelectableText)),
        );
        expect(path.style?.fontFamily, BifrostTextStyles.mono.fontFamily);
        final message = find.descendant(
          of: page,
          matching: find.byType(MaestroFeedback),
        );
        Future<void> reveal(Finder finder) => tester.scrollUntilVisible(
          finder,
          80,
          scrollable: find
              .descendant(of: page, matching: find.byType(Scrollable))
              .first,
        );
        await reveal(message);
        expect(message, findsOneWidget);
        expect(
          tester.widget<MaestroFeedback>(message).tone,
          BifrostTone.warning,
        );
        expect(
          find.descendant(of: message, matching: find.text('Unavailable')),
          findsOneWidget,
        );
        await reveal(find.text('Refresh'));
        await tester.pumpAndSettle();
        _expectContainedAndHitTestable(tester, find.text('Refresh'));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'GivenALifecycleChange_WhenItSucceedsOrFails_ThenItsMessageHasItsTonesIconInsideAnEvenEdge',
    (tester) async {
      final repository = _Repository()..records.add(_deletedRecord());
      final activeRuns = _ActiveRuns()
        ..runs = const <ActiveProjectRun>[
          ActiveProjectRun(id: 'run-1', label: 'Release validation'),
        ];
      await tester.pumpWidget(
        _app(repository: repository, activeRuns: activeRuns),
      );
      await tester.pumpAndSettle();
      final feedback = find.byKey(const Key('project-lifecycle-feedback'));
      void expectTone(BifrostTone tone) {
        final message = find.descendant(
          of: feedback,
          matching: find.byType(MaestroFeedback),
        );
        expect(message, findsOneWidget);
        expect(tester.widget<MaestroFeedback>(message).tone, tone);
        final border =
            (tester.widget<DecoratedBox>(feedback).decoration as BoxDecoration)
                .border!;
        expect(border.isUniform, isTrue);
        expect(
          border.top.color,
          tone.colorIn(BifrostColors.of(tester.element(feedback))),
        );
      }

      await tester.tap(find.bySemanticsLabel('Permanently delete Demo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Permanently delete metadata'));
      await tester.pumpAndSettle();
      expectTone(BifrostTone.error);

      await tester.tap(find.bySemanticsLabel('Restore Demo'));
      await tester.pumpAndSettle();
      expectTone(BifrostTone.success);
    },
  );

  testWidgets(
    'GivenARefusedRegistration_WhenItsMessageIsShown_ThenItHasTheErrorsIconInALifecycleErrorsBox',
    (tester) async {
      await tester.pumpWidget(_app(picker: const _Picker(r'C:\valid')));
      await tester.pumpAndSettle();
      await _register(tester, '  ');

      final box = find.byKey(const Key('project-error-feedback'));
      expect(box, findsOneWidget);
      expect(tester.widget(box), isA<DecoratedBox>());
      final colors = BifrostColors.of(tester.element(box));
      final decoration =
          tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
      expect(
        decoration.color,
        Theme.of(tester.element(box)).colorScheme.errorContainer,
      );
      expect(decoration.border, Border.all(color: colors.error));
      final message = find.descendant(
        of: box,
        matching: find.byType(MaestroFeedback),
      );
      expect(tester.widget<MaestroFeedback>(message).tone, BifrostTone.error);
      expect(
        tester.getSemantics(box),
        isSemantics(
          isLiveRegion: true,
          label:
              'Project error\nEnter a valid project name.\n'
              'Use a non-empty name without control characters.',
        ),
      );
    },
  );

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenNoProjectSelectedAndTextAt${scale}TimesItsSize_WhenTheTerminalIsOpen_ThenItsSentenceIsPlainTextAndItsActionIsReached',
      (tester) async {
        _useWindow(tester, const Size(900, 640));
        _useTextScale(tester, scale);
        await tester.pumpWidget(
          _app(
            windowed: true,
            terminalBuilder: _WorkbenchTerminalProbe().build,
          ),
        );
        await tester.pumpAndSettle();
        await _toggleTerminalShortcut(tester);
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        final empty = find.byKey(const Key('workbench-empty-state'));
        final sentence = find.descendant(
          of: empty,
          matching: find.text('Select a project from the sidebar to begin.'),
        );
        expect(tester.getSemantics(sentence).flagsCollection.isHeader, isFalse);
        final body = Theme.of(tester.element(empty)).textTheme.bodyLarge!;
        expect(_styleOf(tester, sentence).fontSize, body.fontSize);
        expect(_styleOf(tester, sentence).fontWeight, body.fontWeight);
        expect(
          find.descendant(of: empty, matching: find.byType(Card)),
          findsNothing,
        );
        await tester.ensureVisible(find.text('Add Project'));
        await tester.pumpAndSettle();
        _expectContainedAndHitTestable(tester, find.text('Add Project'));
      },
    );
  }

  group('the project dialogs', () {
    for (final dialog in _projectDialogs) {
      for (final scale in <double>[1, 1.5, 2]) {
        testWidgets(
          'GivenTheMinimumWindowAndTextAt${scale}TimesItsSize_WhenThe${dialog.name}DialogOpens_ThenItIsBifrostsWithinTheCap',
          (tester) async {
            _useWindow(tester, const Size(900, 640));
            _useTextScale(tester, scale);
            await dialog.open(tester, _app);

            final layout = find.byKey(Key(dialog.key));
            expect(tester.widget(layout), isA<BifrostDialogLayout>());
            expect(tester.getSize(layout).width, lessThanOrEqualTo(440));
            final panel = tester.getRect(_dialogPanel(layout));
            expect(panel.width, lessThanOrEqualTo(440));
            expect(panel.top, greaterThanOrEqualTo(24));
            expect(panel.bottom, lessThanOrEqualTo(640 - 24));
            final cancel = find.widgetWithText(TextButton, 'Cancel');
            final confirm = find.widgetWithText(FilledButton, dialog.confirm);
            for (final button in <Finder>[cancel, confirm]) {
              _expectContainedAndHitTestable(tester, button);
              expect(
                tester.getSize(button).height,
                greaterThanOrEqualTo(BifrostSizes.control),
                reason: "not the navigator's compact size",
              );
            }
            expect(tester.takeException(), isNull);
          },
        );
      }

      for (final (way, leave)
          in <(String, Future<void> Function(WidgetTester))>[
            ('TheBarrier', (tester) => tester.tapAt(const Offset(5, 320))),
            (
              'Escape',
              (tester) => tester.sendKeyEvent(LogicalKeyboardKey.escape),
            ),
            ('Cancel', (tester) => tester.tap(find.text('Cancel'))),
          ]) {
        testWidgets(
          'GivenThe${dialog.name}Dialog_WhenLeftBy${way}_ThenTheAnswerIsNo',
          (tester) async {
            _useWindow(tester, const Size(900, 640));
            final repository = await dialog.open(tester, _app);
            final before = List<ProjectRecord>.of(repository.records);
            await leave(tester);
            await tester.pumpAndSettle();

            expect(find.byKey(Key(dialog.key)), findsNothing);
            expect(repository.records, before);
            expect(
              find.byKey(const Key('project-lifecycle-feedback')),
              findsNothing,
            );
            expect(
              find.byKey(const Key('project-error-feedback')),
              findsNothing,
            );
          },
        );
      }

      for (final (chosen, system) in const <(ThemeMode, Brightness)>[
        (ThemeMode.dark, Brightness.light),
        (ThemeMode.light, Brightness.dark),
      ]) {
        testWidgets(
          'GivenThe${chosen.name}ThemeChosenOnA${system.name}System_WhenThe${dialog.name}DialogOpens_ThenItFollowsTheChoice',
          (tester) async {
            tester.platformDispatcher.platformBrightnessTestValue = system;
            addTearDown(
              tester.platformDispatcher.clearPlatformBrightnessTestValue,
            );
            final theme = maestroTheme(
              chosen == ThemeMode.dark ? Brightness.dark : Brightness.light,
            );
            await dialog.open(tester, _app, themeMode: chosen);

            final layout = find.byKey(Key(dialog.key));
            expect(
              Theme.of(tester.element(layout)).brightness,
              theme.brightness,
            );
            expect(
              tester.widget<Material>(_dialogPanel(layout)).color,
              theme.dialogTheme.backgroundColor,
            );
            expect(
              tester
                  .widget<Material>(
                    find
                        .descendant(
                          of: find.widgetWithText(FilledButton, dialog.confirm),
                          matching: find.byType(Material),
                        )
                        .first,
                  )
                  .color,
              dialog.destructive
                  ? theme.extension<MaestroThemeTokens>()!.destructive
                  : theme.colorScheme.primary,
            );
          },
        );
      }
    }
  });
}

/// The two buttons that open a selected project's menus, and their icons.
const _projectMenus = <(String, IconData)>[
  ('Project tools', Icons.build_outlined),
  ('Project lifecycle actions', Icons.more_horiz),
];

/// The edge of the face of the button at [menu].
BorderSide _edgeOf(WidgetTester tester, Finder menu) => tester
    .widgetList<DecoratedBox>(
      find.descendant(of: menu, matching: find.byType(DecoratedBox)),
    )
    .map((box) => box.decoration)
    .whereType<ShapeDecoration>()
    .map((decoration) => decoration.shape)
    .whereType<StadiumBorder>()
    .single
    .side;

typedef _AppBuilder = Widget Function({
  _Repository? repository,
  ProjectFolderPicker picker,
  ThemeMode themeMode,
});

/// One of the three project dialogs: how it is opened, and what it holds.
final class _ProjectDialog {
  const _ProjectDialog({
    required this.name,
    required this.key,
    required this.confirm,
    required this.records,
    required this.steps,
    this.destructive = false,
  });

  final String name;
  final String key;
  final String confirm;
  final bool destructive;
  final List<ProjectRecord> Function() records;

  /// What is tapped, in order, to open it.
  final List<Finder Function()> steps;

  /// Opens it over [app] and answers the repository under it.
  Future<_Repository> open(
    WidgetTester tester,
    _AppBuilder app, {
    ThemeMode themeMode = ThemeMode.light,
  }) async {
    final repository = _Repository()..records.addAll(records());
    await tester.pumpWidget(
      app(
        repository: repository,
        picker: const _Picker('/projects/chosen'),
        themeMode: themeMode,
      ),
    );
    await tester.pumpAndSettle();
    for (final step in steps) {
      await tester.tap(step());
      await tester.pumpAndSettle();
    }
    expect(find.byKey(Key(key)), findsOneWidget);
    return repository;
  }
}

final List<_ProjectDialog> _projectDialogs = <_ProjectDialog>[
  _ProjectDialog(
    name: 'Register',
    key: 'register-project-dialog',
    confirm: 'Choose folder and register',
    records: () => <ProjectRecord>[],
    steps: <Finder Function()>[() => find.bySemanticsLabel('Register project')],
  ),
  _ProjectDialog(
    name: 'SoftDelete',
    key: 'soft-delete-project-dialog',
    confirm: 'Confirm metadata deletion',
    records: () => <ProjectRecord>[_record()],
    steps: <Finder Function()>[
      () => find.text('Demo').first,
      () => find.byTooltip('Project lifecycle actions'),
      () => find.text('Move to Deleted'),
    ],
  ),
  _ProjectDialog(
    name: 'PermanentDelete',
    key: 'permanent-delete-project-dialog',
    confirm: 'Permanently delete metadata',
    records: () => <ProjectRecord>[_deletedRecord()],
    steps: <Finder Function()>[
      () => find.bySemanticsLabel('Permanently delete Demo'),
    ],
    destructive: true,
  ),
];

/// The panel of the dialog at [layout]: the layout's own box is as high as
/// the window.
Finder _dialogPanel(Finder layout) =>
    find.descendant(of: layout, matching: find.byType(Material)).first;

/// The style [text]'s words are drawn in.
TextStyle _styleOf(WidgetTester tester, Finder text) => tester
    .widget<RichText>(
      find.descendant(of: text, matching: find.byType(RichText)).first,
    )
    .text
    .style!;

/// Text at [scale] times its size, put back when the test ends.
void _useTextScale(WidgetTester tester, double scale) {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// A window of [size], put back when the test ends.
void _useWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// The selected project's own scrolling page.
Finder _workspacePage() => find
    .descendant(
      of: find.byKey(const Key('workbench-main-pane')),
      matching: find.byType(ListView),
    )
    .first;

/// The colour of the first Material at or under [key].
Color? _colourOf(WidgetTester tester, Key key) => tester
    .widget<Material>(
      find
          .descendant(of: find.byKey(key), matching: find.byType(Material))
          .first,
    )
    .color;

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 12; attempt++) {
    if (finder.evaluate().isNotEmpty) {
      await tester.ensureVisible(finder);
      await tester.pump();
      return;
    }
    final verticalScrollable = find.descendant(
      of: find.byKey(const Key('workbench-workspace')),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      ),
    );
    await tester.drag(verticalScrollable.last, const Offset(0, -500));
    await tester.pump();
  }
  throw TestFailure('Could not reveal the requested widget: $finder.');
}

Future<void> _toggleTerminalShortcut(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.backquote);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

bool _primaryFocusIsWithin(WidgetTester tester, Finder finder) {
  final focusContext = tester.binding.focusManager.primaryFocus?.context;
  if (focusContext == null) return false;
  final targets = finder.evaluate().toSet();
  var current = focusContext as Element;
  while (true) {
    if (targets.contains(current)) return true;
    Element? parent;
    current.visitAncestorElements((ancestor) {
      parent = ancestor;
      return false;
    });
    final next = parent;
    if (next == null) return false;
    current = next;
  }
}

void _noop() {}

void _expectContainedAndHitTestable(WidgetTester tester, Finder finder) {
  expect(finder, findsOneWidget);
  expect(finder.hitTestable(), findsOneWidget);
  final rect = tester.getRect(finder);
  final logicalSize = tester.view.physicalSize / tester.view.devicePixelRatio;
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.top, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(logicalSize.width));
  expect(rect.bottom, lessThanOrEqualTo(logicalSize.height));
}

Future<void> _register(WidgetTester tester, String name) async {
  await tester.tap(find.bySemanticsLabel('Register project'));
  await tester.pumpAndSettle();
  await tester.enterText(find.bySemanticsLabel('Project name'), name);
  await tester.tap(find.text('Choose folder and register'));
  await tester.pumpAndSettle();
}

Widget _app({
  _Repository? repository,
  _Validator? validator,
  _ActiveRuns? activeRuns,
  ProjectFolderPicker picker = const _Picker(null),
  WorkflowDesignService? workflowService,
  _LifecycleStore? lifecycleStore,
  WorkbenchTerminalBuilder? terminalBuilder,
  RunStartWorkspaceBuilder? runStartBuilder,
  RunStartWorkspaceBuilder? runObservationBuilder,
  RunStartWorkspaceBuilder? historyBuilder,
  ThemeMode themeMode = ThemeMode.light,
  bool windowed = false,
}) {
  final repo = repository ?? _Repository();
  final validation = validator ?? _Validator();
  final runs = activeRuns ?? _ActiveRuns();
  final lifecycle = ProjectLifecycleService(
    repository: repo,
    store: lifecycleStore ?? _LifecycleStore(repo),
    activeRuns: runs,
    clock: () => DateTime.utc(2026, 8, 6, 12),
    newId: () => 'audit-id',
  );
  final page = ProjectWorkspacePage(
    actorId: 'actor-1',
    lifecycleService: lifecycle,
    workflowService: workflowService,
    terminalBuilder: terminalBuilder,
    runStartBuilder: runStartBuilder,
    runObservationBuilder: runObservationBuilder,
    historyBuilder: historyBuilder,
    emptyContent: const Center(child: Text('Foundation diagnostics')),
  );
  return ProviderScope(
    overrides: [
      projectServiceProvider.overrideWithValue(
        ProjectService(
          repository: repo,
          folderValidator: validation,
          clock: () => DateTime.utc(2026, 8, 6),
          newId: () => 'new-id',
        ),
      ),
      projectFolderPickerProvider.overrideWithValue(picker),
    ],
    child: MaterialApp(
      theme: maestroTheme(Brightness.light),
      darkTheme: maestroTheme(Brightness.dark),
      themeMode: themeMode,
      home: windowed
          ? MaestroWindowChrome(
              window: const NoopDesktopWindowPort(),
              title: 'Maestro',
              child: page,
            )
          : page,
    ),
  );
}

WorkflowDesignService _workflowService([_WorkflowRepository? repository]) =>
    WorkflowDesignService(
      repository: repository ?? _WorkflowRepository(),
      projectReadiness: const _WorkflowReadiness(),
      clock: () => DateTime.utc(2026, 8, 6),
      newId: () => 'workflow-id',
    );

final class _GlobalTerminalProbe {
  ProjectRecord? lastAvailableProject;
  var buildCallCount = 0;

  Widget build(
    BuildContext context,
    String actorId,
    ProjectRecord? availableProject,
    ProjectTerminalDrawerController drawerController,
    VoidCallback onWorkbenchFocusRequested,
  ) {
    buildCallCount++;
    lastAvailableProject = availableProject;
    return _ToggleTerminalProbe(
      key: const ValueKey<String>('global-terminal-probe'),
      drawerController: drawerController,
      detailLabel: availableProject == null
          ? 'Home terminal'
          : 'Global terminal for ${availableProject.name}',
    );
  }
}

final class _ToggleTerminalProbe extends StatefulWidget {
  const _ToggleTerminalProbe({
    required this.drawerController,
    required this.detailLabel,
    super.key,
  });

  final ProjectTerminalDrawerController drawerController;
  final String detailLabel;

  @override
  State<_ToggleTerminalProbe> createState() => _ToggleTerminalProbeState();
}

final class _RunInspectorProbe extends StatelessWidget {
  const _RunInspectorProbe();

  @override
  Widget build(BuildContext context) {
    final publisher = WorkbenchInspectorScope.maybeOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      publisher?.call(
        WorkbenchInspectorSnapshot(
          title: 'Run details',
          sections: <WorkbenchInspectorSection>[
            WorkbenchInspectorSection(
              label: 'Progress',
              fields: const <WorkbenchInspectorField>[
                WorkbenchInspectorField(label: 'Run', value: 'Active run'),
              ],
            ),
          ],
          emptyMessage: null,
        ),
      );
    });
    return const SizedBox.shrink();
  }
}

final class _ToggleTerminalProbeState extends State<_ToggleTerminalProbe> {
  late final ProjectTerminalDrawerAttachment _drawerAttachment;
  var _visible = false;

  @override
  void initState() {
    super.initState();
    _drawerAttachment = widget.drawerController.attach(
      show: _show,
      hide: _hide,
      toggle: _toggle,
    );
  }

  void _show() => setState(() => _visible = true);

  void _hide() => setState(() => _visible = false);

  void _toggle() => _visible ? _hide() : _show();

  @override
  void dispose() {
    widget.drawerController.detach(_drawerAttachment);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _visible
      ? SizedBox(
          height: 80,
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text('Global terminal'),
                Text(widget.detailLabel),
              ],
            ),
          ),
        )
      : const SizedBox.shrink();
}

final class _WorkbenchTerminalProbe {
  var createManagerCallCount = 0;
  final sessions = <_WorkspaceTerminalSession>[];
  final openRequests = <({String workingDirectory, int columns, int rows})>[];

  Widget build(
    BuildContext context,
    String actorId,
    ProjectRecord? availableProject,
    ProjectTerminalDrawerController drawerController,
    VoidCallback onWorkbenchFocusRequested,
  ) {
    final target = availableProject == null
        ? TerminalLaunchTarget.home(workingDirectory: r'C:\Users\tester')
        : TerminalLaunchTarget.project(
            projectName: availableProject.name,
            workingDirectory: availableProject.folderPath,
          );
    return WorkbenchTerminalDock(
      key: const ValueKey<String>('workbench-terminal-dock'),
      createManager: _createManager,
      launchTarget: target,
      drawerController: drawerController,
      onWorkbenchFocusRequested: onWorkbenchFocusRequested,
    );
  }

  WorkbenchTerminalManager _createManager() {
    createManagerCallCount++;
    return WorkbenchTerminalManager(factory: _createController);
  }

  ProjectTerminalController _createController(TerminalLaunchTarget target) {
    final session = _WorkspaceTerminalSession();
    sessions.add(session);
    return ProjectTerminalController(
      workingDirectory: target.workingDirectory ?? '',
      initialFailure: target.failure,
      terminal: Terminal(maxLines: 200),
      open:
          ({
            required String workingDirectory,
            required int columns,
            required int rows,
          }) async {
            openRequests.add((
              workingDirectory: workingDirectory,
              columns: columns,
              rows: rows,
            ));
            return TerminalOpenResult.opened(session);
          },
    );
  }
}

final class _WorkspaceTerminalSession implements TerminalSession {
  final _output = StreamController<Uint8List>.broadcast();
  final _exit = Completer<TerminalExit>();
  var closeCallCount = 0;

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
    closeCallCount++;
    if (!_exit.isCompleted) _exit.complete(const TerminalExit(0));
    return TerminalClosure.closed;
  }
}

final class _WorkflowRepository implements WorkflowRepository {
  final definitions = <WorkflowDefinition>[];
  final validProjectIds = <String>{};
  @override
  Future<WorkflowDefinition?> findById(String id) async =>
      definitions.where((value) => value.id == id).firstOrNull;
  @override
  Future<List<WorkflowDefinition>> list() async => List.of(definitions);
  @override
  Future<WorkflowRepositorySaveResult> save({
    required WorkflowDefinition definition,
    required int? expectedRevision,
  }) async {
    if (definition.projectIds.any((id) => !validProjectIds.contains(id))) {
      throw StateError('Foreign key constraint failed.');
    }
    definitions
      ..removeWhere((value) => value.id == definition.id)
      ..add(definition);
    return WorkflowRepositorySaved(definition);
  }

  void cascadeProject(String projectId) {
    validProjectIds.remove(projectId);
    for (var index = 0; index < definitions.length; index++) {
      final value = definitions[index];
      definitions[index] = _workflowDefinition(
        revision: value.revision,
        name: value.name,
        projectIds: value.projectIds.where((id) => id != projectId).toList(),
      );
    }
  }
}

final class _WorkflowReadiness implements ProjectExecutionReadinessReader {
  const _WorkflowReadiness();
  @override
  Future<ProjectExecutionAvailability> availability(String projectId) async =>
      ProjectExecutionAvailability.available;
}

Widget _host({
  required ProjectService service,
  required ProjectFolderPicker picker,
  required bool showWorkspace,
}) {
  final repository = _Repository();
  return ProviderScope(
    overrides: [
      projectServiceProvider.overrideWithValue(service),
      projectFolderPickerProvider.overrideWithValue(picker),
    ],
    child: MaterialApp(
      theme: maestroTheme(Brightness.light),
      home: showWorkspace
          ? ProjectWorkspacePage(
              actorId: 'actor-1',
              lifecycleService: ProjectLifecycleService(
                repository: repository,
                store: _LifecycleStore(repository),
                activeRuns: _ActiveRuns(),
                clock: () => DateTime.utc(2026, 8, 6, 12),
                newId: () => 'audit-id',
              ),
              emptyContent: const Center(child: Text('Foundation diagnostics')),
            )
          : const SizedBox.shrink(),
    ),
  );
}

ProjectService _service({required _Repository repository}) {
  return ProjectService(
    repository: repository,
    folderValidator: _Validator(),
    clock: () => DateTime.utc(2026, 8, 6),
    newId: () => 'new-id',
  );
}

final class _Picker implements ProjectFolderPicker {
  const _Picker(this.path);
  final String? path;
  @override
  Future<String?> chooseFolder() async => path;
}

final class _CompletingPicker implements ProjectFolderPicker {
  final Completer<String?> _completer = Completer<String?>();

  void complete(String? path) => _completer.complete(path);

  @override
  Future<String?> chooseFolder() => _completer.future;
}

final class _Validator implements ProjectFolderValidator {
  ProjectAvailability availability = ProjectAvailability.available;

  /// The folders that are missing whatever [availability] says.
  final missingFolders = <String>{};

  @override
  Future<ProjectFolderValidation> validate(ProjectFolder folder) async =>
      missingFolders.contains(folder.path)
      ? ProjectFolderValidation.unavailable(ProjectAvailability.missing)
      : availability == ProjectAvailability.available
      ? ProjectFolderValidation.available(folder)
      : ProjectFolderValidation.unavailable(availability);
}

final class _ActiveRuns implements ActiveProjectRunReader {
  List<ActiveProjectRun> runs = <ActiveProjectRun>[];
  @override
  Future<List<ActiveProjectRun>> listActiveForProject(String projectId) async =>
      List<ActiveProjectRun>.of(runs);
}

final class _LifecycleStore implements ProjectLifecycleStore {
  _LifecycleStore(this.repository);
  final _Repository repository;
  void Function(String projectId)? onPermanentDelete;
  int sourceMutationCalls = 0;

  @override
  Future<void> softDelete({
    required ProjectRecord project,
    required ProjectRecord updated,
    required ProjectLifecycleAuditEvent audit,
  }) async => repository.replace(updated);

  @override
  Future<void> restore({
    required ProjectRecord project,
    required ProjectRecord updated,
    required ProjectLifecycleAuditEvent audit,
  }) async => repository.replace(updated);

  @override
  Future<void> permanentlyDelete({
    required ProjectRecord project,
    required ProjectLifecycleAuditEvent audit,
  }) async {
    repository.records.removeWhere((record) => record.id == project.id);
    onPermanentDelete?.call(project.id);
  }
}

final class _Repository implements ProjectRepository {
  final records = <ProjectRecord>[];
  Completer<Result<void>>? nextSave;
  Completer<void>? saveStarted;
  Completer<ProjectRecord?>? nextFind;
  Completer<void>? nextListRetained;

  @override
  Future<ProjectRecord?> findById(String id) async {
    final pending = nextFind;
    if (pending != null) {
      nextFind = null;
      return pending.future;
    }
    return records.where((r) => r.id == id).firstOrNull;
  }

  @override
  Future<ProjectRecord?> findByNormalizedName(String name) async =>
      records.where((r) => r.normalizedName == name).firstOrNull;
  @override
  Future<List<ProjectRecord>> listRetained() async {
    final pending = nextListRetained;
    if (pending != null) {
      nextListRetained = null;
      await pending.future;
    }
    return List.of(records);
  }

  @override
  Future<Result<void>> save(ProjectRecord record) async {
    saveStarted?.complete();
    final pending = nextSave;
    final result = pending == null
        ? const Success<void>(null)
        : await pending.future;
    if (result is Success<void>) records.add(record);
    return result;
  }

  void replace(ProjectRecord record) {
    final index = records.indexWhere((value) => value.id == record.id);
    records[index] = record;
  }
}

ProjectRecord _record({
  String id = 'one',
  String name = 'Demo',
  String folderPath = r'C:\missing\demo',
}) => ProjectRecord(
  id: id,
  name: name,
  normalizedName: name.toLowerCase(),
  folderPath: folderPath,
  createdAt: DateTime.utc(2026, 8, 6),
  updatedAt: DateTime.utc(2026, 8, 6),
  deletedAt: null,
);

ProjectRecord _deletedRecord({String id = 'one', String name = 'Demo'}) =>
    ProjectRecord(
      id: id,
      name: name,
      normalizedName: '${name.toLowerCase()}-$id',
      folderPath: r'C:\missing\demo',
      createdAt: DateTime.utc(2026, 8, 6),
      updatedAt: DateTime.utc(2026, 8, 6, 11),
      deletedAt: DateTime.utc(2026, 8, 6, 11),
    );

WorkflowDefinition _workflowDefinition({
  int revision = 3,
  String? name = 'Release',
  List<String> projectIds = const [],
}) => WorkflowDefinition(
  id: 'workflow-id',
  revision: revision,
  kind: WorkflowKind.reusable,
  name: name,
  unitType: WorkItemType.useCase,
  supervisedDelivery: true,
  createdAt: DateTime.utc(2026, 8, 1),
  updatedAt: DateTime.utc(2026, 8, 6),
  steps: const [
    WorkflowStep(
      id: 'plan',
      position: 0,
      kind: WorkflowStepKind.plan,
      name: 'Plan',
    ),
    WorkflowStep(
      id: 'execute',
      position: 1,
      kind: WorkflowStepKind.execute,
      name: 'Execute',
    ),
  ],
  projectIds: projectIds,
);

/// The runs of a project as the application composes them: one run on its
/// second of three steps, with six lines of output, its controls and its
/// delivery.
Widget _runningRun() => ActiveRunsPanel(
  createController: () => RunObservationController(
    projectId: 'id-1',
    observe: const ObserveRuns(repository: _RunningRun()),
    events: RunSummaryEvents(),
  ),
  createControlController: () => RunControlController(
    control: ControlRun(
      repository: const _RunningRunControls(),
      execution: _NoExecution(),
      worktrees: _NoWorktrees(),
      newRecoveryId: () => 'recovery-1',
      now: () => DateTime.utc(2026, 8, 7),
    ),
  ),
  createDeliveryController: () =>
      DeliveryController(repository: const _NoDelivery()),
);

final class _RunningRun implements RunObservationRepository {
  const _RunningRun();

  static final RunTopology _run = RunTopology(
    runId: 'run-1',
    projectId: 'id-1',
    label: 'UC-06 Retries',
    status: RunStatus.running,
    currentStepPosition: 1,
    createdAt: DateTime.utc(2026, 8, 7),
    updatedAt: DateTime.utc(2026, 8, 7),
    branchName: 'feature/run-1',
    steps: <ObservedStep>[
      for (final (index, (name, status)) in const <(String, RunStepStatus)>[
        ('Plan', RunStepStatus.succeeded),
        ('Execute', RunStepStatus.running),
        ('Review', RunStepStatus.pending),
      ].indexed)
        ObservedStep(
          snapshotStepId: 'step-$index',
          position: index,
          name: name,
          kind: 'execute',
          status: status,
          attemptCount: index < 2 ? 1 : 0,
          cli: 'codex',
          model: 'gpt-5',
          latestAttemptId: index == 1 ? 'attempt-1' : null,
        ),
    ],
  );

  @override
  Future<List<RunTopology>> listObservable(String projectId) async =>
      <RunTopology>[_run];

  @override
  Future<RunTopology?> topologyFor(String runId) async => _run;

  @override
  Future<ObservedOutput> readOutputTail({
    required String runId,
    required String attemptId,
    int limit = ObserveRuns.defaultWindowSize,
  }) async => ObservedOutput(
    chunks: <RunOutputChunk>[
      for (var line = 0; line < 6; line++)
        RunOutputChunk(
          channel: RunLogChannel.stdout,
          bytes: utf8.encode('line $line'),
        ),
    ],
    hasEarlier: false,
    firstSequence: 0,
    lastSequence: 5,
  );

  @override
  Future<ObservedOutput> readOutputBefore({
    required String runId,
    required String attemptId,
    required int beforeSequenceExclusive,
    int limit = ObserveRuns.defaultWindowSize,
  }) async => ObservedOutput.empty;

  @override
  Future<ObservedOutput> readOutputAfter({
    required String runId,
    required String attemptId,
    required int afterSequenceExclusive,
    int limit = ObserveRuns.defaultWindowSize,
  }) async => ObservedOutput.empty;
}

final class _RunningRunControls implements RunControlRepository {
  const _RunningRunControls();

  @override
  Future<RunControlView?> controlViewOf(String runId) async => RunControlView(
    runId: runId,
    status: RunStatus.running,
    currentStepPosition: 1,
    updatedAt: DateTime.utc(2026, 8, 7),
    worktreePath: 'worktrees/$runId',
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _NoExecution implements RunExecutionControl {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final class _NoWorktrees implements RunWorktreeProbe {
  @override
  Future<bool> exists(String worktreePath) async => true;
}

final class _NoDelivery implements DeliveryRecordRepository {
  const _NoDelivery();

  @override
  Future<DeliveryRecord?> findByRunId(String runId) async => null;

  @override
  Future<void> save(DeliveryRecord record) async {}
}
