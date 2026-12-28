import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_empty_note.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_menu_button_face.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/app/workbench_inspector_model.dart';
import 'package:maestro/features/projects/domain/project_models.dart';
import 'package:maestro/features/workflows/application/agent_configuration_service.dart';
import 'package:maestro/features/workflows/application/workflow_design_service.dart';
import 'package:maestro/features/workflows/domain/workflow_models.dart';
import 'package:maestro/features/workflows/presentation/workflow_controller.dart';
import 'package:maestro/features/workflows/presentation/workflow_editor_page.dart';
import 'package:maestro/platform/agents/agent_cli_adapter.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'GivenNarrowWorkflowEditor_WhenStepMenusOpen_ThenEveryActionRemainsVisible',
    (tester) async {
      tester.view.physicalSize = const Size(600, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Create workflow'));
      await tester.pumpAndSettle();
      expect(find.text('New reusable workflow'), findsOneWidget);
      expect(find.text('New one-off workflow'), findsOneWidget);
      _expectContainedAndHitTestable(
        tester,
        find.text('New reusable workflow'),
      );
      _expectContainedAndHitTestable(tester, find.text('New one-off workflow'));
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      final addStep = find.text('Add step');
      await _revealInEditor(tester, addStep);
      await tester.tap(addStep);
      await tester.pumpAndSettle();
      expect(find.text('Add Plan step'), findsOneWidget);
      expect(find.text('Add Execute step'), findsOneWidget);
      expect(find.text('Add Review step'), findsOneWidget);
      expect(find.text('Add custom step'), findsOneWidget);
      _expectContainedAndHitTestable(tester, find.text('Add Plan step'));
      _expectContainedAndHitTestable(tester, find.text('Add Execute step'));
      _expectContainedAndHitTestable(tester, find.text('Add Review step'));
      _expectContainedAndHitTestable(tester, find.text('Add custom step'));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GivenWorkflowAndFocusedStep_WhenEditorBuilds_ThenInspectorTracksFocus',
    (tester) async {
      await _largeSurface(tester);
      final snapshots = <WorkbenchInspectorSnapshot>[];
      await tester.pumpWidget(_app(onInspectorChanged: snapshots.add));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('workflow-editor-section')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('workflow-editor-section')),
          matching: find.byType(Card),
        ),
        findsNothing,
      );
      expect(snapshots.last.title, 'Workflow details');
      expect(
        snapshots.last.sections.first.fields,
        contains(const WorkbenchInspectorField(label: 'Steps', value: '3')),
      );

      await tester.tap(find.byKey(const ValueKey('default-execute')));
      await tester.pump();
      await tester.pump();

      expect(snapshots.last.sections.last.label, 'Selected step');
      expect(
        snapshots.last.sections.last.fields,
        contains(
          const WorkbenchInspectorField(label: 'Step', value: 'Execute'),
        ),
      );

      tester.binding.focusManager.primaryFocus?.unfocus();
      await tester.pump();
      final workflowElement = tester.element(find.byType(WorkflowEditorPage));
      ProviderScope.containerOf(workflowElement)
          .read(workflowControllerProvider.notifier)
          .create(WorkflowKind.oneOff);
      await tester.pump();
      await tester.pump();

      expect(
        snapshots.last.sections.map((section) => section.label),
        isNot(contains('Selected step')),
      );
    },
  );

  testWidgets(
    'GivenAgentCatalogs_WhenEditorLoads_ThenAccessibleCliAndModelControlsConfigureRows',
    (tester) async {
      await _largeSurface(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.byTooltip('Refresh agent catalogs'), findsOneWidget);
      final cli = find.byKey(const ValueKey('step-cli-default-plan'));
      expect(cli, findsOneWidget);
      final model = find.byKey(const ValueKey('step-model-default-plan'));
      expect(
        tester.getTopLeft(model).dy - tester.getBottomLeft(cli).dy,
        closeTo(12, 0.01),
      );
      await tester.tap(cli);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Codex').last);
      await tester.pump();
      await tester.tap(model);
      await tester.pumpAndSettle();
      await tester.tap(find.text('gpt-5.4').last);
      await tester.pump();

      expect(find.text('This agent and model are ready.'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenClaudeAlias_WhenSelected_ThenUiNeverClaimsAccountVerification',
    (tester) async {
      await _largeSurface(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('step-cli-default-plan')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Claude Code').last);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('step-model-default-plan')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('sonnet').last);
      await tester.pump();

      expect(
        find.textContaining(
          'documented CLI alias; account access is checked when the step starts',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('available to your account'), findsNothing);
      expect(find.textContaining('account verified'), findsNothing);
    },
  );

  testWidgets(
    'GivenCatalogRefreshInFlight_WhenEditorShown_ThenSaveIsDisabledUntilCompletion',
    (tester) async {
      await _largeSurface(tester);
      final pending = Completer<AgentCliCatalog>();
      await tester.pumpWidget(
        _app(codex: _FutureCatalogAdapter(AgentCliKind.codex, pending.future)),
      );
      await tester.pump();
      await tester.pump();

      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save workflow'),
            )
            .onPressed,
        isNull,
      );

      pending.complete(_agentCatalog(AgentCliKind.codex));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save workflow'),
            )
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'GivenCatalogRefreshInFlight_WhenSavedWorkflowShown_ThenListRowsAndStructureAreDisabled',
    (tester) async {
      await _largeSurface(tester);
      final pending = Completer<AgentCliCatalog>();
      final repository = _Repository()..definitions.add(_definition());
      await tester.pumpWidget(
        _app(
          repository: repository,
          codex: _FutureCatalogAdapter(AgentCliKind.codex, pending.future),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(
        tester
            .widget<ListTile>(
              find.byKey(const ValueKey('workflow-workflow-id')),
            )
            .onTap,
        isNull,
      );
      expect(
        tester
            .widget<TextFormField>(
              find.byKey(const ValueKey('step-name-default-plan')),
            )
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<DropdownButtonFormField<AgentCliKind>>(
              find.byKey(const ValueKey('step-cli-default-plan')),
            )
            .onChanged,
        isNull,
      );

      pending.complete(_agentCatalog(AgentCliKind.codex));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'GivenNewWorkflow_WhenShown_ThenAccessibleDefaultsAndActionsExist',
    (tester) async {
      await _largeSurface(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(find.text('Plan'), findsOneWidget);
      expect(find.text('Execute'), findsOneWidget);
      expect(find.text('Review'), findsOneWidget);
      expect(find.bySemanticsLabel('Move step 1 down'), findsOneWidget);
      expect(find.bySemanticsLabel('Remove step 2'), findsOneWidget);
      expect(find.text('Work-item approach'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenReusableWorkflow_WhenProjectsShown_ThenMultipleUnavailableAssociationsRemainEditable',
    (tester) async {
      await _largeSurface(tester);
      await tester.pumpWidget(
        _app(projects: [_project('one', true), _project('two', false)]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('workflow-project-one')));
      await tester.pump();
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey('workflow-project-one')),
            )
            .value,
        isTrue,
      );
      expect(find.text('Unavailable'), findsOneWidget);
      expect(
        find.textContaining('Editing and saving are allowed'),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('workflow-project-two')));
    },
  );

  testWidgets(
    'GivenBlankIndexedStep_WhenSaved_ThenExactFieldAndLiveErrorAreExposed',
    (tester) async {
      await _largeSurface(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('workflow-name-new-reusable')),
        'Release',
      );
      await tester.tap(find.text('Work-item approach'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Use case').last);
      await tester.enterText(
        find.byKey(const ValueKey('step-name-default-plan')),
        '',
      );
      await tester.tap(find.text('Save workflow'));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 requires a name.'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Workflow error')), findsOneWidget);
    },
  );

  testWidgets(
    'GivenReusableAssociations_WhenChangedToOneOff_ThenTheyClearAndDisable',
    (tester) async {
      await _largeSurface(tester);
      await tester.pumpWidget(_app(projects: [_project('one', true)]));
      await tester.pumpAndSettle();
      final project = find.byKey(const ValueKey('workflow-project-one'));
      await tester.tap(project);
      await tester.pump();
      expect(tester.widget<CheckboxListTile>(project).value, isTrue);
      await tester.tap(find.text('One-off'));
      await tester.pump();
      final tile = tester.widget<CheckboxListTile>(project);
      expect(tile.value, isFalse);
      expect(tile.onChanged, isNull);
    },
  );

  testWidgets(
    'GivenStepMenu_WhenCustomAdded_ThenStableAccessibleRowActionsWork',
    (tester) async {
      await _largeSurface(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add step'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add custom step'));
      await tester.pump();
      expect(find.text('Custom step'), findsOneWidget);
      expect(find.byTooltip('Move step 4 up'), findsOneWidget);
      expect(find.byTooltip('Remove step 4'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('step-name-draft-row-0')),
        'Publish',
      );
      await tester.tap(find.byTooltip('Move step 4 up'));
      await tester.pump();
      expect(find.text('Publish'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenNarrowWindow_WhenEditorAndRowsRender_ThenNothingOverflowsAndActionsStayOrdered',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(320, 700));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.bySemanticsLabel('Move step 1 down'), findsOneWidget);
      expect(find.bySemanticsLabel('Remove step 1'), findsOneWidget);
      final down = tester.getTopLeft(find.byTooltip('Move step 1 down'));
      final remove = tester.getTopLeft(find.byTooltip('Remove step 1'));
      expect(down.dx, lessThan(remove.dx));
    },
  );

  testWidgets(
    'GivenSavedWorkflowWithUnavailableRetainedProjects_WhenSelectedThenEdited_ThenLinksRemainAndSuccessIsLive',
    (tester) async {
      await _largeSurface(tester);
      final repository = _Repository()
        ..definitions.add(_definition(projectIds: const ['one', 'deleted']));
      final readiness = _Readiness()
        ..values['one'] = ProjectExecutionAvailability.missing
        ..values['deleted'] = ProjectExecutionAvailability.softDeleted;
      await tester.pumpWidget(
        _app(
          repository: repository,
          readiness: readiness,
          projects: [_project('one', true), _project('two', true)],
          deletedProjects: [_deletedProject('deleted')],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
      await tester.pumpAndSettle();
      expect(find.text('Unavailable'), findsOneWidget);
      expect(
        find.text('Unavailable — Deleted project metadata'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<CheckboxListTile>(
              find.byKey(const ValueKey('workflow-project-deleted')),
            )
            .value,
        isTrue,
      );
      await tester.enterText(
        find.byKey(const ValueKey('workflow-name-workflow-id-reusable')),
        'Release updated',
      );
      await tester.tap(find.byKey(const ValueKey('workflow-project-two')));
      await tester.pump();
      await tester.tap(find.text('Save workflow'));
      await tester.pumpAndSettle();
      expect(repository.definitions.single.id, 'workflow-id');
      expect(repository.definitions.single.revision, 4);
      expect(repository.definitions.single.projectIds, [
        'deleted',
        'one',
        'two',
      ]);
      expect(
        find.bySemanticsLabel(RegExp(r'^Workflow success')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'GivenScrolledWorkflowForm_WhenSaved_ThenFeedbackRemainsVisibleAndLive',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = _Repository()..definitions.add(_definition());
      await tester.pumpWidget(
        _app(
          repository: repository,
          projects: <ProjectSelection>[
            for (var index = 0; index < 12; index++)
              _project('project-$index', true),
          ],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('workflow-name-workflow-id-reusable')),
        'Release after scrolling',
      );
      final editorScroll = find
          .descendant(
            of: find.byKey(const Key('workflow-editor-section')),
            matching: find.byType(Scrollable),
          )
          .last;
      await tester.drag(editorScroll, const Offset(0, -1600));
      await tester.pump();
      expect(
        tester.state<ScrollableState>(editorScroll).position.pixels,
        greaterThan(300),
      );

      await tester.tap(find.widgetWithText(FilledButton, 'Save workflow'));
      await tester.pumpAndSettle();

      final feedback = find.bySemanticsLabel(RegExp(r'^Workflow success'));
      expect(feedback, findsOneWidget);
      expect(feedback.hitTestable(), findsOneWidget);
      final accent = find.byKey(const Key('workflow-success-feedback'));
      expect(accent, findsOneWidget);
      expect(
        (tester.widget<DecoratedBox>(accent).decoration as BoxDecoration)
            .border,
        isNotNull,
      );
    },
  );

  testWidgets(
    'GivenReadinessCheckFails_WhenSavedWorkflowSelected_ThenSanitizedLiveErrorKeepsSaveEnabled',
    (tester) async {
      await _largeSurface(tester);
      final repository = _Repository()
        ..definitions.add(_definition(projectIds: const ['one']));
      final readiness = _Readiness()
        ..throwOnRead = StateError(r'C:\private\token');
      await tester.pumpWidget(
        _app(
          repository: repository,
          readiness: readiness,
          projects: [_project('one', true)],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(RegExp(r'^Workflow error.*Could not check')),
        findsOneWidget,
      );
      expect(find.textContaining('private'), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save workflow'),
            )
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'GivenExistingRevisionWithBlankStep_WhenSaved_ThenAf02HighlightsWithoutMutation',
    (tester) async {
      await _largeSurface(tester);
      final repository = _Repository()..definitions.add(_definition());
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('step-name-plan')), '');
      await tester.tap(find.text('Save workflow'));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 requires a name.'), findsOneWidget);
      expect(repository.saveCalls, 0);
      expect(repository.definitions.single.revision, 3);
    },
  );

  testWidgets(
    'GivenCreateAndStandardStepMenus_WhenUsed_ThenBothKindsAndDownRemoveActionsWork',
    (tester) async {
      await _largeSurface(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Create workflow'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New one-off workflow'));
      await tester.pump();
      expect(find.text('Workflow name (optional)'), findsOneWidget);
      await tester.tap(find.byTooltip('Create workflow'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('New reusable workflow'));
      await tester.pump();
      expect(find.text('Workflow name'), findsOneWidget);
      await tester.tap(find.text('Add step'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add Plan step'));
      await tester.pump();
      final lastDown = find.ancestor(
        of: find.byTooltip('Move step 4 down'),
        matching: find.byType(IconButton),
      );
      expect(tester.widget<IconButton>(lastDown).onPressed, isNull);
      await tester.tap(find.byTooltip('Move step 3 down'));
      await tester.pump();
      await tester.tap(find.byTooltip('Remove step 4'));
      await tester.pump();
      expect(find.byTooltip('Remove step 4'), findsNothing);
    },
  );

  testWidgets(
    'GivenExecuteRemoved_WhenSaved_ThenAf01GlobalInvariantIsLiveAndNothingPersists',
    (tester) async {
      await _largeSurface(tester);
      final repository = _Repository();
      await tester.pumpWidget(_app(repository: repository));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Remove step 2'));
      await tester.enterText(
        find.byKey(const ValueKey('workflow-name-new-reusable')),
        'Release',
      );
      await tester.tap(find.text('Work-item approach'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Free-form task').last);
      final saveButtonFinder = find.widgetWithText(
        FilledButton,
        'Save workflow',
      );
      await tester.ensureVisible(saveButtonFinder);
      await tester.pump();
      final saveButton = saveButtonFinder.hitTestable();
      expect(saveButton, findsOneWidget);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Workflow error.*exactly one Execute step'),
        ),
        findsOneWidget,
      );
      expect(repository.saveCalls, 0);
    },
  );

  for (final (width, wide) in <(double, bool)>[(1200, true), (596, false)]) {
    testWidgets(
      'GivenAWorkspace${width.toInt()}PixelsWide_WhenTheEditorIsDrawn_ThenTheListAndTheFormAreTwoPanesUnderBarsOf36Pixels',
      (tester) async {
        _surface(tester, Size(width, 900));
        await tester.pumpWidget(_app(theme: maestroTheme(Brightness.light)));
        await tester.pumpAndSettle();

        final section = tester.getRect(
          find.byKey(const Key('workflow-editor-section')),
        );
        final bars = find.byType(MaestroSectionBar);
        expect(bars, findsNWidgets(2));
        final list = tester.getRect(
          find.ancestor(of: find.text('Workflows'), matching: bars),
        );
        final form = tester.getRect(
          find.ancestor(of: find.text('Create workflow'), matching: bars),
        );
        expect(list.height, 36);
        expect(form.height, 36);
        expect(list.topLeft, section.topLeft);
        expect(form.right, section.right);
        if (wide) {
          expect(list.width, 260);
          expect(form.left, 261, reason: 'a hairline is between the panes');
          expect(form.top, section.top);
        } else {
          expect(list.width, width);
          expect(form.left, 0);
          expect(form.top, 191, reason: 'a hairline is between the panes');
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTextAt${scale}TimesItsSize_WhenTheFormsBarIsDrawn_ThenSaveIsTheThemesFilledButtonAndItsLabelIsWhole',
      (tester) async {
        _surface(tester, const Size(596, 900), textScale: scale);
        await tester.pumpWidget(_app(theme: maestroTheme(Brightness.light)));
        await tester.pumpAndSettle();

        final save = find.widgetWithText(FilledButton, 'Save workflow');
        expect(tester.widget<FilledButton>(save).style, isNull);
        expect(tester.getSize(save).height, 36);
        final label = tester.renderObject<RenderParagraph>(
          find.descendant(of: save, matching: find.byType(RichText)),
        );
        expect(
          label.textSize.height,
          lessThanOrEqualTo(label.size.height),
          reason: 'no line is cut across',
        );
        final section = find.byKey(const Key('workflow-editor-section'));
        expect(tester.getRect(save).right, tester.getRect(section).right - 8);
      },
    );
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenASaveInThe${brightness.name}Theme_WhenItSucceedsAndThenFails_ThenEachMessageIsAnEvenBoxWithItsTonesIcon',
      (tester) async {
        _surface(tester, const Size(1200, 1400));
        final theme = maestroTheme(brightness);
        final repository = _Repository()..definitions.add(_definition());
        await tester.pumpWidget(_app(repository: repository, theme: theme));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save workflow'));
        await tester.pumpAndSettle();

        final success = find.byKey(const Key('workflow-success-feedback'));
        _expectMessageBox(tester, success, BifrostTone.success, theme);

        await tester.enterText(
          find.byKey(const ValueKey('step-name-plan')),
          '',
        );
        await tester.tap(find.text('Save workflow'));
        await tester.pumpAndSettle();

        final error = find.byKey(const Key('workflow-error-feedback'));
        _expectMessageBox(tester, error, BifrostTone.error, theme);
        // The workflow's own error, under it, is the same kind of message.
        final line = find.text('The workflow has invalid required values.');
        expect(line, findsOneWidget);
        _expectMessageBox(
          tester,
          find.ancestor(of: line, matching: find.byType(MaestroMessageBox)),
          BifrostTone.error,
          theme,
        );
      },
    );
  }

  testWidgets(
    'GivenAShortPane_WhenASaveIsRefused_ThenItsMessagesScrollAndNothingOverflows',
    (tester) async {
      // What the terminal leaves the page in the smallest window.
      _surface(tester, const Size(596, 280), textScale: 2);
      final repository = _Repository()..definitions.add(_definition());
      await tester.pumpWidget(
        _app(repository: repository, theme: maestroTheme(Brightness.light)),
      );
      await tester.pumpAndSettle();
      ProviderScope.containerOf(tester.element(find.byType(WorkflowEditorPage)))
          .read(workflowControllerProvider.notifier)
        ..setName('')
        ..save();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('workflow-error-feedback')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GivenNoWorkflows_WhenTheListIsDrawn_ThenItsOneSentenceIsPlainText',
    (tester) async {
      _surface(tester, const Size(1200, 900));
      await tester.pumpWidget(_app(theme: maestroTheme(Brightness.light)));
      await tester.pumpAndSettle();

      final note = find.ancestor(
        of: find.text('No saved workflows.'),
        matching: find.byType(MaestroEmptyNote),
      );
      expect(note, findsOneWidget);
      expect(
        tester
            .getSemantics(find.text('No saved workflows.'))
            .flagsCollection
            .isHeader,
        isFalse,
      );
    },
  );

  testWidgets(
    'GivenTheEditor_WhenDrawn_ThenAddStepHasTheOutlinedButtonsFaceAndNoChipIsLeft',
    (tester) async {
      _surface(tester, const Size(1200, 1400));
      await tester.pumpWidget(_app(theme: maestroTheme(Brightness.light)));
      await tester.pumpAndSettle();

      expect(find.byType(Chip), findsNothing);
      final face = find.widgetWithText(MaestroMenuButtonFace, 'Add step');
      expect(tester.widget<MaestroMenuButtonFace>(face).enabled, isTrue);
      expect(tester.getSize(face).height, 44);
    },
  );

  testWidgets(
    'GivenAgentsAndProjects_WhenTheirStatesAreTold_ThenEachHasItsTonesIcon',
    (tester) async {
      _surface(tester, const Size(1200, 1600));
      final repository = _Repository()
        ..definitions.add(_definition(projectIds: const ['two']));
      await tester.pumpWidget(
        _app(
          repository: repository,
          projects: [_project('one', true), _project('two', false)],
          theme: maestroTheme(Brightness.light),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        _toneOf(tester, find.textContaining('agent CLI and model').first),
        BifrostTone.info,
      );
      expect(_toneOf(tester, find.text('Unavailable')), BifrostTone.warning);
      expect(
        _toneOf(tester, find.textContaining('Editing and saving are allowed')),
        BifrostTone.warning,
      );
      await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
      await tester.pumpAndSettle();
      expect(
        _toneOf(tester, find.text('This agent and model are ready.').first),
        BifrostTone.success,
      );
    },
  );

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTextAt${scale}TimesItsSize_WhenAWorkflowIsEditedInTheSmallestPane_ThenNothingOverflows',
      (tester) async {
        // The workspace of the smallest window, 900 wide, and tall enough for
        // the whole form to be laid out.
        _surface(tester, const Size(596, 4000), textScale: scale);
        final repository = _Repository()
          ..definitions.add(_definition(projectIds: const ['two']));
        await tester.pumpWidget(
          _app(
            repository: repository,
            codex: _CatalogAdapter(
              AgentCliCatalog(
                kind: AgentCliKind.codex,
                installation: AgentCliInstallation.available,
                session: AgentCliSession.authenticated,
                modelVerification: AgentModelVerification.accountVerified,
                models: const <String>[
                  'gpt-5.4',
                  'a-model-whose-name-is-longer-than-the-field-that-shows-it',
                ],
                guidance: 'Safe catalog.',
              ),
            ),
            projects: [_project('one', true), _project('two', false)],
            theme: maestroTheme(Brightness.light),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('workflow-workflow-id')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('step-model-plan')));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('a-model-whose-name').last);
        await tester.pumpAndSettle();

        expect(find.textContaining('a-model-whose-name'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

/// A window of [size] with text at [textScale] times its size, put back when
/// the test ends.
void _surface(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// The tone of the message [words] are the words of.
BifrostTone _toneOf(WidgetTester tester, Finder words) => tester
    .widget<MaestroFeedback>(
      find.ancestor(of: words, matching: find.byType(MaestroFeedback)),
    )
    .tone;

/// [message] is, or holds, a box with an even edge in [tone]'s colour around
/// the tone's icon.
void _expectMessageBox(
  WidgetTester tester,
  Finder message,
  BifrostTone tone,
  ThemeData theme,
) {
  final colour = tone.colorIn(theme.extension<BifrostColors>()!);
  final box = tester.widget<DecoratedBox>(
    find
        .descendant(
          of: message,
          matching: find.byType(DecoratedBox),
          matchRoot: true,
        )
        .first,
  );
  final border = (box.decoration as BoxDecoration).border! as Border;
  expect(border.isUniform, isTrue);
  expect(border.top.width, 1);
  expect(border.top.color, colour);
  final icon = tester.widget<Icon>(
    find.descendant(of: message, matching: find.byType(Icon)),
  );
  expect(icon.icon, tone.icon);
  expect(icon.color, colour);
}

Future<void> _largeSurface(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(1200, 1400));
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

Future<void> _revealInEditor(WidgetTester tester, Finder finder) async {
  for (var attempt = 0; attempt < 12; attempt++) {
    if (finder.evaluate().isNotEmpty) {
      await tester.ensureVisible(finder);
      await tester.pump();
      return;
    }
    final verticalScrollable = find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    );
    await tester.drag(verticalScrollable.last, const Offset(0, -400));
    await tester.pump();
  }
  throw TestFailure('Could not reveal $finder.');
}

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

Widget _app({
  List<ProjectSelection> projects = const [],
  List<ProjectRecord> deletedProjects = const [],
  _Repository? repository,
  _Readiness? readiness,
  AgentCliAdapter? codex,
  ValueChanged<WorkbenchInspectorSnapshot>? onInspectorChanged,
  ThemeData? theme,
}) {
  final workflowRepository = repository ?? _Repository();
  final design = WorkflowDesignService(
    repository: workflowRepository,
    projectReadiness: readiness ?? _Readiness(),
    clock: () => DateTime.utc(2026, 8, 6),
    newId: () => 'id-${workflowRepository.nextId++}',
  );
  return ProviderScope(
    overrides: [
      workflowDesignServiceProvider.overrideWithValue(design),
      agentConfigurationServiceProvider.overrideWithValue(
        AgentConfigurationService(
          adapters: <AgentCliAdapter>[
            _CatalogAdapter(_agentCatalog(AgentCliKind.claudeCode)),
            codex ?? _CatalogAdapter(_agentCatalog(AgentCliKind.codex)),
            _CatalogAdapter(_agentCatalog(AgentCliKind.openCode)),
          ],
          workflowDesignService: design,
        ),
      ),
    ],
    child: MaterialApp(
      theme: theme,
      home: Scaffold(
        body: WorkflowEditorPage(
          projects: projects,
          deletedProjects: deletedProjects,
          onInspectorChanged: onInspectorChanged,
        ),
      ),
    ),
  );
}

final class _CatalogAdapter implements AgentCliAdapter {
  const _CatalogAdapter(this.catalog);
  final AgentCliCatalog catalog;
  @override
  AgentCliKind get kind => catalog.kind;
  @override
  Future<AgentCliCatalog> discover() async => catalog;
}

final class _FutureCatalogAdapter implements AgentCliAdapter {
  const _FutureCatalogAdapter(this.kind, this.catalog);
  @override
  final AgentCliKind kind;
  final Future<AgentCliCatalog> catalog;
  @override
  Future<AgentCliCatalog> discover() => catalog;
}

AgentCliCatalog _agentCatalog(AgentCliKind kind) => AgentCliCatalog(
  kind: kind,
  installation: AgentCliInstallation.available,
  session: AgentCliSession.authenticated,
  modelVerification: kind == AgentCliKind.claudeCode
      ? AgentModelVerification.cliOnly
      : AgentModelVerification.accountVerified,
  models: kind == AgentCliKind.claudeCode
      ? const <String>['sonnet']
      : const <String>['gpt-5.4'],
  guidance: 'Safe catalog.',
);

ProjectSelection _project(String id, bool available) => ProjectSelection(
  record: ProjectRecord(
    id: id,
    name: 'Project $id',
    normalizedName: 'project-$id',
    folderPath: 'C:\\projects\\$id',
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
    deletedAt: null,
  ),
  availability: available
      ? ProjectAvailability.available
      : ProjectAvailability.missing,
  remediation: available ? '' : 'Restore the folder.',
);

final class _Repository implements WorkflowRepository {
  int nextId = 0;
  final definitions = <WorkflowDefinition>[];
  int saveCalls = 0;
  @override
  Future<WorkflowDefinition?> findById(String id) async =>
      definitions.where((e) => e.id == id).firstOrNull;
  @override
  Future<List<WorkflowDefinition>> list() async => List.of(definitions);
  @override
  Future<WorkflowRepositorySaveResult> save({
    required WorkflowDefinition definition,
    required int? expectedRevision,
  }) async {
    saveCalls++;
    definitions.removeWhere((value) => value.id == definition.id);
    definitions.add(definition);
    return WorkflowRepositorySaved(definition);
  }
}

final class _Readiness implements ProjectExecutionReadinessReader {
  final values = <String, ProjectExecutionAvailability>{};
  Object? throwOnRead;
  @override
  Future<ProjectExecutionAvailability> availability(String projectId) async {
    if (throwOnRead case final error?) throw error;
    return values[projectId] ?? ProjectExecutionAvailability.available;
  }
}

ProjectRecord _deletedProject(String id) => ProjectRecord(
  id: id,
  name: 'Project $id',
  normalizedName: 'project-$id',
  folderPath: r'C:\must-not-be-read',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  deletedAt: DateTime.utc(2026, 8, 6),
);

WorkflowDefinition _definition({List<String> projectIds = const []}) =>
    WorkflowDefinition(
      id: 'workflow-id',
      revision: 3,
      kind: WorkflowKind.reusable,
      name: 'Release',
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
          cli: 'codex',
          model: 'gpt-5.4',
        ),
        WorkflowStep(
          id: 'execute',
          position: 1,
          kind: WorkflowStepKind.execute,
          name: 'Execute',
          cli: 'codex',
          model: 'gpt-5.4',
        ),
      ],
      projectIds: projectIds,
    );
