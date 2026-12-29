import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/main.dart' as app;
import 'package:maestro/platform/window/desktop_window_port.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'GivenInitializedWindow_WhenLaterStartupFails_ThenFailureChromeRetainsWindowPort',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        final window = _RecordingDesktopWindowPort();
        Widget? renderedApp;

        await app.runMaestroStartup(
          readinessSignal: null,
          initializeWindow: () async => window,
          getSupportDirectory: () async => throw StateError('startup failure'),
          runApplication: (widget) => renderedApp = widget,
        );
        await tester.pumpWidget(renderedApp!);
        await tester.tap(find.bySemanticsLabel('Close Maestro'));

        expect(window.commands, <String>['close']);
      } finally {
        semantics.dispose();
      }
    },
  );

  for (final brightness in Brightness.values) {
    testWidgets(
      'GivenThe${brightness.name}System_WhenStartupFails_ThenTheMessageIsInAPaneOnTheGround',
      (tester) async {
        tester.view.physicalSize = const Size(900, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await _pumpFailure(tester);

        final colors = maestroTheme(brightness).extension<BifrostColors>()!;
        final pane = find.byType(MaestroPane);
        expect(find.descendant(of: pane, matching: _message), findsOneWidget);
        expect(
          tester
              .widget<Material>(
                find.descendant(of: pane, matching: find.byType(Material)),
              )
              .color,
          colors.background,
        );
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold)).backgroundColor,
          colors.ground,
        );
        expect(
          tester
              .widget<MaestroFeedback>(
                find.ancestor(
                  of: _message,
                  matching: find.byType(MaestroFeedback),
                ),
              )
              .tone,
          BifrostTone.error,
        );
        final rect = tester.getRect(pane);
        expect(rect.center.dx, 450);
        expect(rect.left, greaterThan(BifrostSizes.panelGap));
        expect(rect.width, lessThanOrEqualTo(BifrostSizes.formMax));
      },
    );
  }

  testWidgets(
    'GivenTextAtTwiceItsSize_WhenStartupFailsInALowWindow_ThenTheMessageScrolls',
    (tester) async {
      tester.view.physicalSize = const Size(900, 240);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pumpFailure(tester);

      expect(tester.takeException(), isNull);
      final before = tester.getRect(_message);
      expect(before.bottom, greaterThan(240));
      await tester.dragFrom(const Offset(450, 150), const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(tester.getRect(_message).bottom, lessThanOrEqualTo(240));
    },
  );
}

final Finder _message = find.textContaining(
  'Maestro could not initialize local security',
);

Future<void> _pumpFailure(WidgetTester tester) async {
  Widget? failure;
  await app.runMaestroStartup(
    readinessSignal: null,
    initializeWindow: () async => _RecordingDesktopWindowPort(),
    getSupportDirectory: () async => throw StateError('startup failure'),
    runApplication: (widget) => failure = widget,
  );
  await tester.pumpWidget(failure!);
  await tester.pumpAndSettle();
}

final class _RecordingDesktopWindowPort implements DesktopWindowPort {
  final List<String> commands = <String>[];

  @override
  Future<void> beginDrag() async => commands.add('beginDrag');

  @override
  Future<void> minimize() async => commands.add('minimize');

  @override
  Future<bool> isMaximized() async => false;

  @override
  Future<void> toggleMaximize() async => commands.add('toggleMaximize');

  @override
  Future<void> close() async => commands.add('close');
}
