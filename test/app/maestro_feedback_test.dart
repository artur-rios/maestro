import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:material_ui/material_ui.dart';

const _words = Key('words');

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenThe${brightness.name}Theme_WhenEachToneIsShown_ThenItsIconInItsColourPrecedesTheWords',
      (tester) async {
        for (final tone in BifrostTone.values) {
          await tester.pumpWidget(_host(tone, brightness: brightness));
          final colors = BifrostColors.of(
            tester.element(find.byType(MaestroFeedback)),
          );
          final icon = tester.widget<Icon>(find.byType(Icon));

          expect(icon.icon, tone.icon, reason: tone.name);
          expect(icon.color, tone.colorIn(colors), reason: tone.name);
          expect(
            tester.getRect(find.byType(Icon)).right + BifrostSpace.s8,
            tester.getRect(find.byKey(_words)).left,
          );
        }
      },
    );
  }

  testWidgets(
    'GivenALiveMessage_WhenItsToneChanges_ThenTheSameElementIsUpdated',
    (tester) async {
      await tester.pumpWidget(_host(BifrostTone.info));
      final words = tester.element(find.byKey(_words));
      final icon = tester.element(find.byType(Icon));

      for (final tone in BifrostTone.values) {
        await tester.pumpWidget(_host(tone));

        expect(tester.element(find.byKey(_words)), same(words));
        expect(tester.element(find.byType(Icon)), same(icon));
      }
    },
  );

  testWidgets(
    'GivenAMessage_WhenSemanticsAreRead_ThenOnlyItsOwnWordsAreAnnounced',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(_host(BifrostTone.error));

        expect(
          tester.getSemantics(find.byKey(_words)),
          matchesSemantics(label: 'It failed', isLiveRegion: true),
        );
        expect(
          find.ancestor(
            of: find.byType(Icon),
            matching: find.byType(ExcludeSemantics),
          ),
          findsOneWidget,
        );
      } finally {
        semantics.dispose();
      }
    },
  );

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTextAt${scale}TimesItsSize_WhenTheWordsWrap_ThenTheIconStaysOnTheirFirstLine',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          _host(BifrostTone.warning, text: 'It may fail ' * 20),
        );

        expect(tester.takeException(), isNull);
        final words = tester.getRect(find.byKey(_words));
        final line = BifrostTypeScale.body.height * scale;
        expect(words.height, greaterThan(line * 2));
        expect(
          tester.getRect(find.byType(Icon)).center.dy,
          closeTo(words.top + line / 2, 0.5),
        );
      },
    );
  }
}

Widget _host(
  BifrostTone tone, {
  Brightness brightness = Brightness.light,
  String text = 'It failed',
}) => MaterialApp(
  // Each brightness its own app: a changed theme would animate.
  key: ValueKey<Brightness>(brightness),
  theme: maestroTheme(brightness),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 400,
        child: MaestroFeedback(
          tone: tone,
          child: Semantics(
            key: _words,
            container: true,
            liveRegion: true,
            child: Text(text),
          ),
        ),
      ),
    ),
  ),
);
