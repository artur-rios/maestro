import 'dart:typed_data';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/core/errors/failure.dart';
import 'package:maestro/core/errors/result.dart';
import 'package:maestro/features/updates/presentation/update_controller.dart';
import 'package:maestro/features/updates/presentation/update_panel.dart';
import 'package:maestro/platform/updates/manifest_verifier.dart';
import 'package:maestro/platform/updates/package_installer.dart';
import 'package:maestro/platform/updates/release_manifest.dart';
import 'package:maestro/platform/updates/update_downloader.dart';
import 'package:maestro/platform/updates/update_service.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'GivenCandidate_WhenRendered_ThenVersionSizeAndApprovalAreVisible',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: UpdatePanel(
            createController: () => UpdateController(service: _service()),
          ),
        ),
      );
      expect(find.byKey(const Key('updates-section')), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('updates-section')),
          matching: find.byType(Card),
        ),
        findsNothing,
      );
      expect(find.text('Check for updates'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenResponsiveUpdatePanel_WhenRendered_ThenCheckActionIsCompactOnDesktopAndFullWidthOnNarrowScreens',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(640, 480);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          home: UpdatePanel(
            createController: () => UpdateController(service: _service()),
          ),
        ),
      );

      final section = find.byKey(const Key('updates-section'));
      final checkAction = find.widgetWithText(
        OutlinedButton,
        'Check for updates',
      );
      expect(
        tester.getSize(checkAction).width,
        lessThan(tester.getSize(section).width / 2),
      );

      tester.view.physicalSize = const Size(400, 480);
      await tester.pump();
      expect(
        tester.getSize(checkAction).width,
        tester.getSize(section).width - 32,
      );
      expect(tester.getSize(checkAction).height, greaterThanOrEqualTo(44));
    },
  );

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenAnUpdateAndTextAt${scale}TimesItsSize_WhenOfferedInTheSmallestPane_ThenEveryActionIsAtLeast44HighAndNothingOverflows',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await _open(tester, _answering(_release('0.2.0')));

        final bar = find.widgetWithText(
          MaestroSectionBar,
          'Application updates',
        );
        expect(tester.getSize(bar).height, 36);
        for (final action in <Finder>[
          find.widgetWithText(OutlinedButton, 'Check for updates'),
          find.widgetWithText(TextButton, 'Decline update'),
          find.widgetWithText(FilledButton, 'Download and install'),
        ]) {
          expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
          expect(action.hitTestable(), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'GivenEachAnswerToACheck_WhenShown_ThenItsMessageHasItsTonesIcon',
    (tester) async {
      for (final (service, words, tone)
          in <(UpdateService?, String, BifrostTone)>[
            (null, 'Updates are unavailable', BifrostTone.warning),
            (
              _answering(_release('0.1.0')),
              'already up to date',
              BifrostTone.success,
            ),
            (
              _answering(
                const FailureResult<VerifiedReleaseManifest>(
                  PlatformFailure(code: 'x', message: 'Unreachable.'),
                ),
              ),
              'Unreachable. Try again later.',
              BifrostTone.error,
            ),
          ]) {
        await _open(tester, service);
        _expectMessage(tester, words, tone);
      }
    },
  );

  testWidgets(
    'GivenAnOfferedUpdate_WhenDeclinedOrFailedOrStaged_ThenItsMessageHasItsTonesIcon',
    (tester) async {
      await _open(tester, _answering(_release('0.2.0')));
      await tester.tap(find.text('Decline update'));
      await tester.pumpAndSettle();
      _expectMessage(tester, 'Update declined.', BifrostTone.info);

      await _open(tester, _answering(_release('0.2.0'), installs: false));
      await tester.tap(find.text('Download and install'));
      await tester.pumpAndSettle();
      _expectMessage(tester, 'were preserved', BifrostTone.error);

      await _open(tester, _answering(_release('0.2.0')));
      await tester.tap(find.text('Download and install'));
      await tester.pumpAndSettle();
      _expectMessage(tester, 'was staged', BifrostTone.success);
    },
  );
}

