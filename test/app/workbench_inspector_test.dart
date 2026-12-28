import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/app/workbench_inspector.dart';
import 'package:maestro/app/workbench_inspector_model.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'GivenMutableInputs_WhenSnapshotCreated_ThenCollectionsCannotBeMutated',
    () {
      final fields = <WorkbenchInspectorField>[
        const WorkbenchInspectorField(label: 'Project', value: 'maestro'),
      ];
      final sections = <WorkbenchInspectorSection>[
        WorkbenchInspectorSection(label: 'Source', fields: fields),
      ];
      final snapshot = WorkbenchInspectorSnapshot(
        title: 'Project details',
        sections: sections,
        emptyMessage: null,
      );

      expect(
        () => snapshot.sections.add(
          WorkbenchInspectorSection(label: 'Other', fields: fields),
        ),
        throwsUnsupportedError,
      );
      expect(
        () => snapshot.sections.single.fields.add(
          const WorkbenchInspectorField(label: 'Path', value: 'somewhere'),
        ),
        throwsUnsupportedError,
      );
      fields.clear();
      sections.clear();
      expect(snapshot.sections.single.fields, hasLength(1));
    },
  );

  test('GivenEquivalentSnapshots_WhenCompared_ThenTheyHaveValueEquality', () {
    final first = WorkbenchInspectorSnapshot(
      title: 'Project details',
      emptyMessage: null,
      sections: <WorkbenchInspectorSection>[
        WorkbenchInspectorSection(
          label: 'Source',
          fields: <WorkbenchInspectorField>[
            WorkbenchInspectorField(label: 'Project', value: 'maestro'),
          ],
        ),
      ],
    );
    final second = WorkbenchInspectorSnapshot(
      title: 'Project details',
      emptyMessage: null,
      sections: <WorkbenchInspectorSection>[
        WorkbenchInspectorSection(
          label: 'Source',
          fields: <WorkbenchInspectorField>[
            const WorkbenchInspectorField(label: 'Project', value: 'maestro'),
          ],
        ),
      ],
    );

    expect(second, first);
    expect(second.hashCode, first.hashCode);
  });

  testWidgets(
    'GivenProjectSnapshot_WhenInspectorBuilt_ThenFieldsAndStatusAreShown',
    (tester) async {
      final snapshot = WorkbenchInspectorSnapshot(
        title: 'Project details',
        emptyMessage: null,
        sections: <WorkbenchInspectorSection>[
          WorkbenchInspectorSection(
            label: 'Source',
            fields: <WorkbenchInspectorField>[
              WorkbenchInspectorField(label: 'Project', value: 'maestro'),
              WorkbenchInspectorField(label: 'Branch', value: 'main'),
              WorkbenchInspectorField(
                label: 'Status',
                value: 'Available',
                status: WorkbenchInspectorStatus.success,
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(_host(WorkbenchInspector(snapshot: snapshot)));

      expect(find.text('Project details'), findsOneWidget);
      expect(find.text('maestro'), findsOneWidget);
      expect(find.text('main'), findsOneWidget);
      expect(find.bySemanticsLabel('Status: Available'), findsOneWidget);
    },
  );

  testWidgets('GivenEmptySnapshot_WhenInspectorBuilt_ThenInstructionIsShown', (
    tester,
  ) async {
    final snapshot = WorkbenchInspectorSnapshot(
      title: 'Run details',
      sections: <WorkbenchInspectorSection>[],
      emptyMessage: 'Select an active run to inspect its progress.',
    );

    await tester.pumpWidget(_host(WorkbenchInspector(snapshot: snapshot)));

    expect(find.text('Run details'), findsOneWidget);
    expect(
      find.text('Select an active run to inspect its progress.'),
      findsOneWidget,
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenThe${brightness.name}ThemeAndEachStatus_WhenInspectorBuilt_ThenAStateIsToldByItsIconAndANeutralValueHasNone',
      (tester) async {
        final semantics = tester.ensureSemantics();
        try {
          await tester.pumpWidget(
            MaterialApp(
              theme: maestroTheme(brightness),
              home: Scaffold(
                body: SizedBox(
                  width: 320,
                  child: WorkbenchInspector(
                    snapshot: WorkbenchInspectorSnapshot(
                      title: 'Details',
                      emptyMessage: null,
                      sections: <WorkbenchInspectorSection>[
                        WorkbenchInspectorSection(
                          label: 'States',
                          fields: <WorkbenchInspectorField>[
                            for (final status
                                in WorkbenchInspectorStatus.values)
                              WorkbenchInspectorField(
                                label: 'Field ${status.name}',
                                value: 'value ${status.name}',
                                status: status,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          final colors = BifrostColors.of(
            tester.element(find.byType(WorkbenchInspector)),
          );

          for (final (status, tone) in <(String, BifrostTone)>[
            ('success', BifrostTone.success),
            ('warning', BifrostTone.warning),
            ('error', BifrostTone.error),
          ]) {
            final icon = find.byIcon(tone.icon);
            expect(icon, findsOneWidget, reason: status);
            expect(tester.widget<Icon>(icon).color, tone.colorIn(colors));
            final value = tester.getRect(find.text('value $status'));
            final drawn = tester.getRect(icon);
            expect(drawn.right, lessThan(value.left), reason: status);
            expect(
              drawn.center.dy,
              closeTo(value.top + BifrostTypeScale.small.height / 2, 0.5),
              reason: '$status: on the words\' first line',
            );
            expect(
              find.bySemanticsLabel('Field $status: value $status'),
              findsOneWidget,
            );
          }
          expect(find.byType(Icon), findsNWidgets(3));
          expect(
            find.bySemanticsLabel('Field neutral: value neutral'),
            findsOneWidget,
          );
        } finally {
          semantics.dispose();
        }
      },
    );
  }
}

Widget _host(Widget child) => MaterialApp(
  theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo)),
  home: Scaffold(body: SizedBox(width: 320, child: child)),
);
