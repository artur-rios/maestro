import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('GivenAPane_WhenDrawn_ThenItIsAFloatingPanelInThePanelsColour', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const MaestroPane(child: Text('pane'))));
    final context = tester.element(find.text('pane'));
    final material = tester.widget<Material>(
      find.descendant(
        of: find.byType(MaestroPane),
        matching: find.byType(Material),
      ),
    );

    expect(material.color, BifrostColors.of(context).background);
    expect(
      material.shape,
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BifrostRadius.card),
      ),
    );
    expect(material.clipBehavior, isNot(Clip.none));
  });

  testWidgets(
    'GivenAStripButton_WhenDrawn_ThenItIsExactlyThirtySixSquareAndItsRingIsInside',
    (tester) async {
      var presses = 0;
      const enabled = Key('enabled');
      const disabled = Key('disabled');
      await tester.pumpWidget(
        _host(
          Row(
            children: <Widget>[
              MaestroStripButton(
                key: enabled,
                icon: Icons.add,
                tooltip: 'Add',
                onPressed: () => presses++,
              ),
              const MaestroStripButton(
                key: disabled,
                icon: Icons.remove,
                tooltip: 'Remove',
                onPressed: null,
              ),
            ],
          ),
        ),
      );

      for (final button in <Key>[enabled, disabled]) {
        expect(tester.getSize(find.byKey(button)), const Size.square(36));
      }
      await tester.tap(find.byTooltip('Add'));
      expect(presses, 1);
      expect(
        tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.remove))
            .onPressed,
        isNull,
      );
      final ring = tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.add))
          .style!
          .side!
          .resolve(const {WidgetState.focused})!;
      expect(ring.strokeAlign, BorderSide.strokeAlignInside);
      expect(ring.width, BifrostSizes.focusRing);
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenAStripInThe${brightness.name}Theme_WhenItsButtonsAreDrawn_ThenTheirStateColoursAreBifrosts',
      (tester) async {
        const inside = Key('inside');
        const outside = Key('outside');
        final buttons = <Widget>[
          IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
          const IconButton(onPressed: null, icon: Icon(Icons.remove)),
          TextButton(onPressed: () {}, child: const Text('on')),
          const TextButton(onPressed: null, child: Text('off')),
        ];
        await tester.pumpWidget(
          _host(
            Column(
              children: <Widget>[
                MaestroStrip(
                  child: Row(key: inside, children: buttons),
                ),
                Row(key: outside, children: buttons),
              ],
            ),
            brightness: brightness,
          ),
        );
        final strip = tester.element(find.byKey(inside));
        final page = tester.element(find.byKey(outside));

        for (final (name, themeOf)
            in <(String, ButtonStyle? Function(BuildContext))>[
              ('icon', (context) => IconButtonTheme.of(context).style),
              ('text', (context) => TextButtonTheme.of(context).style),
            ]) {
          for (final states in <Set<WidgetState>>[
            {},
            {WidgetState.disabled},
            {WidgetState.hovered},
            {WidgetState.focused},
            {WidgetState.pressed},
          ]) {
            expect(
              themeOf(strip)?.foregroundColor?.resolve(states),
              themeOf(page)?.foregroundColor?.resolve(states),
              reason: 'the $name button, $states',
            );
            expect(
              themeOf(strip)?.overlayColor?.resolve(states),
              themeOf(page)?.overlayColor?.resolve(states),
              reason: "the $name button's overlay, $states",
            );
          }
        }
        Color? drawn(Key row, Finder content) => tester
            .widget<RichText>(
              find
                  .descendant(
                    of: find.descendant(of: find.byKey(row), matching: content),
                    matching: find.byType(RichText),
                  )
                  .first,
            )
            .text
            .style
            ?.color;
        for (final content in <Finder>[
          find.byIcon(Icons.add),
          find.byIcon(Icons.remove),
          find.text('on'),
          find.text('off'),
        ]) {
          expect(drawn(inside, content), isNotNull);
          expect(drawn(inside, content), drawn(outside, content));
        }
      },
    );
  }

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTextAt${scale}TimesItsSize_WhenASectionBarIsDrawn_ThenItKeepsItsHeightAndCutsItsTitleWithAnEllipsis',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final title = 'A long section title ' * 6;
        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 400,
              child: MaestroSectionBar(
                title: Text(title),
                actions: <Widget>[
                  MaestroStripButton(
                    icon: Icons.refresh,
                    tooltip: 'Refresh',
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        );

        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(MaestroSectionBar)).height, 36);
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text(title),
            matching: find.byType(RichText),
          ),
        );
        expect(paragraph.didExceedMaxLines, isTrue);
        expect(
          paragraph.textSize.height,
          lessThanOrEqualTo(paragraph.size.height),
        );
        expect(
          tester.getRect(find.text(title)).right,
          lessThanOrEqualTo(tester.getRect(find.byTooltip('Refresh')).left),
        );
      },
    );
  }

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTextAt${scale}TimesItsSize_WhenAPrimaryActionIsInAStrip_ThenItIsThirtySixHighWithItsLineWholeAndItsLookTheThemes',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        const inside = Key('inside');
        const outside = Key('outside');
        await tester.pumpWidget(
          _host(
            Column(
              children: <Widget>[
                MaestroStrip(
                  child: Row(
                    children: <Widget>[
                      FilledButton(
                        key: inside,
                        onPressed: () {},
                        child: const Text('Save it'),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  key: outside,
                  onPressed: () {},
                  child: const Text('Save it'),
                ),
              ],
            ),
          ),
        );

        expect(tester.getSize(find.byKey(inside)).height, 36);
        final label = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.byKey(inside),
            matching: find.byType(RichText),
          ),
        );
        expect(
          label.textSize.height,
          lessThanOrEqualTo(label.size.height),
          reason: 'its line is not cut across',
        );
        ButtonStyle themeOf(Key key) =>
            FilledButtonTheme.of(tester.element(find.byKey(key))).style!;
        for (final states in <Set<WidgetState>>[
          {},
          {WidgetState.disabled},
          {WidgetState.focused},
        ]) {
          expect(
            themeOf(inside).shape!.resolve(states),
            themeOf(outside).shape!.resolve(states),
            reason: 'the pill and its ring, $states',
          );
          expect(
            themeOf(inside).backgroundColor!.resolve(states),
            themeOf(outside).backgroundColor!.resolve(states),
            reason: 'the fill, $states',
          );
        }
      },
    );
  }

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenASectionBarInThe${brightness.name}Theme_WhenItsPrimaryActionHasTheFocus_ThenItsRingIsDrawnWholeOutsideTheBar',
      (tester) async {
        final strategy = FocusManager.instance.highlightStrategy;
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
        addTearDown(() => FocusManager.instance.highlightStrategy = strategy);
        final focus = FocusNode();
        addTearDown(focus.dispose);
        const picture = Key('picture');
        await tester.pumpWidget(
          _host(
            RepaintBoundary(
              key: picture,
              child: Padding(
                padding: const EdgeInsets.all(BifrostSpace.s16),
                child: MaestroSectionBar(
                  title: const Text('title'),
                  actions: <Widget>[
                    FilledButton(
                      focusNode: focus,
                      onPressed: () {},
                      child: const Text('Save it'),
                    ),
                    const SizedBox(width: BifrostSpace.s8),
                  ],
                ),
              ),
            ),
            brightness: brightness,
          ),
        );
        final accent = BifrostColors.of(
          tester.element(find.byType(MaestroSectionBar)),
        ).accent;
        final pill = tester
            .getRect(find.byType(FilledButton))
            .shift(-tester.getTopLeft(find.byKey(picture)));
        // The ring lies from 2 to 4 outside the pill, which fills the bar.
        final ring = <Offset>[
          Offset(pill.center.dx, pill.top - 3),
          Offset(pill.center.dx, pill.bottom + 2),
          Offset(pill.left - 3, pill.center.dy),
          Offset(pill.right + 2, pill.center.dy),
        ];
        Future<List<Color>> drawn() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(picture),
          );
          return (await tester.runAsync(() async {
            final image = await boundary.toImage();
            final bytes = (await image.toByteData())!;
            final width = image.width;
            image.dispose();
            return <Color>[
              for (final point in ring)
                () {
                  final at = (point.dy.floor() * width + point.dx.floor()) * 4;
                  return Color.fromARGB(
                    bytes.getUint8(at + 3),
                    bytes.getUint8(at),
                    bytes.getUint8(at + 1),
                    bytes.getUint8(at + 2),
                  );
                }(),
            ];
          }))!;
        }

        expect(await drawn(), everyElement(isNot(accent)));
        focus.requestFocus();
        await tester.pumpAndSettle();
        expect(await drawn(), everyElement(accent));
      },
    );
  }

  testWidgets(
    'GivenCompactRows_WhenDrawn_ThenOneLineIsThirtySixAndTheThemesColoursStay',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const SizedBox(
            width: 280,
            child: MaestroCompactRows(
              child: ListTile(leading: Icon(Icons.add), title: Text('row')),
            ),
          ),
        ),
      );

      expect(tester.getSize(find.byType(ListTile)).height, 36);
      final context = tester.element(find.byType(ListTile));
      expect(
        ListTileTheme.of(context).selectedTileColor,
        Theme.of(context).listTileTheme.selectedTileColor,
      );
    },
  );

  testWidgets(
    'GivenCompactRows_WhenDrawn_ThenTheirTitlesAreRegularAndTheirSelectionIsTheThemes',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const SizedBox(
            width: 280,
            child: MaestroCompactRows(
              child: ListTile(selected: true, title: Text('row')),
            ),
          ),
        ),
      );
      final context = tester.element(find.byType(ListTile));
      final title = tester
          .widget<RichText>(
            find.descendant(
              of: find.text('row'),
              matching: find.byType(RichText),
            ),
          )
          .text
          .style!;

      expect(
        title.fontWeight,
        Theme.of(context).textTheme.bodyMedium!.fontWeight,
      );
      expect(title.color, Theme.of(context).listTileTheme.selectedColor);
    },
  );

  testWidgets(
    'GivenEitherTheme_WhenMonoIsAsked_ThenItIsBifrostsInTheTextColour',
    (tester) async {
      for (final brightness in Brightness.values) {
        late TextStyle mono;
        late BifrostColors colors;
        await tester.pumpWidget(
          _host(
            Builder(
              builder: (context) {
                mono = maestroMono(context);
                colors = BifrostColors.of(context);
                return const SizedBox();
              },
            ),
            brightness: brightness,
          ),
        );

        expect(mono, BifrostTextStyles.mono.copyWith(color: colors.text));
      }
    },
  );

  group('showMaestroDialog', () {
    for (final width in <double>[900, 1500, 500]) {
      testWidgets(
        'GivenTheWindowAt${width.toInt()}Pixels_WhenADialogOpens_ThenItIsCentredAndAtMostTheCapWide',
        (tester) async {
          tester.view.physicalSize = Size(width, 640);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(_host(const _Opener()));
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();

          expect(maestroDialogMax, 440);
          expect(find.byType(AlertDialog), findsOneWidget);
          expect(
            tester.getSize(find.byKey(_dialog)).width,
            lessThanOrEqualTo(440),
          );
          final panel = tester.getRect(
            find
                .descendant(
                  of: find.byType(AlertDialog),
                  matching: find.byType(Material),
                )
                .first,
          );
          expect(panel.width, 440, reason: 'its long content fills the cap');
          expect(panel.center.dx, width / 2);
          expect(panel.top, greaterThanOrEqualTo(24));
          expect(panel.bottom, lessThanOrEqualTo(640 - 24));
        },
      );
    }

    for (final (where, around) in <(String, Widget Function(Widget))>[
      ('AStrip', (opener) => MaestroStrip(child: opener)),
      ('CompactRows', (opener) => MaestroCompactRows(child: opener)),
      (
        'AStripInCompactRows',
        (opener) => MaestroCompactRows(child: MaestroStrip(child: opener)),
      ),
    ]) {
      testWidgets(
        'GivenAnOpenerIn${where}_WhenItsDialogOpens_ThenTheDialogHasBifrostsOwnSizes',
        (tester) async {
          Future<_Sizes> sizesFrom(Widget opener) async {
            await tester.pumpWidget(_host(opener));
            await tester.tap(find.text('Open'));
            await tester.pumpAndSettle();
            final sizes = (
              button: tester.getSize(find.byKey(_confirm)).height,
              iconButton: tester.getSize(find.byKey(_iconButton)),
              icon: IconTheme.of(tester.element(find.byKey(_row))).size,
              row: tester.getSize(find.byKey(_row)).height,
            );
            await tester.tap(find.byKey(_confirm));
            await tester.pumpAndSettle();
            return sizes;
          }

          final plain = await sizesFrom(const _Opener());
          final framed = await sizesFrom(around(const _Opener()));

          expect(plain.button, greaterThan(36));
          expect(plain.row, greaterThan(36));
          expect(framed, plain);
        },
      );
    }

    for (final (where, around) in <(String, Widget Function(Widget))>[
      ('AStrip', (opener) => MaestroStrip(child: opener)),
      ('CompactRows', (opener) => MaestroCompactRows(child: opener)),
    ]) {
      testWidgets(
        'GivenAThemeAround${where}_WhenADialogOpensFromInside_ThenItTakesThatTheme',
        (tester) async {
          final dark = maestroTheme(Brightness.dark);
          await tester.pumpWidget(
            _host(Theme(data: dark, child: around(const _Opener()))),
          );
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();

          expect(
            Theme.of(tester.element(find.byKey(_dialog))).brightness,
            Brightness.dark,
          );
          expect(
            tester
                .widget<Material>(
                  find
                      .descendant(
                        of: find.byKey(_dialog),
                        matching: find.byType(Material),
                      )
                      .first,
                )
                .color,
            dark.dialogTheme.backgroundColor,
          );
        },
      );
    }

    testWidgets(
      'GivenADismissibleDialog_WhenLeftByTheBarrierOrEscape_ThenItAnswersNull',
      (tester) async {
        for (final leave in <Future<void> Function()>[
          () => tester.tapAt(const Offset(10, 10)),
          () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
        ]) {
          final answers = <String?>[];
          await tester.pumpWidget(_host(_Opener(onAnswer: answers.add)));
          await tester.tap(find.text('Open'));
          await tester.pumpAndSettle();
          await leave();
          await tester.pumpAndSettle();

          expect(find.byKey(_dialog), findsNothing);
          expect(answers, <String?>[null]);
        }
      },
    );

    testWidgets(
      'GivenADialogThatIsNotDismissible_WhenLeftAnyOtherWay_ThenOnlyItsOwnButtonClosesIt',
      (tester) async {
        final answers = <String?>[];
        await tester.pumpWidget(
          _host(_Opener(dismissible: false, onAnswer: answers.add)),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byKey(_dialog), findsOneWidget);
        expect(answers, isEmpty);

        await tester.tap(find.text('Confirm'));
        await tester.pumpAndSettle();
        expect(find.byKey(_dialog), findsNothing);
        expect(answers, <String?>['confirmed']);
      },
    );
  });
}

const _dialog = Key('dialog');
const _confirm = Key('confirm');
const _iconButton = Key('icon-button');
const _row = Key('row');

/// What a dialog's controls measure.
typedef _Sizes = ({double button, Size iconButton, double? icon, double row});

final class _Opener extends StatelessWidget {
  const _Opener({this.dismissible = true, this.onAnswer});

  final bool dismissible;
  final ValueChanged<String?>? onAnswer;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () async {
      final answer = await showMaestroDialog<String>(
        context: context,
        dismissible: dismissible,
        builder: (context) => BifrostDialogLayout(
          key: _dialog,
          title: 'A dialog',
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text('Something long to say about it. ' * 12),
              const ListTile(key: _row, title: Text('row')),
              IconButton(
                key: _iconButton,
                onPressed: () {},
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              key: _confirm,
              onPressed: () => Navigator.pop(context, 'confirmed'),
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
      onAnswer?.call(answer);
    },
    child: const Text('Open'),
  );
}

Widget _host(Widget child, {Brightness brightness = Brightness.light}) =>
    MaterialApp(
      // Each brightness its own app: a changed theme would animate.
      key: ValueKey<Brightness>(brightness),
      theme: maestroTheme(brightness),
      home: Scaffold(body: Center(child: child)),
    );
