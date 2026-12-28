import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_empty_note.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/app/workbench_inspector_model.dart';
import 'package:maestro/features/foundation/domain/foundation_status.dart';
import 'package:maestro/features/foundation/presentation/foundation_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'GivenPublisherReplaced_WhenSnapshotUnchanged_ThenNewPublisherIsNotified',
    (tester) async {
      final first = <WorkbenchInspectorSnapshot>[];
      final second = <WorkbenchInspectorSnapshot>[];
      final report = FoundationReport(const <FoundationCheck>[]);

      await tester.pumpWidget(
        MaterialApp(
          home: FoundationReportView(
            report: report,
            onInspectorChanged: first.add,
          ),
        ),
      );
      await tester.pump();
      await tester.pumpWidget(
        MaterialApp(
          home: FoundationReportView(
            report: report,
            onInspectorChanged: second.add,
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('foundation-section')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('foundation-section')),
          matching: find.byType(Card),
        ),
        findsNothing,
      );
      expect(first, hasLength(1));
      expect(second, hasLength(1));
    },
  );

  testWidgets(
    'GivenDegradedReport_WhenRendered_ThenInspectorPublishesDegradedProbe',
    (tester) async {
      final snapshots = <WorkbenchInspectorSnapshot>[];
      await tester.pumpWidget(
        MaterialApp(
          home: FoundationReportView(
            report: FoundationReport(<FoundationCheck>[
              const FoundationCheck(
                id: 'storage',
                health: FoundationHealth.ready,
                message: 'Storage ready',
              ),
              const FoundationCheck(
                id: 'codex',
                health: FoundationHealth.degraded,
                message: 'Codex is not authenticated',
                remediation: 'Sign in to Codex',
              ),
            ]),
            onInspectorChanged: snapshots.add,
          ),
        ),
      );
      await tester.pump();

      expect(snapshots.last.title, 'Health details');
      expect(snapshots.last.sections.first.fields.first.value, 'Degraded');
      expect(snapshots.last.sections.last.label, 'codex');
      expect(
        snapshots.last.sections.expand((section) => section.fields),
        isNot(
          contains(
            const WorkbenchInspectorField(
              label: 'Probe',
              value: 'Storage ready',
            ),
          ),
        ),
      );
    },
  );

  testWidgets('GivenDegradedFoundation_WhenRendered_ThenRemediationIsVisible', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: FoundationReportView(
            report: FoundationReport(<FoundationCheck>[
              const FoundationCheck(
                id: 'codex',
                health: FoundationHealth.degraded,
                message: 'Codex is not authenticated',
                remediation: 'Sign in to Codex',
              ),
            ]),
          ),
        ),
      );

      expect(find.text('Sign in to Codex'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('^Foundation degraded')),
        findsOneWidget,
      );
    } finally {
      semantics.dispose();
    }
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenChecksInThe${brightness.name}Theme_WhenListed_ThenEachStateHasItsTonesIcon',
      (tester) async {
        final theme = maestroTheme(brightness);
        await tester.pumpWidget(_host(_mixed, theme: theme));

        for (final (message, tone) in const <(String, BifrostTone)>[
          ('Storage ready', BifrostTone.success),
          ('Codex is not authenticated', BifrostTone.warning),
          ('Claude Code is missing', BifrostTone.error),
        ]) {
          final feedback = find.ancestor(
            of: find.text(message),
            matching: find.byType(MaestroFeedback),
          );
          expect(feedback, findsOneWidget, reason: message);
          final icon = find.descendant(
            of: feedback,
            matching: find.byType(Icon),
          );
          expect(tester.widget<Icon>(icon).icon, tone.icon, reason: message);
          expect(
            tester.widget<Icon>(icon).color,
            tone.colorIn(theme.extension<BifrostColors>()!),
            reason: message,
          );
          expect(
            tester.getCenter(icon).dy,
            closeTo(tester.getCenter(find.text(message)).dy, 0.5),
            reason: '$message: the icon is on its line',
          );
        }
        expect(
          tester.getTopLeft(find.text('Sign in to Codex')).dx,
          tester.getTopLeft(find.text('Codex is not authenticated')).dx,
          reason: 'what to do stands under what is wrong',
        );
      },
    );
  }

  testWidgets('GivenNoChecks_WhenShown_ThenReadyIsPlainTextUnderAnIcon', (
    tester,
  ) async {
    await tester.pumpWidget(_host(FoundationReport(const <FoundationCheck>[])));

    expect(
      find.widgetWithText(MaestroEmptyNote, 'Foundation ready'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTextAt${scale}TimesItsSize_WhenHealthIsInTheSmallestPane_ThenItsBarIsWholeAndNothingOverflows',
      (tester) async {
        // What the terminal leaves the page in the smallest window.
        tester.view.physicalSize = const Size(596, 240);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

        for (final report in <FoundationReport>[
          FoundationReport(const <FoundationCheck>[]),
          _mixed,
        ]) {
          await tester.pumpWidget(_host(report));

          expect(tester.takeException(), isNull);
          final bar = find.widgetWithText(MaestroSectionBar, 'Maestro');
          expect(tester.getSize(bar).height, 36);
          final title = tester.renderObject<RenderParagraph>(
            find.descendant(of: bar, matching: find.byType(RichText)),
          );
          expect(title.textSize.height, lessThanOrEqualTo(36));
          expect(title.didExceedMaxLines, isFalse);
        }
      },
    );
  }
}

final FoundationReport _mixed = FoundationReport(const <FoundationCheck>[
  FoundationCheck(
    id: 'storage',
    health: FoundationHealth.ready,
    message: 'Storage ready',
  ),
  FoundationCheck(
    id: 'codex',
    health: FoundationHealth.degraded,
    message: 'Codex is not authenticated',
    remediation: 'Sign in to Codex',
  ),
  FoundationCheck(
    id: 'claude-code',
    health: FoundationHealth.blocked,
    message: 'Claude Code is missing',
    remediation: 'Install it',
  ),
]);

Widget _host(FoundationReport report, {ThemeData? theme}) => MaterialApp(
  theme: theme ?? maestroTheme(Brightness.light),
  home: FoundationReportView(report: report),
);
