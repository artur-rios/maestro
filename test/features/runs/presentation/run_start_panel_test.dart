import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/features/projects/domain/project_models.dart';
import 'package:maestro/features/runs/application/run_interruption_reconciler.dart';
import 'package:maestro/features/runs/application/run_orchestrator.dart';
import 'package:maestro/features/runs/application/start_isolated_run.dart';
import 'package:maestro/features/runs/domain/run_models.dart';
import 'package:maestro/features/runs/presentation/run_start_controller.dart';
import 'package:maestro/features/runs/presentation/run_start_panel.dart';
import 'package:maestro/features/workflows/domain/workflow_models.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('GivenDesktopRunForm_WhenRendered_ThenItsContentIsConstrained', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = RunStartController(
      actorId: 'actor-1',
      project: _project(),
      loadWorkflows: () async => <WorkflowDefinition>[_workflow()],
      starter: (_) async => const RunStartRejected(
        code: 'unused',
        message: 'unused',
        remediation: 'unused',
      ),
      execute: (_) async {},
      events: RunSummaryEvents(),
      statusFor: (_) async => null,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RunStartPanel(createController: () => controller)),
      ),
    );
    await tester.pumpAndSettle();

    final section = find.byKey(const Key('run-start-section'));
    expect(section, findsOneWidget);
    expect(
      find.descendant(of: section, matching: find.byType(Card)),
      findsNothing,
    );
    expect(tester.getSize(section).width, lessThanOrEqualTo(640));
    expect(
      tester.getTopLeft(find.byKey(const Key('run-delivery-mode'))).dy,
      tester.getTopLeft(find.byKey(const Key('run-branch-type'))).dy,
    );
    expect(
      tester.getSize(find.byKey(const Key('start-run'))).width,
      lessThan(tester.getSize(section).width),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('run-workflow'))).dy -
          tester.getBottomLeft(find.byType(Divider).first).dy,
      closeTo(16, 0.01),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('run-work-item'))).dy -
          tester.getBottomLeft(find.byKey(const Key('run-workflow'))).dy,
      closeTo(12, 0.01),
    );
    expect(
      tester.getTopLeft(find.byKey(const Key('start-run'))).dy -
          tester.getBottomLeft(find.byKey(const Key('run-delivery-mode'))).dy,
      closeTo(16, 0.01),
    );
  });

  testWidgets(
    'GivenBranchTypeChoices_WhenOpened_ThenEachShowsTheBranchPrefixItIsDeliveredOn',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = RunStartController(
        actorId: 'actor-1',
        project: _project(),
        loadWorkflows: () async => <WorkflowDefinition>[_workflow()],
        starter: (_) async => const RunStartRejected(
          code: 'unused',
          message: 'unused',
          remediation: 'unused',
        ),
        execute: (_) async {},
        events: RunSummaryEvents(),
        statusFor: (_) async => null,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RunStartPanel(createController: () => controller),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('run-branch-type')));
      await tester.pumpAndSettle();

      expect(find.text('feature'), findsWidgets);
      expect(find.text('fix'), findsOneWidget);
      expect(find.text('refactor (feature/)'), findsOneWidget);
      expect(find.text('hotfix (fix/)'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenNarrowRunForm_WhenRendered_ThenItUsesAvailableWidthWithoutOverflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final controller = RunStartController(
        actorId: 'actor-1',
        project: _project(),
        loadWorkflows: () async => <WorkflowDefinition>[_workflow()],
        starter: (_) async => const RunStartRejected(
          code: 'unused',
          message: 'unused',
          remediation: 'unused',
        ),
        execute: (_) async {},
        events: RunSummaryEvents(),
        statusFor: (_) async => null,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: RunStartPanel(createController: () => controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const Key('run-start-section'))).width,
        lessThanOrEqualTo(360),
      );
      expect(
        tester.getTopLeft(find.byKey(const Key('run-branch-type'))).dy,
        greaterThan(
          tester.getTopLeft(find.byKey(const Key('run-delivery-mode'))).dy,
        ),
      );
    },
  );

  testWidgets(
    'GivenUseCaseWorkflow_WhenStartFails_ThenSpecificFieldsAndEnteredValueRemainVisible',
    (tester) async {
      final controller = RunStartController(
        actorId: 'actor-1',
        project: _project(),
        loadWorkflows: () async => <WorkflowDefinition>[_workflow()],
        starter: (_) async => const RunStartRejected(
          code: 'run.git.dirty',
          message: 'Source has uncommitted changes.',
          remediation: 'Commit or explicitly discard them, then retry.',
        ),
        execute: (_) async {},
        events: RunSummaryEvents(),
        statusFor: (_) async => null,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RunStartPanel(createController: () => controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('run-work-item')), 'UC-06');
      await tester.tap(find.byKey(const Key('start-run')));
      await tester.pumpAndSettle();

      expect(find.text('Use-case identifier'), findsOneWidget);
      expect(find.text('supervised'), findsOneWidget);
      expect(find.text('feature'), findsOneWidget);
      expect(
        find.textContaining('Source has uncommitted changes.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Commit or explicitly discard'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const Key('run-work-item')))
            .controller!
            .text,
        'UC-06',
      );
      expect(
        tester
                .getTopLeft(
                  find.textContaining('Source has uncommitted changes.'),
                )
                .dy -
            tester.getBottomLeft(find.byKey(const Key('start-run'))).dy,
        closeTo(8, 0.01),
      );
    },
  );

  testWidgets(
    'GivenInterruptedRun_WhenPanelShown_ThenExactRecoveryActionsRenderAndStaleSelectionIsReported',
    (tester) async {
      final offer = RunRecoveryOffer(
        runId: 'interrupted-run',
        projectId: 'project-1',
        interruptedAttemptId: 'attempt-1',
        evidenceUpdatedAt: DateTime.utc(2026, 8, 6, 13),
        actions: const <RecoveryAction>{
          RecoveryAction.rerunStepFresh,
          RecoveryAction.restartWorkflow,
        },
      );
      final controller = RunStartController(
        actorId: 'actor-1',
        project: _project(),
        loadWorkflows: () async => <WorkflowDefinition>[_workflow()],
        starter: (_) async => const RunStartRejected(
          code: 'unused',
          message: 'unused',
          remediation: 'unused',
        ),
        execute: (_) async {},
        events: RunSummaryEvents(),
        statusFor: (_) async => null,
        recoveryOffers: <RunRecoveryOffer>[offer],
        selectRecovery: (_, _) async => throw StateError('stale'),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RunStartPanel(createController: () => controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Interrupted run interrupted-run'), findsOneWidget);
      expect(find.text('Retry with preserved context'), findsNothing);
      expect(find.text('Rerun step fresh'), findsOneWidget);
      expect(find.text('Restart workflow'), findsOneWidget);
      await tester.tap(find.text('Restart workflow'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Recovery evidence changed'), findsOneWidget);
      expect(find.text('Interrupted run interrupted-run'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAcceptedSilentRun_WhenPanelShown_ThenRunningStatusAndCurrentSnapshotStepAreVisible',
    (tester) async {
      final completion = Completer<void>();
      final controller = RunStartController(
        actorId: 'actor-1',
        project: _project(),
        loadWorkflows: () async => <WorkflowDefinition>[_workflow()],
        starter: (_) async => const RunStartAccepted(
          runId: 'run-silent',
          branchName: 'feature/run-silent',
          worktreePath: 'worktree-silent',
        ),
        execute: (_) => completion.future,
        events: RunSummaryEvents(),
        statusFor: (_) async => null,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: RunStartPanel(createController: () => controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('run-work-item')), 'UC-06');
      await tester.tap(find.byKey(const Key('start-run')));
      await tester.pump();

      expect(find.text('Run run-silent · running'), findsOneWidget);
      expect(find.text('Current step: Execute'), findsOneWidget);
      completion.complete();
      await tester.pump();
    },
  );

  testWidgets(
    'GivenAcceptedRun_WhenTheHostingWorkspaceRebuilds_ThenTheRunRemainsVisible',
    (tester) async {
      final completion = Completer<void>();
      addTearDown(() {
        if (!completion.isCompleted) completion.complete();
      });
      var built = 0;
      RunStartController createController() {
        built++;
        return RunStartController(
          actorId: 'actor-1',
          project: _project(),
          loadWorkflows: () async => <WorkflowDefinition>[_workflow()],
          starter: (_) async => const RunStartAccepted(
            runId: 'run-visible',
            branchName: 'feature/run-visible',
            worktreePath: 'worktree-visible',
          ),
          execute: (_) => completion.future,
          events: RunSummaryEvents(),
          statusFor: (_) async => null,
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: _RebuildableHost(
                child: () => RunStartPanel(
                  key: const ValueKey<String>('run-start-project-1'),
                  createController: createController,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('run-work-item')), 'UC-06');
      await tester.tap(find.byKey(const Key('start-run')));
      await tester.pump();
      expect(find.text('Run run-visible · running'), findsOneWidget);

      tester
          .state<_RebuildableHostState>(find.byType(_RebuildableHost))
          .rebuild();
      await tester.pump();

      expect(find.text('Run run-visible · running'), findsOneWidget);
      expect(find.text('Current step: Execute'), findsOneWidget);
      expect(built, 1);
    },
  );

  testWidgets('GivenTheRunForm_WhenDrawn_ThenItsBarIsASectionBarOf36Pixels', (
    tester,
  ) async {
    await _pump(tester, _controller());

    final bar = find.ancestor(
      of: find.text('Start workflow run'),
      matching: find.byType(MaestroSectionBar),
    );
    expect(bar, findsOneWidget);
    expect(tester.getSize(bar).height, 36);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenInterruptedRunsInThe${brightness.name}Theme_WhenOffered_ThenEachIsAnEvenBoxWithItsTonesIcon',
      (tester) async {
        final theme = maestroTheme(brightness);
        final info = theme.extension<BifrostColors>()!.info;
        await _pump(
          tester,
          _controller(offers: <RunRecoveryOffer>[_offer('a'), _offer('b')]),
          theme: theme,
        );

        final boxes = <Rect>[];
        for (final id in <String>['a', 'b']) {
          final words = find.text('Interrupted run $id');
          final feedback = find.ancestor(
            of: words,
            matching: find.byType(MaestroFeedback),
          );
          expect(feedback, findsOneWidget);
          expect(
            tester.widget<MaestroFeedback>(feedback).tone,
            BifrostTone.info,
          );
          expect(
            find.descendant(
              of: feedback,
              matching: find.widgetWithText(OutlinedButton, 'Rerun step fresh'),
            ),
            findsOneWidget,
          );
          final box = find
              .ancestor(of: feedback, matching: find.byType(DecoratedBox))
              .first;
          boxes.add(tester.getRect(box));
          final look =
              tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
          expect(look.color, isNull, reason: 'the page shows through');
          expect(look.border, Border.all(color: info));
          expect(look.borderRadius, BorderRadius.circular(BifrostRadius.field));
          final spans = _spansOf(tester, words);
          expect(spans.map((span) => span.$1), <String>[
            'Interrupted run ',
            id,
          ]);
          expect(spans.last.$2.fontFamily, BifrostTextStyles.mono.fontFamily);
          expect(
            spans.first.$2.fontFamily,
            isNot(BifrostTextStyles.mono.fontFamily),
          );
        }
        final top = tester.getBottomLeft(find.byType(Divider).first).dy;
        expect(boxes.first.top - top, 16);
        expect(boxes.last.top - boxes.first.bottom, 12);
        expect(
          tester.getTopLeft(find.byKey(const Key('run-workflow'))).dy -
              boxes.last.bottom,
          12,
        );
      },
    );
  }

  testWidgets(
    'GivenARefusedStart_WhenReported_ThenItIsAnErrorWithItsIconAndAnnounced',
    (tester) async {
      await _pump(tester, _controller());
      await tester.enterText(find.byKey(const Key('run-work-item')), 'UC-06');
      await tester.tap(find.byKey(const Key('start-run')));
      await tester.pumpAndSettle();

      final words = find.textContaining('Source has uncommitted changes.');
      final feedback = find.ancestor(
        of: words,
        matching: find.byType(MaestroFeedback),
      );
      expect(feedback, findsOneWidget);
      expect(tester.widget<MaestroFeedback>(feedback).tone, BifrostTone.error);
      expect(tester.getSemantics(words).flagsCollection.isLiveRegion, isTrue);
    },
  );

  testWidgets(
    'GivenAStartedRun_WhenListed_ThenItsStatusHasAnIconAndItsIdentifiersAreMono',
    (tester) async {
      final completion = Completer<void>();
      final theme = maestroTheme(Brightness.light);
      await _pump(
        tester,
        _controller(
          result: const RunStartAccepted(
            runId: 'run-9',
            branchName: 'feature/run-9',
            worktreePath: '/worktrees/run-9',
          ),
          execute: (_) => completion.future,
        ),
        theme: theme,
      );
      await tester.enterText(find.byKey(const Key('run-work-item')), 'UC-06');
      await tester.tap(find.byKey(const Key('start-run')));
      await tester.pump();

      final title = find.text('Run run-9 · running');
      final icon = find.descendant(
        of: find.ancestor(of: title, matching: find.byType(ListTile)),
        matching: find.byType(Icon),
      );
      expect(icon, findsOneWidget);
      expect(
        tester.widget<Icon>(icon).color,
        theme.extension<BifrostColors>()!.text,
      );
      final mono = BifrostTextStyles.mono.fontFamily;
      expect(
        <(String, bool)>[
          for (final (text, style) in _spansOf(tester, title))
            (text, style.fontFamily == mono),
        ],
        <(String, bool)>[
          ('Run ', false),
          ('run-9', true),
          (' · running', false),
        ],
      );
      for (final text in <String>['feature/run-9', '/worktrees/run-9']) {
        final line = find.widgetWithText(SelectableText, text);
        expect(
          tester.widget<SelectableText>(line).style?.fontFamily,
          mono,
          reason: text,
        );
        expect(
          tester.getTopLeft(find.text(text)).dx,
          tester.getTopLeft(title).dx,
          reason: '$text stands under the title',
        );
      }
      completion.complete();
      await tester.pump();
    },
  );

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenALongWorkflowNameAndTextAt${scale}TimesItsSize_WhenTheFormIsInTheSmallestPane_ThenNothingOverflows',
      (tester) async {
        // The pane of a project's page in the smallest window, 900 wide.
        tester.view.physicalSize = const Size(564, 3000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _pump(
          tester,
          _controller(
            offers: <RunRecoveryOffer>[_offer('interrupted-run')],
            workflow: _workflow(
              name: 'Delivery with a review by two people and a release',
            ),
          ),
        );

        expect(tester.takeException(), isNull);
      },
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  RunStartController controller, {
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? maestroTheme(Brightness.light),
      home: Scaffold(
        body: SingleChildScrollView(
          child: RunStartPanel(createController: () => controller),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

RunStartController _controller({
  List<RunRecoveryOffer> offers = const <RunRecoveryOffer>[],
  WorkflowDefinition? workflow,
  RunStartResult result = const RunStartRejected(
    code: 'run.git.dirty',
    message: 'Source has uncommitted changes.',
    remediation: 'Commit or explicitly discard them, then retry.',
  ),
  Future<void> Function(String runId)? execute,
}) => RunStartController(
  actorId: 'actor-1',
  project: _project(),
  loadWorkflows: () async => <WorkflowDefinition>[workflow ?? _workflow()],
  starter: (_) async => result,
  execute: execute ?? (_) async {},
  events: RunSummaryEvents(),
  statusFor: (_) async => null,
  recoveryOffers: offers,
  selectRecovery: (_, _) async => throw StateError('stale'),
);

RunRecoveryOffer _offer(String runId) => RunRecoveryOffer(
  runId: runId,
  projectId: 'project-1',
  interruptedAttemptId: 'attempt-$runId',
  evidenceUpdatedAt: DateTime.utc(2026, 8, 6, 13),
  actions: RecoveryAction.values.toSet(),
);

/// The pieces of [text], each with the style it is drawn in.
List<(String, TextStyle)> _spansOf(WidgetTester tester, Finder text) {
  final pieces = <(String, TextStyle)>[];
  void visit(InlineSpan span, TextStyle inherited) {
    if (span is! TextSpan) return;
    final style = inherited.merge(span.style);
    if (span.text case final words?) pieces.add((words, style));
    for (final child in span.children ?? const <InlineSpan>[]) {
      visit(child, style);
    }
  }

  visit(
    tester
        .widget<RichText>(
          find.descendant(of: text, matching: find.byType(RichText)).first,
        )
        .text,
    const TextStyle(),
  );
  return pieces;
}

/// Mirrors a workspace that rebuilds its children on unrelated state changes.
final class _RebuildableHost extends StatefulWidget {
  const _RebuildableHost({required this.child});

  final Widget Function() child;

  @override
  State<_RebuildableHost> createState() => _RebuildableHostState();
}

final class _RebuildableHostState extends State<_RebuildableHost> {
  void rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) => widget.child();
}

ProjectRecord _project() => ProjectRecord(
  id: 'project-1',
  name: 'Maestro',
  normalizedName: 'maestro',
  folderPath: r'C:\source\maestro',
  createdAt: DateTime.utc(2026, 8, 6),
  updatedAt: DateTime.utc(2026, 8, 6),
  deletedAt: null,
);

WorkflowDefinition _workflow({String name = 'Delivery'}) => WorkflowDefinition(
  id: 'workflow-1',
  revision: 1,
  kind: WorkflowKind.reusable,
  name: name,
  unitType: WorkItemType.useCase,
  supervisedDelivery: true,
  createdAt: DateTime.utc(2026, 8, 6),
  updatedAt: DateTime.utc(2026, 8, 6),
  steps: const <WorkflowStep>[
    WorkflowStep(
      id: 'step-1',
      position: 0,
      kind: WorkflowStepKind.execute,
      name: 'Execute',
      cli: 'codex',
      model: 'gpt-5',
    ),
  ],
  projectIds: const <String>['project-1'],
);
