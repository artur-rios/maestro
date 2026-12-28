import 'dart:async';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:maestro/app/maestro_window_chrome.dart';
import 'package:maestro/platform/window/desktop_window_port.dart';
import 'package:material_ui/material_ui.dart';

import '../../test_support/contrast.dart';

void main() {
  testWidgets('GivenWindowChrome_WhenControlsUsed_ThenPortReceivesCommands', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final window = FakeDesktopWindowPort();
    try {
      await tester.pumpWidget(
        _host(
          MaestroWindowChrome(
            window: window,
            title: 'Maestro',
            child: const Text('content'),
          ),
        ),
      );

      await tester.tap(find.bySemanticsLabel('Minimize Maestro'));
      await tester.tap(find.bySemanticsLabel('Maximize Maestro'));
      await tester.tap(find.bySemanticsLabel('Close Maestro'));

      expect(window.commands, <String>['minimize', 'toggleMaximize', 'close']);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
    'GivenInteractiveTitleAction_WhenPressed_ThenWindowDragDoesNotStart',
    (tester) async {
      final window = FakeDesktopWindowPort();
      await tester.pumpWidget(
        _host(
          MaestroWindowChrome(
            window: window,
            title: 'Maestro',
            actions: <Widget>[
              IconButton(onPressed: () {}, icon: const Icon(Icons.settings)),
            ],
            child: const SizedBox(),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.settings));

      expect(window.commands, isEmpty);
    },
  );

  testWidgets('GivenTitleRegion_WhenDragged_ThenWindowDragStarts', (
    tester,
  ) async {
    final window = FakeDesktopWindowPort();
    await tester.pumpWidget(
      _host(
        MaestroWindowChrome(
          window: window,
          title: 'Maestro',
          child: const SizedBox(),
        ),
      ),
    );

    await tester.drag(find.text('Maestro'), const Offset(12, 0));

    expect(window.commands, <String>['beginDrag']);
  });

  testWidgets(
    'GivenWindowChrome_WhenRendered_ThenTitleBarAndControlsUseThemeGeometry',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _host(
            const MaestroWindowChrome(
              window: NoopDesktopWindowPort(),
              title: 'Maestro',
              child: Text('content'),
            ),
          ),
        );
        final context = tester.element(
          find.byKey(const Key('maestro-window-chrome')),
        );
        final tokens = MaestroThemeTokens.of(context);

        expect(
          tester.getSize(find.byKey(const Key('maestro-title-bar'))).height,
          tokens.titleBarHeight,
        );
        for (final label in <String>[
          'Minimize Maestro',
          'Maximize Maestro',
          'Close Maestro',
        ]) {
          expect(
            tester.getSize(find.bySemanticsLabel(label)),
            Size.square(tokens.controlHeight),
          );
        }
        final minimize = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.minimize),
        );
        final close = tester.widget<IconButton>(
          find.widgetWithIcon(IconButton, Icons.close),
        );
        expect(
          minimize.style?.overlayColor?.resolve(<WidgetState>{
            WidgetState.hovered,
          }),
          tokens.hoverSurface,
        );
        expect(
          close.style?.overlayColor?.resolve(<WidgetState>{
            WidgetState.hovered,
          }),
          tokens.destructive,
        );
        expect(find.text('content'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'GivenMaximizedWindow_WhenChromeShown_ThenRestoreControlIsRendered',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        await tester.pumpWidget(
          _host(
            MaestroWindowChrome(
              window: FakeDesktopWindowPort(maximized: true),
              title: 'Maestro',
              child: const SizedBox(),
            ),
          ),
        );
        await tester.pump();

        expect(find.bySemanticsLabel('Restore Maestro'), findsOneWidget);
        expect(find.byTooltip('Restore Maestro'), findsOneWidget);
        expect(find.byIcon(Icons.filter_none), findsOneWidget);
        expect(find.bySemanticsLabel('Maximize Maestro'), findsNothing);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'GivenRestoredWindow_WhenMaximizePressed_ThenControlChangesToRestore',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final window = FakeDesktopWindowPort();
        await tester.pumpWidget(
          _host(
            MaestroWindowChrome(
              window: window,
              title: 'Maestro',
              child: const SizedBox(),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.bySemanticsLabel('Maximize Maestro'));
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel('Restore Maestro'), findsOneWidget);
        expect(find.byTooltip('Restore Maestro'), findsOneWidget);
        expect(find.byIcon(Icons.filter_none), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'GivenMaximizedWindow_WhenRestorePressed_ThenControlChangesToMaximize',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final window = FakeDesktopWindowPort(maximized: true);
        await tester.pumpWidget(
          _host(
            MaestroWindowChrome(
              window: window,
              title: 'Maestro',
              child: const SizedBox(),
            ),
          ),
        );
        await tester.pump();

        await tester.tap(find.bySemanticsLabel('Restore Maestro'));
        await tester.pumpAndSettle();

        expect(find.bySemanticsLabel('Maximize Maestro'), findsOneWidget);
        expect(find.byTooltip('Maximize Maestro'), findsOneWidget);
        expect(find.byIcon(Icons.crop_square), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'GivenDelayedMaximize_WhenActivatedTwiceRapidly_ThenOnlyOneStateChangeRuns',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final toggleGate = Completer<void>();
      try {
        final window = FakeDesktopWindowPort(toggleGate: toggleGate);
        await tester.pumpWidget(
          _host(
            MaestroWindowChrome(
              window: window,
              title: 'Maestro',
              child: const SizedBox(),
            ),
          ),
        );
        await tester.pump();

        final maximize = find.bySemanticsLabel('Maximize Maestro');
        await tester.tap(maximize);
        await tester.tap(maximize);

        expect(window.activeToggleCount, 1);
        toggleGate.complete();
        await tester.pumpAndSettle();

        expect(window.maximumConcurrentToggleCount, 1);
        expect(window.maximized, isTrue);
        expect(find.bySemanticsLabel('Restore Maestro'), findsOneWidget);
      } finally {
        semantics.dispose();
      }
    },
  );

  testWidgets(
    'GivenWindowChrome_WhenDrawn_ThenTheMarkStandsBeforeTheNameAt20PixelsAndSaysNothing',
    (tester) async {
      await tester.pumpWidget(
        _plainChrome(actions: const <Widget>[SizedBox(), SizedBox()]),
      );
      final bar = find.byKey(const Key('maestro-title-bar'));
      final mark = find.descendant(of: bar, matching: find.byType(Image));

      expect(mark, findsOneWidget);
      expect(tester.getSize(mark), const Size.square(20));
      final image = tester.widget<Image>(mark);
      expect((image.image as AssetImage).assetName, 'assets/brand/mark.png');
      expect(image.excludeFromSemantics, isTrue);
      expect(
        find.descendant(of: mark, matching: find.byType(Semantics)),
        findsNothing,
      );
      final name = tester.getRect(find.text('Maestro'));
      expect(tester.getRect(mark).right, lessThan(name.left));
      expect(tester.getCenter(mark).dy, tester.getCenter(bar).dy);
      final row = tester.widget<Row>(
        find.descendant(of: bar, matching: find.byType(Row)).first,
      );
      expect(row.children, hasLength(6));
    },
  );

  testWidgets('GivenTheMark_WhenDragged_ThenWindowDragStarts', (tester) async {
    final window = FakeDesktopWindowPort();
    await tester.pumpWidget(
      _host(
        MaestroWindowChrome(
          window: window,
          title: 'Maestro',
          child: const SizedBox(),
        ),
      ),
    );

    await tester.drag(find.byType(Image), const Offset(12, 0));

    expect(window.commands, <String>['beginDrag']);
  });

  testWidgets('GivenTheTitleBar_WhenDrawn_ThenItsDragAreaIsAsTallAsTheBar', (
    tester,
  ) async {
    await tester.pumpWidget(_plainChrome());
    final context = tester.element(find.byType(MaestroWindowChrome));
    final dragArea = find.ancestor(
      of: find.text('Maestro'),
      matching: find.byType(GestureDetector),
    );

    expect(
      tester.getSize(dragArea).height,
      MaestroThemeTokens.of(context).titleBarHeight,
    );
  });

  for (final (edge, inset) in <(String, double)>[('Top', 2), ('Bottom', -2)]) {
    testWidgets(
      'GivenTheTitleBars${edge}Edge_WhenDraggedFrom2PixelsInside_ThenWindowDragStarts',
      (tester) async {
        final window = FakeDesktopWindowPort();
        await tester.pumpWidget(
          _host(
            MaestroWindowChrome(
              window: window,
              title: 'Maestro',
              child: const SizedBox(),
            ),
          ),
        );
        final bar = tester.getRect(find.byKey(const Key('maestro-title-bar')));
        final y = (inset > 0 ? bar.top : bar.bottom) + inset;

        await tester.dragFrom(
          Offset(tester.getCenter(find.text('Maestro')).dx, y),
          const Offset(12, 0),
        );

        expect(window.commands, <String>['beginDrag']);
      },
    );
  }

  testWidgets(
    'GivenAVeryLongProjectNameAt900Wide_WhenTheTitleBarIsDrawn_ThenItEndsInAnEllipsisBesideTheMark',
    (tester) async {
      tester.view.physicalSize = const Size(900, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _plainChrome(title: 'Maestro — ${'a long project name ' * 20}'),
      );

      expect(tester.takeException(), isNull);
      final title = find.textContaining('Maestro — ');
      expect(tester.widget<Text>(title).overflow, TextOverflow.ellipsis);
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: title, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isTrue);
      expect(tester.getSize(find.byType(Image)), const Size.square(20));
      final dragArea = tester.getRect(
        find.ancestor(of: title, matching: find.byType(GestureDetector)),
      );
      expect(
        tester.getRect(title).right,
        lessThanOrEqualTo(dragArea.right - BifrostSpace.s16),
      );
    },
  );

  test('GivenTheApplicationsAssets_WhenTheMarkIsLookedUp_ThenItShipsAtThreeDensities', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);

    expect(
      manifest
          .getAssetVariants('assets/brand/mark.png')
          ?.map((variant) => variant.key),
      unorderedEquals(<String>[
        'assets/brand/mark.png',
        'assets/brand/2.0x/mark.png',
        'assets/brand/3.0x/mark.png',
      ]),
    );
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenThe${brightness.name}Theme_WhenAWindowControlIsHovered_ThenItsIconAndItsHoverAreSeen',
      (tester) async {
        await tester.pumpWidget(_plainChrome(brightness: brightness));
        final tokens = MaestroThemeTokens.of(
          tester.element(find.byType(MaestroWindowChrome)),
        );

        for (final icon in <IconData>[
          Icons.minimize,
          Icons.crop_square,
          Icons.close,
        ]) {
          final (:foreground, :overlay) = _coloursOf(tester, icon);

          expect(
            contrastRatio(foreground, overlay),
            greaterThanOrEqualTo(iconContrast),
            reason: '$icon on its hover',
          );
          expect(
            contrastRatio(overlay, tokens.titleBarSurface),
            greaterThanOrEqualTo(1.18),
            reason: '$icon: the hover on the title bar',
          );
        }
      },
    );

    testWidgets(
      'GivenThe${brightness.name}Theme_WhenTheChromeIsDrawn_ThenTheTitleBarSitsOnTheGroundInTheTitleStyle',
      (tester) async {
        await tester.pumpWidget(_plainChrome(brightness: brightness));
        final bar = find.byKey(const Key('maestro-title-bar'));
        final context = tester.element(find.byType(MaestroWindowChrome));
        final material = tester.widget<Material>(
          find.descendant(of: bar, matching: find.byType(Material)).first,
        );

        expect(material.color, BifrostColors.of(context).ground);
        expect(material.shape, isNull, reason: 'no line under a flat strip');
        expect(
          tester.widget<Text>(find.text('Maestro')).style,
          Theme.of(context).textTheme.titleMedium,
        );
      },
    );
  }

  testWidgets(
    'GivenAWindowControl_WhenItHasTheKeyboardsFocus_ThenARingIsDrawnInsideIt',
    (tester) async {
      await tester.pumpWidget(_plainChrome());
      final context = tester.element(find.byType(MaestroWindowChrome));
      for (final icon in <IconData>[Icons.minimize, Icons.close]) {
        final side = tester
            .widget<IconButton>(find.widgetWithIcon(IconButton, icon))
            .style
            ?.side;

        expect(side?.resolve(const <WidgetState>{}), isNull);
        final ring = side?.resolve(const {WidgetState.focused});
        expect(ring?.color, BifrostColors.of(context).accent);
        expect(ring?.width, BifrostSizes.focusRing);
        expect(ring?.strokeAlign, BorderSide.strokeAlignInside);
      }
    },
  );

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTextAt${scale}TimesItsSize_WhenTheTitleBarIsDrawn_ThenItsWordsAndButtonsFitTheStrip',
      (tester) async {
        tester.view.physicalSize = const Size(900, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          _plainChrome(
            title: 'Maestro — ${'a long project name ' * 8}',
            actions: <Widget>[
              PopupMenuButton<int>(
                icon: const Icon(Icons.settings),
                itemBuilder: (_) => const [],
              ),
              TextButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.logout),
                label: const Text('Sign out'),
              ),
            ],
          ),
        );

        expect(tester.takeException(), isNull);
        final bar = tester.getRect(find.byKey(const Key('maestro-title-bar')));
        expect(bar.height, 36);
        for (final words in <Finder>[
          find.textContaining('Maestro — '),
          find.text('Sign out'),
        ]) {
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: words, matching: find.byType(RichText)),
          );
          expect(
            paragraph.textSize.height,
            lessThanOrEqualTo(paragraph.size.height),
            reason: 'no line is cut across',
          );
          expect(tester.getRect(words).top, greaterThanOrEqualTo(bar.top));
          expect(tester.getRect(words).bottom, lessThanOrEqualTo(bar.bottom));
        }
        for (final button in <Finder>[
          find.widgetWithIcon(IconButton, Icons.settings),
          find.widgetWithIcon(IconButton, Icons.close),
        ]) {
          expect(tester.getSize(button), const Size.square(36));
          expect(button.hitTestable(), findsOneWidget);
        }
        expect(tester.getSize(find.byType(TextButton)).height, 36);
        expect(
          tester.getSize(find.byIcon(Icons.settings)),
          tester.getSize(find.byIcon(Icons.logout)),
          reason: 'the menu\'s icon and the button\'s are one size',
        );
      },
    );
  }
}

