import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/features/delivery/domain/delivery_record.dart';
import 'package:maestro/features/delivery/presentation/delivery_controller.dart';
import 'package:maestro/features/delivery/presentation/delivery_panel.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('GivenCompletedDelivery_WhenRendered_ThenEvidenceIsVisible', (
    tester,
  ) async {
    final repository = _Repository()..record = _record();
    await tester.pumpWidget(
      MaterialApp(
        home: DeliveryPanel(
          runId: 'run-1',
          createController: () => DeliveryController(repository: repository),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('delivery-section')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('delivery-section')),
        matching: find.byType(Card),
      ),
      findsNothing,
    );
    expect(find.byKey(const Key('delivery-pr-url')), findsOneWidget);
    expect(find.byKey(const Key('delivery-review')), findsOneWidget);
    expect(find.byKey(const Key('delivery-merge-commit')), findsOneWidget);
    expect(find.textContaining('completed'), findsOneWidget);
  });

  testWidgets('GivenTheDelivery_WhenDrawn_ThenItsBarIsASectionBarOf36Pixels', (
    tester,
  ) async {
    await _pump(tester, _Repository());

    final bar = find.ancestor(
      of: find.text('Delivery'),
      matching: find.byType(MaestroSectionBar),
    );
    expect(bar, findsOneWidget);
    expect(tester.getSize(bar).height, 36);
  });

  testWidgets('GivenAMergedDelivery_WhenShown_ThenItsMergeCommitIsInMono', (
    tester,
  ) async {
    await _pump(tester, _Repository()..record = _record());

    final line = tester.widget<RichText>(
      find.descendant(
        of: find.byKey(const Key('delivery-merge-commit')),
        matching: find.byType(RichText),
      ),
    );
    final mono = <String>[];
    line.text.visitChildren((span) {
      if (span is TextSpan &&
          span.style?.fontFamily == BifrostTextStyles.mono.fontFamily) {
        mono.add(span.text!);
      }
      return true;
    });
    expect(line.text.toPlainText(), 'Merge commit: merge');
    expect(mono, <String>['merge']);
  });

  for (final (name, record, failing, tone)
      in <(String, DeliveryRecord?, bool, BifrostTone)>[
        ('NoEvidence', null, false, BifrostTone.neutral),
        ('AMergedDelivery', _record(), false, BifrostTone.success),
        (
          'RequestedChanges',
          _record(
            completed: false,
            review: DeliveryReviewOutcome.requestedChanges,
          ),
          false,
          BifrostTone.warning,
        ),
        (
          'AnOpenDelivery',
          _record(completed: false),
          false,
          BifrostTone.warning,
        ),
        ('EvidenceThatCannotBeRead', null, true, BifrostTone.error),
      ]) {
    testWidgets(
      'Given${name}_WhenShown_ThenTheStatusHasItsTonesIconAndIsAnnounced',
      (tester) async {
        await _pump(
          tester,
          _Repository()
            ..record = record
            ..failing = failing,
        );

        final status = find.byKey(const Key('delivery-status'));
        final feedback = find.ancestor(
          of: status,
          matching: find.byType(MaestroFeedback),
        );
        expect(feedback, findsOneWidget);
        expect(tester.widget<MaestroFeedback>(feedback).tone, tone);
        expect(
          tester.getSemantics(status).flagsCollection.isLiveRegion,
          isTrue,
        );
      },
    );
  }
}

Future<void> _pump(WidgetTester tester, _Repository repository) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: maestroTheme(Brightness.light),
      home: DeliveryPanel(
        runId: 'run-1',
        createController: () => DeliveryController(repository: repository),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

DeliveryRecord _record({
  bool completed = true,
  DeliveryReviewOutcome review = DeliveryReviewOutcome.approved,
}) => DeliveryRecord(
  runId: 'run-1',
  repository: 'acme/app',
  issueNumber: 7,
  branchName: 'feature/7',
  headCommit: 'head',
  pullRequestNumber: 7,
  pullRequestUrl: 'https://github.com/acme/app/pull/7',
  reviewerIdentity: 'reviewer',
  reviewOutcome: review,
  findings: const <String>[],
  mergeCommit: 'merge',
  issueClosed: true,
  branchDeleted: true,
  failureCode: null,
  remediation: null,
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  completedAt: completed ? DateTime.utc(2026) : null,
);

final class _Repository implements DeliveryRecordRepository {
  DeliveryRecord? record;
  bool failing = false;
  @override
  Future<DeliveryRecord?> findByRunId(String runId) async =>
      failing ? throw StateError('read') : record;
  @override
  Future<void> save(DeliveryRecord record) async {}
}
