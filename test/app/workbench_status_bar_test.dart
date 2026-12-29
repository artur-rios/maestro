import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/app/workbench_status_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../test_support/contrast.dart';

void main() {
  testWidgets(
    'GivenBusyTrailingStatus_WhenRendered_ThenOperationSemanticsAreExposedOnce',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          MaterialApp(
            theme: maestroTheme(Brightness.light),
            home: const Scaffold(
              body: WorkbenchStatusBar(
                projectName: 'Demo',
                projectStatus: 'Available',
                terminalShortcut: 'Ctrl+` Terminal',
                trailing: Text('Updating...'),
              ),
            ),
          ),
        );

        expect(
          find.bySemanticsLabel(
            'Workbench status. Demo, Available. Ctrl+` Terminal.',
          ),
          findsOneWidget,
        );
        expect(find.bySemanticsLabel('Updating...'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenThe${brightness.name}Theme_WhenTheStripIsDrawn_ThenItsWordsAreMutedOnTheGroundAndReachAA',
      (tester) async {
        await tester.pumpWidget(_strip(brightness: brightness));
        final context = tester.element(find.byType(WorkbenchStatusBar));
        final colors = BifrostColors.of(context);
        final box = tester.widget<ColoredBox>(
          find.descendant(
            of: find.byType(WorkbenchStatusBar),
            matching: find.byType(ColoredBox),
          ),
        );

        expect(box.color, colors.ground);
        for (final words in <String>[
          'Demo',
          'Available',
          'Ctrl+` Terminal',
          'Updating...',
        ]) {
          final style = _paragraph(tester, words).text.style!;

          expect(style.color, colors.muted, reason: words);
          expect(style.color, isNot(colors.accent), reason: words);
          expect(
            contrastRatio(style.color!, box.color),
            greaterThanOrEqualTo(textContrast),
            reason: words,
          );
          expect(
            style.fontFamily,
            Theme.of(context).textTheme.bodySmall!.fontFamily,
            reason: '$words: the text face, not the mono',
          );
        }
      },
    );
  }

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTextAt${scale}TimesItsSize_WhenTheStripIsFull_ThenNothingOverflowsAndNoLineIsCutAcross',
      (tester) async {
        tester.view.physicalSize = const Size(900, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final name = 'a long project name ' * 8;
        await tester.pumpWidget(
          _strip(project: name, status: 'Not a Git working tree'),
        );

        expect(tester.takeException(), isNull);
        final strip = tester.getRect(find.byType(WorkbenchStatusBar));
        expect(strip.height, 24);
        for (final words in <String>[
          name,
          'Not a Git working tree',
          'Ctrl+` Terminal',
          'Updating...',
        ]) {
          final paragraph = _paragraph(tester, words);
          expect(
            paragraph.textSize.height,
            lessThanOrEqualTo(paragraph.size.height),
            reason: words,
          );
          final rect = tester.getRect(find.text(words));
          expect(rect.right, lessThanOrEqualTo(strip.right), reason: words);
          expect(rect.width, greaterThan(0), reason: words);
        }
      },
    );
  }

  testWidgets(
    'GivenALongNameBesideAShortState_WhenTheStripIsDrawn_ThenTheNameTakesTheRoomTheStateLeaves',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final name = 'a long project name ' * 8;
      await tester.pumpWidget(_strip(project: name));

      final strip = tester.getRect(find.byType(WorkbenchStatusBar));
      final shownName = tester.getRect(find.text(name));
      final state = tester.getRect(find.text('Available'));
      expect(shownName.width, greaterThan(strip.width / 2));
      expect(state.left - shownName.right, BifrostSpace.s8);
      expect(
        state.width,
        greaterThanOrEqualTo(_paragraph(tester, 'Available').textSize.width),
        reason: 'the state is whole',
      );
    },
  );
}

RenderParagraph _paragraph(WidgetTester tester, String words) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(of: find.text(words), matching: find.byType(RichText)),
    );

Widget _strip({
  Brightness brightness = Brightness.light,
  String project = 'Demo',
  String status = 'Available',
}) => MaterialApp(
  theme: maestroTheme(brightness),
  home: Scaffold(
    body: Align(
      alignment: Alignment.bottomCenter,
      child: WorkbenchStatusBar(
        projectName: project,
        projectStatus: status,
        terminalShortcut: 'Ctrl+` Terminal',
        trailing: const Text('Updating...'),
      ),
    ),
  ),
);