Widget _host(Widget child) =>
    MaterialApp(theme: maestroTheme(Brightness.light), home: child);

Widget _plainChrome({
  Brightness brightness = Brightness.light,
  String title = 'Maestro',
  List<Widget> actions = const <Widget>[],
}) => MaterialApp(
  theme: maestroTheme(brightness),
  home: MaestroWindowChrome(
    window: const NoopDesktopWindowPort(),
    title: title,
    actions: actions,
    child: const SizedBox(),
  ),
);

/// The colours of the window control showing [icon] under the pointer: its
/// icon's, by its own style or the plain icon button's, and its hover's.
({Color foreground, Color overlay}) _coloursOf(
  WidgetTester tester,
  IconData icon,
) {
  const hovered = <WidgetState>{WidgetState.hovered};
  final button = find.widgetWithIcon(IconButton, icon);
  final style = tester.widget<IconButton>(button).style!;
  return (
    foreground:
        style.foregroundColor?.resolve(hovered) ??
        Theme.of(tester.element(button)).colorScheme.onSurfaceVariant,
    overlay: style.overlayColor!.resolve(hovered)!,
  );
}

final class FakeDesktopWindowPort implements DesktopWindowPort {
  FakeDesktopWindowPort({this.maximized = false, this.toggleGate});

  final List<String> commands = <String>[];
  final Completer<void>? toggleGate;
  bool maximized;
  int activeToggleCount = 0;
  int maximumConcurrentToggleCount = 0;

  @override
  Future<void> beginDrag() async => commands.add('beginDrag');

  @override
  Future<void> minimize() async => commands.add('minimize');

  @override
  Future<void> toggleMaximize() async {
    commands.add('toggleMaximize');
    activeToggleCount++;
    maximumConcurrentToggleCount =
        maximumConcurrentToggleCount < activeToggleCount
        ? activeToggleCount
        : maximumConcurrentToggleCount;
    await toggleGate?.future;
    maximized = !maximized;
    activeToggleCount--;
  }

  @override
  Future<bool> isMaximized() async => maximized;

  @override
  Future<void> close() async => commands.add('close');
}
