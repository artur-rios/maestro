import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/core/storage/database/maestro_database.dart';
import 'package:maestro/features/history/data/drift_history_repository.dart';
import 'package:maestro/features/history/data/retention_service.dart';
import 'package:maestro/features/history/presentation/history_controller.dart';
import 'package:maestro/features/history/presentation/history_panel.dart';
import 'package:maestro/features/history/presentation/storage_limit_mb.dart';
import 'package:maestro/features/runs/domain/run_models.dart';
import 'package:maestro/features/runs/presentation/run_status_icon.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'GivenDesktopHistoryForm_WhenRendered_ThenItsContentIsConstrained',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = MaestroDatabase(NativeDatabase.memory());
      addTearDown(database.close);

      await tester.pumpWidget(_host(database));
      await tester.pumpAndSettle();

      final section = find.byKey(const Key('history-section'));
      expect(section, findsOneWidget);
      expect(
        find.descendant(of: section, matching: find.byType(Card)),
        findsNothing,
      );
      expect(tester.getSize(section).width, lessThanOrEqualTo(640));
    },
  );

  testWidgets(
    'GivenNarrowHistoryForm_WhenRendered_ThenItUsesAvailableWidthWithoutOverflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final database = MaestroDatabase(NativeDatabase.memory());
      addTearDown(database.close);

      await tester.pumpWidget(_host(database));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byKey(const Key('history-section'))).width,
        lessThanOrEqualTo(360),
      );
    },
  );

  testWidgets(
    'GivenRetentionService_WhenHistoryOpens_ThenUserCanSaveSafePolicy',
    (tester) async {
      final database = MaestroDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await tester.pumpWidget(_host(database));

      expect(find.text('Retention settings'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('retention-days')), '45');
      await tester.enterText(
        find.byKey(const Key('retention-storage-limit')),
        '1024',
      );
      await tester.tap(find.text('Save and apply retention'));
      await tester.pumpAndSettle();

      final values = await database.select(database.settings).get();
      expect(
        values.map((setting) => setting.value),
        containsAll(<String>['45', '1024000000']),
      );
    },
  );

  testWidgets(
    'GivenASavedPolicy_WhenTheHistoryPanelReopens_ThenTheFormShowsIt',
    (tester) async {
      // Seeding the fields with constants hid the saved policy and let a
      // careless re-save revert it (UC-13).
      final database = MaestroDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await RetentionService(
        database: database,
        clock: DateTime.now,
        newId: () => 'seed-audit',
      ).savePolicy(
        actorId: 'user-1',
        policy: const RetentionPolicy(
          retentionDays: 7,
          storageLimitBytes: 5242880,
        ),
      );

      await tester.pumpWidget(_host(database));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(find.byKey(const Key('retention-days'))),
        isA<TextField>().having(
          (field) => field.controller?.text,
          'retention days',
          '7',
        ),
      );
      expect(
        tester.widget<TextField>(
          find.byKey(const Key('retention-storage-limit')),
        ),
        isA<TextField>().having(
          (field) => field.controller?.text,
          'storage limit',
          StorageLimitMb.formatBytes(5242880),
        ),
      );
    },
  );

  testWidgets(
    'GivenRetentionSettings_WhenRendered_ThenTitleFieldsAndActionsHaveReadableSpacing',
    (tester) async {
      final database = MaestroDatabase(NativeDatabase.memory());
      addTearDown(database.close);
      await tester.pumpWidget(_host(database));
      await tester.pumpAndSettle();

      final title = find.text('Retention settings');
      final days = find.byKey(const Key('retention-days'));
      final storage = find.byKey(const Key('retention-storage-limit'));
      final save = find.widgetWithText(TextButton, 'Save and apply retention');
      final search = find.widgetWithText(TextField, 'Search history');

      expect(
        tester.getTopLeft(days).dy - tester.getBottomLeft(title).dy,
        closeTo(16, 0.01),
      );
      expect(
        tester.getTopLeft(storage).dy - tester.getBottomLeft(days).dy,
        closeTo(12, 0.01),
      );
      expect(
        tester.getTopLeft(save).dy - tester.getBottomLeft(storage).dy,
        closeTo(16, 0.01),
      );
      expect(
        tester.getTopLeft(search).dy - tester.getBottomLeft(save).dy,
        closeTo(16, 0.01),
      );
    },
  );

  testWidgets(
    'GivenPastRuns_WhenListed_ThenEachHasItsStatussIconAndItsIdIsMono',
    (tester) async {
      final database = await _open(
        tester,
        seed: (database) async {
          await _seedRun(database, _runId, RunStatus.failed);
          await _seedRun(database, 'run-ok', RunStatus.succeeded);
        },
      );
      addTearDown(database.close);

      final bar = find.widgetWithText(MaestroSectionBar, 'History and audit');
      expect(tester.getSize(bar).height, 36);
      for (final (id, status) in const <(String, RunStatus)>[
        (_runId, RunStatus.failed),
        ('run-ok', RunStatus.succeeded),
      ]) {
        final row = find.widgetWithText(ListTile, id);
        expect(
          tester
              .widget<RunStatusIcon>(
                find.descendant(of: row, matching: find.byType(RunStatusIcon)),
              )
              .status,
          status,
        );
        expect(
          find.descendant(of: row, matching: find.text(status.name)),
          findsOneWidget,
        );
        expect(_fontOf(tester, find.text(id)), _mono);
      }
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenARunsEvidenceInThe${brightness.name}Theme_WhenOpened_ThenItsJsonAndItsLogsAreMonoInPanesAndSelectable',
      (tester) async {
        final theme = maestroTheme(brightness);
        final database = await _open(
          tester,
          theme: theme,
          seed: (database) => _seedRun(database, _runId, RunStatus.failed),
        );
        addTearDown(database.close);
        await tester.tap(find.text('Run $_runId'));
        await tester.pumpAndSettle();

        final colors = theme.extension<BifrostColors>()!;
        for (final text in <String>[_snapshot, 'first line', 'second line']) {
          final line = find.widgetWithText(SelectableText, text);
          expect(line, findsOneWidget, reason: text);
          expect(
            tester.widget<SelectableText>(line).style?.fontFamily,
            _mono,
            reason: text,
          );
          final pane = tester.widget<DecoratedBox>(
            find.ancestor(of: line, matching: find.byType(DecoratedBox)).first,
          );
          final decoration = pane.decoration as BoxDecoration;
          expect(decoration.color, colors.surface, reason: text);
          expect(
            decoration.borderRadius,
            BorderRadius.circular(BifrostRadius.field),
            reason: text,
          );
        }
        expect(find.text('failed · $_runId-attempt'), findsOneWidget);
        expect(find.text('run.started · success'), findsOneWidget);
      },
    );
  }

  testWidgets('GivenDiagnostics_WhenListed_ThenTheirLinesAreMonoInAPane', (
    tester,
  ) async {
    // In the light theme a pane has the page's own colour.
    final database = await _open(
      tester,
      seed: _seedDiagnostics,
      theme: maestroTheme(Brightness.dark),
    );
    addTearDown(database.close);

    expect(find.byKey(const Key('diagnostics-section')), findsOneWidget);
    final line = find.byWidgetPredicate(
      (widget) =>
          widget is SelectableText &&
          (widget.data?.endsWith('a diagnostic line') ?? false),
    );
    expect(line, findsOneWidget);
    expect(tester.widget<SelectableText>(line).style?.fontFamily, _mono);
    final pane = tester.widget<DecoratedBox>(
      find.ancestor(of: line, matching: find.byType(DecoratedBox)).first,
    );
    final decoration = pane.decoration as BoxDecoration;
    expect(decoration.color, BifrostColors.of(tester.element(line)).surface);
    expect(decoration.borderRadius, BorderRadius.circular(BifrostRadius.field));
  });

  testWidgets(
    'GivenRetentionSettings_WhenSavedAndThenRefused_ThenTheMessageHasItsTonesIcon',
    (tester) async {
      final database = await _open(tester);
      addTearDown(database.close);
      final save = find.text('Save and apply retention');

      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(_onlyTone(tester), BifrostTone.success);

      await tester.enterText(find.byKey(const Key('retention-days')), '0');
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(_onlyTone(tester), BifrostTone.error);

      await tester.enterText(
        find.byKey(const Key('retention-storage-limit')),
        'much',
      );
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(_onlyTone(tester), BifrostTone.error);
    },
  );

  testWidgets(
    'GivenHistoryThatCannotBeRead_WhenShown_ThenTheFailureHasItsIcon',
    (tester) async {
      final database = await _open(
        tester,
        seed: (database) => database.customStatement(
          'ALTER TABLE workflow_runs RENAME TO workflow_runs_gone',
        ),
      );
      addTearDown(database.close);

      expect(
        find.descendant(
          of: find.byType(MaestroFeedback),
          matching: find.textContaining('History could not be loaded'),
        ),
        findsOneWidget,
      );
      expect(_onlyTone(tester), BifrostTone.error);
    },
  );

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenLongIdsAndTextAt${scale}TimesItsSize_WhenEvidenceIsReadInTheSmallestPane_ThenNothingOverflows',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final database = await _open(
          tester,
          seed: (database) async {
            await _seedRun(database, _runId, RunStatus.failed);
            await _seedDiagnostics(database);
          },
        );
        addTearDown(database.close);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Run $_runId'));
        await tester.pumpAndSettle();

        expect(find.text('Immutable run evidence'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
}

/// An id as the application makes them: 36 characters.
const String _runId = '0f8fad5b-d9cb-469f-a165-70867728950e';
const String _snapshot = '{"workflow":"Release","revision":3}';
final String? _mono = BifrostTextStyles.mono.fontFamily;

String? _fontOf(WidgetTester tester, Finder text) => tester
    .widget<RichText>(
      find.descendant(of: text, matching: find.byType(RichText)).first,
    )
    .text
    .style
    ?.fontFamily;

BifrostTone _onlyTone(WidgetTester tester) =>
    tester.widget<MaestroFeedback>(find.byType(MaestroFeedback)).tone;

/// The panel over a database [seed] fills, as wide as the pane of a project's
/// page in the smallest window, 900 wide, and scrolled by its page.
Future<MaestroDatabase> _open(
  WidgetTester tester, {
  Future<void> Function(MaestroDatabase database)? seed,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = const Size(564, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final database = MaestroDatabase(NativeDatabase.memory());
  await seed?.call(database);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? maestroTheme(Brightness.light),
      home: Scaffold(body: ListView(children: <Widget>[_panel(database)])),
    ),
  );
  await tester.pumpAndSettle();
  return database;
}

Future<void> _seedDiagnostics(MaestroDatabase database) {
  final text = utf8.encode('a diagnostic line');
  final compressed = Uint8List.fromList(gzip.encode(text));
  return database
      .into(database.diagnosticLogSegments)
      .insert(
        DiagnosticLogSegmentsCompanion.insert(
          id: 'diagnostic',
          sequenceStart: 0,
          sequenceEnd: 0,
          compressedBytes: compressed,
          originalByteLength: text.length,
          compressedByteLength: compressed.length,
          createdAt: Value<DateTime>(_at),
        ),
      );
}

final DateTime _at = DateTime.utc(2026, 8, 6);

/// The run [id] with a snapshot, an attempt, two log segments and an event.
Future<void> _seedRun(
  MaestroDatabase database,
  String id,
  RunStatus status,
) async {
  await database
      .into(database.workflowRuns)
      .insert(
        WorkflowRunsCompanion.insert(
          id: id,
          label: 'Run $id',
          status: status.name,
          currentStepPosition: 0,
          createdAt: _at,
          updatedAt: _at,
        ),
      );
  await database
      .into(database.runSnapshots)
      .insert(
        RunSnapshotsCompanion.insert(
          runId: id,
          schemaVersion: 1,
          canonicalPayload: _snapshot,
          createdAt: _at,
        ),
      );
  await database
      .into(database.runSnapshotSteps)
      .insert(
        RunSnapshotStepsCompanion.insert(
          id: '$id-step',
          runId: id,
          sourceWorkflowStepId: 'execute',
          position: 0,
          kind: 'execute',
          name: 'Execute',
          configuration: '{}',
        ),
      );
  await database
      .into(database.runAttempts)
      .insert(
        RunAttemptsCompanion.insert(
          id: '$id-attempt',
          runId: id,
          snapshotStepId: '$id-step',
          attemptNumber: 1,
          status: 'failed',
          startedAt: _at,
        ),
      );
  for (final (index, line) in const <String>[
    'first line',
    'second line',
  ].indexed) {
    final bytes = utf8.encode(line);
    await database
        .into(database.runLogSegments)
        .insert(
          RunLogSegmentsCompanion.insert(
            id: '$id-log-$index',
            runId: id,
            attemptId: '$id-attempt',
            snapshotStepId: '$id-step',
            sequence: index,
            channel: 'stdout',
            bytes: Uint8List.fromList(bytes),
            originalByteLength: bytes.length,
            createdAt: _at,
          ),
        );
  }
  await database
      .into(database.auditEvents)
      .insert(
        AuditEventsCompanion.insert(
          id: '$id-audit',
          actorId: 'user-1',
          action: 'run.started',
          target: id,
          outcome: 'success',
          occurredAt: _at,
          details: '{}',
        ),
      );
}

Widget _host(MaestroDatabase database) => MaterialApp(home: _panel(database));

Widget _panel(MaestroDatabase database) => HistoryPanel(
  actorId: 'user-1',
  retentionService: RetentionService(
    database: database,
    clock: () => _at,
    newId: () => 'audit-1',
  ),
  createController: () =>
      HistoryController(repository: DriftHistoryRepository(database)),
);