void _expectMessage(WidgetTester tester, String words, BifrostTone tone) {
  final feedback = find.ancestor(
    of: find.textContaining(words),
    matching: find.byType(MaestroFeedback),
  );
  expect(feedback, findsOneWidget, reason: words);
  expect(tester.widget<MaestroFeedback>(feedback).tone, tone, reason: words);
  expect(
    find.ancestor(
      of: feedback,
      matching: find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.liveRegion == true,
      ),
    ),
    findsOneWidget,
    reason: words,
  );
}

/// The panel, as wide as the pane of a project's page in the smallest window,
/// after it was asked for updates.
Future<void> _open(WidgetTester tester, UpdateService? service) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(564, 1200);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: maestroTheme(Brightness.light),
      home: UpdatePanel(
        createController: () => UpdateController(service: service),
      ),
    ),
  );
  await tester.tap(find.text('Check for updates'));
  await tester.pumpAndSettle();
}

final ReleaseArtifact _artifact = ReleaseArtifact(
  platform: 'linux',
  architecture: 'x64',
  packageType: 'appimage',
  url: Uri.parse('https://example.org/maestro.AppImage'),
  size: 48213760,
  sha256: '9f2c4be1a07d6e3f58c1b2a4d9e0f7a6b5c4d3e2f1a0b9c8d7e6f5a4b3c2d1e0',
);

Result<VerifiedReleaseManifest> _release(String version) =>
    Success<VerifiedReleaseManifest>(
      VerifiedReleaseManifest(
        manifest: ReleaseManifest(
          version: version,
          publishedAt: DateTime.utc(2026, 12, 19, 9, 30),
          keyExpiresAt: DateTime.utc(2027, 12, 31),
          artifacts: <ReleaseArtifact>[_artifact],
        ),
        artifact: _artifact,
      ),
    );

/// A service whose release manifest is [answer], and whose installer installs
/// or, when [installs] is false, fails.
UpdateService _answering(
  Result<VerifiedReleaseManifest> answer, {
  bool installs = true,
}) => UpdateService(
  installedVersion: '0.1.0',
  source: const _SignedSource(),
  verifier: _AnsweringVerifier(answer),
  downloader: const _StagingDownloader(),
  installer: _AnsweringInstaller(installs: installs),
);

final class _SignedSource implements UpdateManifestSource {
  const _SignedSource();

  @override
  Future<Result<SignedManifestPayload>> fetch() async =>
      Success<SignedManifestPayload>(
        SignedManifestPayload(manifest: Uint8List(0), signature: Uint8List(0)),
      );
}

final class _AnsweringVerifier implements ReleaseManifestVerifier {
  const _AnsweringVerifier(this.answer);

  final Result<VerifiedReleaseManifest> answer;

  @override
  Result<VerifiedReleaseManifest> verify(dynamic _, dynamic _) => answer;
}

final class _StagingDownloader implements UpdateDownloader {
  const _StagingDownloader();

  @override
  Future<Result<StagedUpdate>> download(ReleaseArtifact artifact) async =>
      Success<StagedUpdate>(
        StagedUpdate(artifact: artifact, path: '/tmp/staged'),
      );
}

final class _AnsweringInstaller implements PackageInstaller {
  const _AnsweringInstaller({required this.installs});

  final bool installs;

  @override
  Future<Result<void>> install(StagedUpdate _) async => installs
      ? const Success<void>(null)
      : const FailureResult<void>(
          PlatformFailure(code: 'x', message: 'The installer failed.'),
        );
}

UpdateService _service() => UpdateService(
  installedVersion: '0.1.0',
  source: _Source(),
  verifier: _Verifier(),
  downloader: _Downloader(),
  installer: _Installer(),
);

final class _Source implements UpdateManifestSource {
  @override
  Future<Result<SignedManifestPayload>> fetch() => throw UnimplementedError();
}

final class _Verifier implements ReleaseManifestVerifier {
  @override
  Result<VerifiedReleaseManifest> verify(dynamic _, dynamic _) =>
      throw UnimplementedError();
}

final class _Downloader implements UpdateDownloader {
  @override
  Future<Result<StagedUpdate>> download(ReleaseArtifact _) =>
      throw UnimplementedError();
}

final class _Installer implements PackageInstaller {
  @override
  Future<Result<void>> install(StagedUpdate _) => throw UnimplementedError();
}
