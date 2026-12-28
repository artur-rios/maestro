import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/app/maestro_feedback.dart';
import 'package:maestro/app/maestro_frame.dart';
import 'package:maestro/app/maestro_theme.dart';
import 'package:maestro/core/errors/failure.dart';
import 'package:maestro/core/errors/result.dart';
import 'package:maestro/features/appearance/application/appearance_preference_repository.dart';
import 'package:maestro/features/appearance/domain/appearance_mode.dart';
import 'package:maestro/features/appearance/presentation/appearance_controller.dart';
import 'package:maestro/features/authentication/application/authentication_service.dart';
import 'package:maestro/features/authentication/application/external_authentication_ports.dart';
import 'package:maestro/features/authentication/domain/authentication_models.dart';
import 'package:maestro/features/authentication/domain/external_authentication_models.dart';
import 'package:maestro/features/authentication/presentation/authentication_controller.dart';
import 'package:maestro/features/authentication/presentation/authentication_page.dart';
import 'package:maestro/features/authentication/presentation/authentication_settings_controller.dart';
import 'package:maestro/features/authentication/presentation/recovery_code_dialog.dart';
import 'package:maestro/platform/auth/authentication_port.dart';
import 'package:maestro/platform/common/capability.dart';
import 'package:maestro/platform/window/desktop_window_port.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'GivenSignedOutChrome_WhenTabbing_ThenTitleActionsLeadIntoAuthenticationForm',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.pumpAndSettle();

      final landmarks = <Finder>[
        find.byTooltip('Appearance'),
        find.bySemanticsLabel('Minimize Maestro'),
        find.bySemanticsLabel('Maximize Maestro'),
        find.bySemanticsLabel('Close Maestro'),
        find.bySemanticsLabel('Sign in with Windows'),
      ];
      for (final landmark in landmarks) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_primaryFocusIsWithin(tester, landmark), isTrue);
      }
    },
  );

  testWidgets(
    'GivenNarrowAuthentication_WhenAppearanceMenuOpens_ThenEveryModeRemainsVisible',
    (tester) async {
      tester.view.physicalSize = const Size(600, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Appearance'));
      await tester.pumpAndSettle();

      expect(find.text('System'), findsOneWidget);
      expect(find.text('Light'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      _expectContainedAndHitTestable(
        tester,
        find.widgetWithText(CheckedPopupMenuItem<AppearanceMode>, 'System'),
      );
      _expectContainedAndHitTestable(
        tester,
        find.widgetWithText(CheckedPopupMenuItem<AppearanceMode>, 'Light'),
      );
      _expectContainedAndHitTestable(
        tester,
        find.widgetWithText(CheckedPopupMenuItem<AppearanceMode>, 'Dark'),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'GivenAuthenticationFailure_WhenShown_ThenSemanticAccentAndTextRemainAccessible',
    (tester) async {
      final service = _authenticationService(
        operatingSystemResult: const FailureResult<void>(
          SecurityFailure(
            code: 'authentication.operating_system.denied',
            message: 'Operating-system authentication was denied.',
          ),
        ),
      );
      await tester.pumpWidget(_testApp(service));
      await tester.tap(find.bySemanticsLabel('Sign in with Windows'));
      await tester.pumpAndSettle();

      final feedback = find.byKey(const Key('authentication-error-feedback'));
      expect(feedback, findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp(r'^Authentication error')),
        findsOneWidget,
      );
      expect(find.text('Authentication was not successful.'), findsOneWidget);
      final decoration = tester.widget<DecoratedBox>(feedback).decoration;
      expect((decoration as BoxDecoration).border, isNotNull);
      expect(
        tester.getTopLeft(find.byType(TextField).first).dy -
            tester.getBottomLeft(feedback).dy,
        closeTo(8, 0.01),
      );
    },
  );

  testWidgets(
    'GivenAuthenticationForm_WhenRendered_ThenControlsUseSharedVerticalRhythm',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.pumpAndSettle();

      final title = find.text('Local authentication');
      final operatingSystem = find.widgetWithText(
        FilledButton,
        'Sign in with Windows',
      );
      final fields = find.byType(TextField);
      final email = fields.at(0);
      final password = fields.at(1);
      final emailAction = find.widgetWithText(FilledButton, 'Sign in');

      expect(
        tester.getTopLeft(operatingSystem).dy - tester.getBottomLeft(title).dy,
        closeTo(16, 0.01),
      );
      expect(
        tester.getTopLeft(password).dy - tester.getBottomLeft(email).dy,
        closeTo(12, 0.01),
      );
      expect(
        tester.getTopLeft(emailAction).dy - tester.getBottomLeft(password).dy,
        closeTo(16, 0.01),
      );
    },
  );

  testWidgets(
    'GivenSignedOutApp_WhenShown_ThenFocusedAuthenticationUsesWindowChrome',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('maestro-window-chrome')), findsOneWidget);
      expect(
        find.byKey(const Key('authentication-identity-panel')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('authentication-form-panel')),
        findsOneWidget,
      );
      expect(find.byType(AppBar), findsNothing);
    },
  );

  testWidgets(
    'GivenTheIdentityPanel_WhenShown_ThenTheMarkHeadsItAt32PixelsAndSaysNothing',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.pumpAndSettle();
      final panel = find.byKey(const Key('authentication-identity-panel'));
      final mark = find.descendant(of: panel, matching: find.byType(Image));

      expect(mark, findsOneWidget);
      expect(tester.getSize(mark), const Size.square(32));
      final image = tester.widget<Image>(mark);
      expect((image.image as AssetImage).assetName, 'assets/brand/mark.png');
      expect(image.excludeFromSemantics, isTrue);
      expect(
        find.descendant(of: mark, matching: find.byType(Semantics)),
        findsNothing,
      );
      expect(find.byIcon(Icons.account_tree_outlined), findsNothing);
      final name = find.descendant(of: panel, matching: find.text('Maestro'));
      expect(tester.getRect(mark).bottom, lessThan(tester.getRect(name).top));
      expect(tester.getRect(mark).left, tester.getRect(name).left);
    },
  );

  testWidgets('GivenNarrowSignedOutApp_WhenShown_ThenIdentityPanelCollapses', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(600, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_testApp(_authenticationService()));

    expect(
      find.byKey(const Key('authentication-identity-panel')),
      findsNothing,
    );
    expect(find.byKey(const Key('authentication-form-panel')), findsOneWidget);
  });

  testWidgets('GivenSignedOut_WhenRendered_ThenProtectedShellIsHidden', (
    tester,
  ) async {
    var protectedBuilds = 0;

    await tester.pumpWidget(
      _testApp(
        _authenticationService(),
        authenticatedBuilder: (_) {
          protectedBuilds++;
          return const Text('Foundation ready');
        },
      ),
    );

    expect(find.text('Foundation ready'), findsNothing);
    expect(find.text('Sign in with Windows'), findsOneWidget);
    expect(protectedBuilds, 0);
  });

  testWidgets(
    'GivenOperatingSystemApproval_WhenSelected_ThenProtectedShellIsVisible',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));

      await tester.tap(find.bySemanticsLabel('Sign in with Windows'));
      await tester.pumpAndSettle();

      expect(find.text('Foundation ready'), findsOneWidget);
      expect(find.bySemanticsLabel('Sign out'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenOperatingSystemDenial_WhenCompleted_ThenEmailPasswordFallbackIsVisible',
    (tester) async {
      final service = _authenticationService(
        operatingSystemResult: const FailureResult<void>(
          SecurityFailure(
            code: 'authentication.operating_system.denied',
            message: 'Operating-system authentication was denied.',
          ),
        ),
      );
      await tester.pumpWidget(_testApp(service));

      await tester.tap(find.bySemanticsLabel('Sign in with Windows'));
      await tester.pumpAndSettle();

      expect(find.text('Authentication was not successful.'), findsOneWidget);
      expect(find.bySemanticsLabel('Email address'), findsOneWidget);
      expect(find.bySemanticsLabel('Password'), findsOneWidget);
      expect(find.bySemanticsLabel('Sign in'), findsOneWidget);
      expect(find.text('Foundation ready'), findsNothing);
    },
  );

  testWidgets(
    'GivenAccountCreationMode_WhenOperatingSystemIsUnavailable_ThenDirectEmailSignInIsRestored',
    (tester) async {
      final service = _authenticationService(
        operatingSystemResult: const FailureResult<void>(
          PlatformFailure(
            code: 'authentication.operating_system.unavailable',
            message: 'Operating-system authentication is unavailable.',
          ),
        ),
      );
      await tester.pumpWidget(_testApp(service));
      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pump();
      expect(
        find.widgetWithText(FilledButton, 'Create local account'),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel('Sign in with Windows'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Sign in'), findsOneWidget);
      expect(
        find.widgetWithText(FilledButton, 'Create local account'),
        findsNothing,
      );
      expect(find.text('Authentication was not successful.'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenShortNewPassword_WhenSubmitted_ThenLengthAndStrengthGuidanceIsVisible',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));

      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pump();
      await tester.enterText(
        find.bySemanticsLabel('Email address'),
        'new@example.com',
      );
      await tester.enterText(find.bySemanticsLabel('Password'), 'short');
      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pumpAndSettle();

      expect(
        find.text('Password must contain at least 8 characters.'),
        findsOneWidget,
      );
      expect(find.text('Choose a strong, unique password.'), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).last)
            .controller
            .text,
        isEmpty,
      );
      expect(find.text('Foundation ready'), findsNothing);
    },
  );

  testWidgets(
    'GivenMalformedEmail_WhenCreatingAccount_ThenEmailGuidanceIsVisibleAndContentStaysProtected',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pump();
      await tester.enterText(
        find.bySemanticsLabel('Email address'),
        'person@@example.com',
      );
      await tester.enterText(
        find.bySemanticsLabel('Password'),
        'strong-password',
      );

      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(find.text('Foundation ready'), findsNothing);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).last)
            .controller
            .text,
        isEmpty,
      );
    },
  );

  testWidgets(
    'GivenBlankEmail_WhenSigningIn_ThenEmailGuidanceIsVisibleAndContentStaysProtected',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.enterText(find.bySemanticsLabel('Email address'), '   ');
      await tester.enterText(
        find.bySemanticsLabel('Password'),
        'strong-password',
      );

      await tester.tap(find.bySemanticsLabel('Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email address.'), findsOneWidget);
      expect(find.text('Foundation ready'), findsNothing);
    },
  );

  testWidgets(
    'GivenExistingEmail_WhenAccountCreated_ThenCredentialNeutralErrorIsVisible',
    (tester) async {
      final users = _MemoryAuthenticationRepository()
        ..users.add(_passwordUser(email: 'person@example.com'));
      await tester.pumpWidget(_testApp(_authenticationService(users: users)));

      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pump();
      await tester.enterText(
        find.bySemanticsLabel('Email address'),
        'PERSON@example.com',
      );
      await tester.enterText(
        find.bySemanticsLabel('Password'),
        'strong-password',
      );
      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pumpAndSettle();

      expect(
        find.text('Account creation could not be completed.'),
        findsOneWidget,
      );
      expect(
        find.text('An account already exists for this email address.'),
        findsNothing,
      );
      expect(find.text('Foundation ready'), findsNothing);
    },
  );

  testWidgets(
    'GivenInvalidCredentials_WhenSigningIn_ThenCredentialNeutralErrorIsVisible',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));

      await tester.enterText(
        find.bySemanticsLabel('Email address'),
        'unknown@example.com',
      );
      await tester.enterText(
        find.bySemanticsLabel('Password'),
        'wrong-password',
      );
      await tester.tap(find.bySemanticsLabel('Sign in'));
      await tester.pumpAndSettle();

      expect(find.text('Authentication was not successful.'), findsOneWidget);
      expect(
        find.text('The email address or password is invalid.'),
        findsNothing,
      );
      expect(find.text('Foundation ready'), findsNothing);
    },
  );

  testWidgets('GivenAuthenticated_WhenSigningOut_ThenProtectedShellIsRemoved', (
    tester,
  ) async {
    final users = _MemoryAuthenticationRepository()
      ..users.add(_passwordUser(email: 'person@example.com'));
    await tester.pumpWidget(
      _testApp(
        _authenticationService(
          users: users,
          verifiers: _MemoryPasswordVerifierStore()
            ..values['verifier-person'] = 'strong-password',
        ),
      ),
    );
    await tester.enterText(
      find.bySemanticsLabel('Email address'),
      'person@example.com',
    );
    await tester.enterText(
      find.bySemanticsLabel('Password'),
      'strong-password',
    );
    await tester.tap(find.bySemanticsLabel('Sign in'));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Sign out'));
    await tester.pumpAndSettle();

    expect(find.text('Foundation ready'), findsNothing);
    expect(find.text('Sign in with Windows'), findsOneWidget);
  });

  testWidgets(
    'GivenValidAccountDetails_WhenCreated_ThenWorkspaceWaitsForRecoveryCodeAcknowledgement',
    (tester) async {
      final hashing = Completer<String>();
      final service = _authenticationService(
        hasher: _CompletingPasswordHasher(hashing),
      );
      var protectedBuilds = 0;
      await tester.pumpWidget(
        _testApp(
          service,
          authenticatedBuilder: (_) {
            protectedBuilds++;
            return const Text('Foundation ready');
          },
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AuthenticationPage)),
      );
      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pump();
      await tester.enterText(
        find.bySemanticsLabel('Email address'),
        'new@example.com',
      );
      await tester.enterText(
        find.bySemanticsLabel('Password'),
        'strong-password',
      );

      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pump();

      expect(
        tester
            .widget<EditableText>(find.byType(EditableText).last)
            .controller
            .text,
        isEmpty,
      );
      hashing.complete('hashed-verifier');
      await tester.pumpAndSettle();

      final state = container.read(authenticationControllerProvider);
      expect(state, isA<AuthenticationRecoveryCodesPending>());
      expect(service.currentSession, isNull);
      expect(protectedBuilds, 0);
      expect(find.text('Foundation ready'), findsNothing);
      expect(find.bySemanticsLabel('Recovery codes'), findsOneWidget);
      expect(
        find.bySemanticsLabel('Acknowledge recovery codes'),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsLabel('Acknowledge recovery codes'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Recovery codes'), findsNothing);
      expect(find.text('Foundation ready'), findsOneWidget);
      expect(service.currentSession, isNotNull);
    },
  );

  testWidgets(
    'GivenSignedOutPage_WhenRendered_ThenSourceSpecificActionsAndNoResetAlternativeArePresent',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('Sign in with Windows'), findsOneWidget);
      expect(find.bySemanticsLabel('Use Windows credentials'), findsOneWidget);
      expect(find.bySemanticsLabel('Sign in'), findsOneWidget);
      expect(find.bySemanticsLabel('Create local account'), findsOneWidget);
      expect(find.bySemanticsLabel('Continue with Google'), findsOneWidget);
      expect(find.bySemanticsLabel('Recover local account'), findsOneWidget);
      expect(find.text('Sign in with email and password'), findsNothing);
      expect(find.text('Create a local account'), findsNothing);
      expect(find.textContaining('Forgot password'), findsNothing);
      expect(find.textContaining('Reset password'), findsNothing);
      expect(find.textContaining('Regenerate'), findsNothing);
    },
  );

  testWidgets(
    'GivenEmailAccount_WhenUseWindowsCredentialsTapped_ThenEmailWindowsSessionOpens',
    (tester) async {
      final users = _MemoryAuthenticationRepository()
        ..users.add(_passwordUser(email: 'person@example.com'));
      final windows = _CountingOperatingSystemAuthenticator();
      final service = _authenticationService(
        users: users,
        operatingSystemAuthentication: windows,
      );
      await tester.pumpWidget(_testApp(service));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.bySemanticsLabel('Email address'),
        'person@example.com',
      );
      await tester.tap(find.bySemanticsLabel('Use Windows credentials'));
      await tester.pumpAndSettle();

      expect(windows.attempts, 1);
      expect(service.currentSession?.userId, 'person');
      expect(service.currentSession?.source, AuthenticationSource.localWindows);
      expect(find.text('Foundation ready'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenWindowsAuthenticationUnsupported_WhenLocalAccountFormIsShown_ThenWindowsActionIsDisabledWithPasswordOrRecoveryGuidance',
    (tester) async {
      await tester.pumpWidget(
        _testApp(
          _authenticationService(),
          authenticationPort: const _CapabilityAuthenticationPort(
            Capability(
              id: 'operating-system-authentication',
              state: CapabilityState.unsupported,
              message: 'Host detail must not be rendered.',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final action = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Use Windows credentials'),
      );
      expect(action.onPressed, isNull);
      expect(
        find.text(
          'Windows credentials are unavailable. '
          'Use your local password or a recovery code.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Host detail'), findsNothing);
    },
  );

  testWidgets(
    'GivenConfiguredGoogle_WhenContinueWithGoogleTapped_ThenGoogleSessionOpens',
    (tester) async {
      final service = _authenticationService(
        googleAuthorization: const _SuccessfulGoogleAuthorization(),
        externalGateway: _SuccessfulExternalGateway(),
      );
      await tester.pumpWidget(_testApp(service));
      await tester.pumpAndSettle();

      final googleAction = find.bySemanticsLabel('Continue with Google');
      await tester.ensureVisible(googleAction);
      await tester.pump();
      await tester.tap(googleAction);
      await tester.pumpAndSettle();

      expect(service.currentSession?.userId, 'google-subject');
      expect(service.currentSession?.source, AuthenticationSource.google);
      expect(find.text('Foundation ready'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenAuthenticatedGoogleSession_WhenItExpires_ThenProtectedShellIsRemoved',
    (tester) async {
      var now = DateTime.utc(2026, 8, 5);
      void Function()? expire;
      final service = _authenticationService(
        googleAuthorization: const _SuccessfulGoogleAuthorization(),
        externalGateway: _SuccessfulExternalGateway(),
        clock: () => now,
        scheduleExpiry: (delay, onExpiry) {
          expire = onExpiry;
          return () {};
        },
      );
      await tester.pumpWidget(_testApp(service));
      await tester.pumpAndSettle();
      final googleAction = find.bySemanticsLabel('Continue with Google');
      await tester.ensureVisible(googleAction);
      await tester.pump();
      await tester.tap(googleAction);
      await tester.pumpAndSettle();
      expect(find.text('Foundation ready'), findsOneWidget);

      now = DateTime.utc(2026, 8, 5, 1);
      expire!();
      await tester.pump();

      expect(find.text('Foundation ready'), findsNothing);
      expect(find.bySemanticsLabel('Sign in'), findsOneWidget);
      expect(service.currentSession, isNull);
    },
  );

  testWidgets(
    'GivenAuthenticationSettings_WhenMalformedValuesSaved_ThenValidationGuidanceIsVisible',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.pumpAndSettle();

      final settingsAction = find.bySemanticsLabel('Authentication settings');
      await tester.ensureVisible(settingsAction);
      await tester.pump();
      await tester.tap(settingsAction);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.bySemanticsLabel('Google OAuth client ID'),
        ' ',
      );
      await tester.enterText(
        find.bySemanticsLabel('Heimdall scope UUID'),
        'not-a-uuid',
      );
      final saveAction = find.bySemanticsLabel('Save authentication settings');
      await tester.ensureVisible(saveAction);
      await tester.pump();
      await tester.tap(saveAction);
      await tester.pumpAndSettle();

      expect(
        find.text('Enter a Google OAuth client ID and Heimdall scope UUID.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Continue with Google'),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets(
    'GivenGoogleConfiguration_WhenLoadingDirtyOrSaving_ThenGoogleStaysDisabledUntilValidSaveCompletes',
    (tester) async {
      final loadCompletion = Completer<ExternalAuthenticationConfiguration?>();
      final settings = _ControllableSettingsRepository()
        ..loadCompletion = loadCompletion;
      await tester.pumpWidget(
        _testApp(_authenticationService(), settingsRepository: settings),
      );
      await tester.pump();

      FilledButton googleButton() => tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Continue with Google'),
      );

      expect(googleButton().onPressed, isNull);

      loadCompletion.complete(null);
      await tester.pumpAndSettle();
      expect(googleButton().onPressed, isNull);

      final settingsAction = find.bySemanticsLabel('Authentication settings');
      await tester.ensureVisible(settingsAction);
      await tester.pump();
      await tester.tap(settingsAction);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.bySemanticsLabel('Google OAuth client ID'),
        'desktop-client.apps.googleusercontent.com',
      );
      await tester.enterText(
        find.bySemanticsLabel('Heimdall scope UUID'),
        '9c91b0e2-bc9f-4ca7-bbb3-6d503e8e6c92',
      );
      expect(googleButton().onPressed, isNull);

      final saveCompletion = Completer<void>();
      settings.saveCompletion = saveCompletion;
      final saveAction = find.bySemanticsLabel('Save authentication settings');
      await tester.ensureVisible(saveAction);
      await tester.pump();
      await tester.tap(saveAction);
      await tester.pump();

      expect(googleButton().onPressed, isNull);
      expect(
        tester
            .widget<TextField>(
              find.widgetWithText(TextField, 'Google OAuth client ID'),
            )
            .enabled,
        isFalse,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save authentication settings'),
            )
            .onPressed,
        isNull,
      );

      saveCompletion.complete();
      await tester.pumpAndSettle();

      expect(googleButton().onPressed, isNotNull);
    },
  );

  testWidgets(
    'GivenRecoveryForm_WhenPasswordsMatchAndCodeIsUnused_ThenRecoveredSessionOpens',
    (tester) async {
      final code = RecoveryCode.generate(Random(13));
      final recoveryCodes = _RecoveryCodes()..unusedDigests.add(code.digest);
      final users = _MemoryAuthenticationRepository()
        ..users.add(_passwordUser(email: 'person@example.com'));
      final service = _authenticationService(
        users: users,
        recoveryCodes: recoveryCodes,
      );
      await tester.pumpWidget(_testApp(service));
      await tester.pumpAndSettle();

      final recoveryAction = find.bySemanticsLabel('Recover local account');
      await tester.ensureVisible(recoveryAction);
      await tester.pump();
      await tester.tap(recoveryAction);
      await tester.pump();
      await tester.enterText(
        find.bySemanticsLabel('Recovery email address'),
        'person@example.com',
      );
      await tester.enterText(
        find.bySemanticsLabel('Recovery code'),
        code.display,
      );
      await tester.enterText(
        find.bySemanticsLabel('New password'),
        'replacement-password',
      );
      await tester.enterText(
        find.bySemanticsLabel('Confirm new password'),
        'replacement-password',
      );
      final submitRecovery = find.bySemanticsLabel('Recover local account');
      await tester.ensureVisible(submitRecovery);
      await tester.pump();
      await tester.tap(submitRecovery);
      await tester.pumpAndSettle();

      expect(service.currentSession?.source, AuthenticationSource.recoveryCode);
      expect(find.text('Foundation ready'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenBusyAuthentication_WhenOperationIsPending_ThenEveryAuthenticationActionIsDisabled',
    (tester) async {
      final operatingSystem = _CompletingOperatingSystemAuthenticator();
      await tester.pumpWidget(
        _testApp(
          _authenticationService(
            operatingSystemAuthentication: operatingSystem,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final settingsAction = find.bySemanticsLabel('Authentication settings');
      await tester.ensureVisible(settingsAction);
      await tester.pump();
      await tester.tap(settingsAction);
      await tester.pumpAndSettle();
      final windowsAction = find.bySemanticsLabel('Sign in with Windows');
      await tester.ensureVisible(windowsAction);
      await tester.pump();
      await tester.tap(windowsAction);
      await tester.pump();

      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Sign in with Windows'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Sign in'))
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Authentication settings'),
            )
            .onPressed,
        isNull,
      );
      for (final label in <String>[
        'Email address',
        'Password',
        'Google OAuth client ID',
        'Heimdall scope UUID',
      ]) {
        final field = tester.widget<TextField>(
          find.byWidgetPredicate(
            (widget) =>
                widget is TextField && widget.decoration?.labelText == label,
          ),
        );
        expect(field.enabled, isFalse, reason: label);
      }
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Save authentication settings'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Use Windows credentials'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Continue with Google'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<TextButton>(
              find.widgetWithText(TextButton, 'Recover local account'),
            )
            .onPressed,
        isNull,
      );

      operatingSystem.complete(
        const FailureResult<void>(
          SecurityFailure(
            code: 'authentication.operating_system.denied',
            message: 'Denied.',
          ),
        ),
      );
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'GivenRecoveryCodesPending_WhenUsingKeyboard_ThenFocusCannotEscapeOrBypassAcknowledgement',
    (tester) async {
      final windows = _CountingOperatingSystemAuthenticator();
      await tester.pumpWidget(
        _testApp(
          _authenticationService(operatingSystemAuthentication: windows),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pump();
      await tester.enterText(
        find.bySemanticsLabel('Email address'),
        'new@example.com',
      );
      await tester.enterText(
        find.bySemanticsLabel('Password'),
        'strong-password',
      );
      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pumpAndSettle();

      final dialog = find.byType(RecoveryCodeDialog);
      final acknowledgement = find.bySemanticsLabel(
        'Acknowledge recovery codes',
      );
      expect(_primaryFocusIsWithin(tester, acknowledgement), isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(dialog, findsOneWidget);

      for (var index = 0; index < 15; index++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_primaryFocusIsWithin(tester, dialog), isTrue);
      }
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(_primaryFocusIsWithin(tester, dialog), isTrue);
      expect(windows.attempts, 0);

      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Acknowledge recovery codes'),
          )
          .focusNode!
          .requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(dialog, findsNothing);
      expect(find.text('Foundation ready'), findsOneWidget);
      expect(windows.attempts, 0);
    },
  );

  testWidgets(
    'GivenRecoveryCodesPending_WhenPageUnmounts_ThenPlaintextIsClearedAndCannotBeShownAgain',
    (tester) async {
      final service = _authenticationService();
      final container = ProviderContainer(
        overrides: [
          authenticationServiceProvider.overrideWithValue(service),
          authenticationPortProvider.overrideWithValue(
            const _CapabilityAuthenticationPort(
              Capability(
                id: 'operating-system-authentication',
                state: CapabilityState.available,
                message: 'Windows credentials are available.',
              ),
            ),
          ),
          authenticationSettingsRepositoryProvider.overrideWithValue(
            _Settings(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final appearanceController = AppearanceController(
        repository: _AppearancePreferenceRepository(),
        initialMode: AppearanceMode.system,
      );
      addTearDown(appearanceController.dispose);

      Widget retainedApp({required bool showPage}) {
        return UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: maestroTheme(Brightness.light),
            home: showPage
                ? AuthenticationPage(
                    appearanceController: appearanceController,
                    window: const NoopDesktopWindowPort(),
                    authenticatedBuilder: (_) => const Text('Foundation ready'),
                  )
                : const SizedBox.shrink(),
          ),
        );
      }

      await tester.pumpWidget(retainedApp(showPage: true));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pump();
      await tester.enterText(
        find.bySemanticsLabel('Email address'),
        'new@example.com',
      );
      await tester.enterText(
        find.bySemanticsLabel('Password'),
        'strong-password',
      );
      await tester.tap(find.bySemanticsLabel('Create local account'));
      await tester.pumpAndSettle();
      final pending = container.read(
        authenticationControllerProvider,
      ) as AuthenticationRecoveryCodesPending;
      final plaintext = pending.recoveryCodes;
      expect(plaintext, isNotEmpty);

      await tester.pumpWidget(retainedApp(showPage: false));
      await tester.pumpAndSettle();

      expect(plaintext, isEmpty);
      expect(
        container.read(authenticationControllerProvider),
        isA<AuthenticationSignedOut>(),
      );
      expect(service.currentSession, isNull);

      await tester.pumpWidget(retainedApp(showPage: true));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Recovery codes'), findsNothing);
    },
  );

  testWidgets(
    'GivenPendingAuthentication_WhenSignedOut_ThenLateSuccessNeverBuildsProtectedContent',
    (tester) async {
      final operatingSystem = _CompletingOperatingSystemAuthenticator();
      final service = _authenticationService(
        operatingSystemAuthentication: operatingSystem,
      );
      var protectedBuilds = 0;
      await tester.pumpWidget(
        _testApp(
          service,
          authenticatedBuilder: (_) {
            protectedBuilds++;
            return const Text('Foundation ready');
          },
        ),
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AuthenticationPage)),
      );
      await tester.tap(find.bySemanticsLabel('Sign in with Windows'));
      await tester.pump();

      container.read(authenticationControllerProvider.notifier).signOut();
      await tester.pump();
      operatingSystem.complete(const Success<void>(null));
      await tester.pumpAndSettle();

      expect(protectedBuilds, 0);
      expect(find.text('Foundation ready'), findsNothing);
      expect(find.text('Sign in with Windows'), findsOneWidget);
      expect(service.currentSession, isNull);
    },
  );

  for (final width in <double>[760, 900, 1280]) {
    testWidgets(
      'GivenTheWindowAt${width.toInt()}Pixels_WhenSignedOut_ThenIdentityAndFormFloatAsTwoPanes',
      (tester) async {
        _window(tester, Size(width, 640));
        await tester.pumpWidget(_testApp(_authenticationService()));
        await tester.pumpAndSettle();

        Finder paneOf(String key) => find.ancestor(
          of: find.byKey(Key(key)),
          matching: find.byType(MaestroPane),
        );
        expect(find.byType(MaestroPane), findsNWidgets(2));
        expect(paneOf('authentication-identity-panel'), findsOneWidget);
        expect(paneOf('authentication-form-panel'), findsOneWidget);
        final identity = tester.getRect(
          paneOf('authentication-identity-panel'),
        );
        final form = tester.getRect(paneOf('authentication-form-panel'));
        const gap = BifrostSizes.panelGap;
        expect(identity.left, gap);
        expect(form.left - identity.right, gap);
        expect(form.right, width - gap);
        expect(form.width, identity.width);
        for (final pane in <Rect>[identity, form]) {
          expect(pane.top, 36, reason: 'right under the title bar');
          expect(pane.bottom, 640 - gap);
        }
      },
    );
  }

  testWidgets(
    'GivenTheWindowUnder760Pixels_WhenSignedOut_ThenTheFormIsTheOnePane',
    (tester) async {
      _window(tester, const Size(759, 640));
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.pumpAndSettle();

      expect(find.byType(MaestroPane), findsOneWidget);
      expect(
        tester.getRect(find.byType(MaestroPane)),
        const Rect.fromLTRB(8, 36, 759 - 8, 640 - 8),
      );
    },
  );

  for (final (form, open, labels) in <(String, String?, List<String>)>[
    ('SignIn', null, <String>['Email address', 'Password']),
    (
      'Recovery',
      'Recover local account',
      <String>[
        'Recovery email address',
        'Recovery code',
        'New password',
        'Confirm new password',
      ],
    ),
    (
      'Settings',
      'Authentication settings',
      <String>['Google OAuth client ID', 'Heimdall scope UUID'],
    ),
  ]) {
    testWidgets(
      'GivenThe${form}Fields_WhenDrawn_ThenTheirBordersAreTheThemes',
      (tester) async {
        await tester.pumpWidget(_testApp(_authenticationService()));
        await tester.pumpAndSettle();
        if (open != null) await _press(tester, open);

        final theme = Theme.of(
          tester.element(find.byKey(const Key('authentication-form-panel'))),
        ).inputDecorationTheme;
        for (final label in labels) {
          final field = find.widgetWithText(TextField, label);
          expect(
            tester.widget<TextField>(field).decoration!.border,
            isNull,
            reason: '$label has a border of its own',
          );
          expect(
            tester
                .widget<InputDecorator>(
                  find.descendant(
                    of: field,
                    matching: find.byType(InputDecorator),
                  ),
                )
                .decoration
                .enabledBorder,
            theme.enabledBorder,
            reason: label,
          );
          expect(
            tester.getSize(field).height,
            BifrostSizes.control,
            reason: label,
          );
        }
      },
    );
  }

  testWidgets(
    'GivenAuthenticationFailure_WhenShown_ThenItIsAnErrorMessageWithAnIconInItsLiveRegion',
    (tester) async {
      await tester.pumpWidget(_testApp(_deniedService()));
      await tester.pumpAndSettle();
      await _press(tester, 'Sign in with Windows');

      final box = find.byKey(const Key('authentication-error-feedback'));
      final feedback = find.descendant(
        of: box,
        matching: find.byType(MaestroFeedback),
      );
      expect(tester.widget<MaestroFeedback>(feedback).tone, BifrostTone.error);
      expect(
        find.descendant(
          of: feedback,
          matching: find.byIcon(BifrostTone.error.icon),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: feedback,
          matching: find.text('Authentication was not successful.'),
        ),
        findsOneWidget,
      );
      final decoration =
          tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
      expect(decoration.border!.isUniform, isTrue, reason: 'no coloured edge');
      final region = tester.widget<Semantics>(
        find.ancestor(of: box, matching: find.byType(Semantics)).first,
      );
      expect(region.properties.liveRegion, isTrue);
      expect(region.properties.label, 'Authentication error');
    },
  );

  testWidgets(
    'GivenPasswordsThatDiffer_WhenRecovering_ThenTheMessageCarriesTheErrorIcon',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.pumpAndSettle();
      await _mismatchedRecovery(tester);

      _expectErrorMessage(tester, 'New passwords do not match.');
    },
  );

  testWidgets(
    'GivenSettingsThatAreRefused_WhenSaved_ThenTheMessageCarriesTheErrorIcon',
    (tester) async {
      await tester.pumpWidget(_testApp(_authenticationService()));
      await tester.pumpAndSettle();
      await _refusedSettings(tester);

      final container = ProviderScope.containerOf(
        tester.element(find.byType(AuthenticationPage)),
      );
      final state = container.read(
        authenticationSettingsControllerProvider,
      ) as AuthenticationConfigurationError;
      _expectErrorMessage(tester, state.message);
    },
  );

  for (final scale in <double>[1, 1.5, 2]) {
    testWidgets(
      'GivenTextAt${scale}TimesInTheSmallestWindow_WhenAuthenticationIsBusy_ThenTheIndicatorIsInViewWhereverTheFormIsScrolled',
      (tester) async {
        _window(tester, _smallest, textScale: scale);
        await tester.pumpWidget(
          _testApp(
            _authenticationService(
              operatingSystemAuthentication:
                  _CompletingOperatingSystemAuthenticator(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sign in with Windows'));
        await tester.pump();

        final indicator = find.byType(CircularProgressIndicator);
        expect(
          find.bySemanticsLabel('Authentication in progress'),
          findsOneWidget,
        );
        final pane = tester.getRect(
          find.ancestor(
            of: find.byKey(const Key('authentication-form-panel')),
            matching: find.byType(MaestroPane),
          ),
        );
        void expectInView() {
          final rect = tester.getRect(indicator);
          expect(rect.top, greaterThanOrEqualTo(pane.top));
          expect(rect.bottom, lessThanOrEqualTo(pane.bottom));
        }

        expectInView();
        await tester.drag(_formScroll, const Offset(0, -2000));
        await tester.pump();
        expectInView();
        expect(tester.takeException(), isNull);
      },
    );

    for (final (name, denied, open, last)
        in <
          (String, bool, Future<void> Function(WidgetTester tester)?, String)
        >[
          ('SignIn', false, null, 'Authentication settings'),
          (
            'Error',
            true,
            (tester) => _press(tester, 'Sign in with Windows'),
            'Authentication settings',
          ),
          (
            'CreateAccount',
            false,
            (tester) => _press(tester, 'Create local account'),
            'Authentication settings',
          ),
          (
            'RecoveryMismatch',
            false,
            _mismatchedRecovery,
            'Authentication settings',
          ),
          (
            'RefusedSettings',
            false,
            _refusedSettings,
            'Save authentication settings',
          ),
        ]) {
      testWidgets(
        'GivenTextAt${scale}TimesInTheSmallestWindow_WhenThe${name}FormIsShown_ThenItsLastControlIsReachedAndNothingOverflows',
        (tester) async {
          _window(tester, _smallest, textScale: scale);
          await tester.pumpWidget(
            _testApp(denied ? _deniedService() : _authenticationService()),
          );
          await tester.pumpAndSettle();
          await open?.call(tester);

          final control = find.text(last);
          await tester.ensureVisible(control);
          await tester.pumpAndSettle();
          expect(control.hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }

    testWidgets(
      'GivenTextAt${scale}TimesInTheSmallestWindow_WhenRecoveryCodesAreShown_ThenEveryCodeIsReachedAndTheActionStaysInView',
      (tester) async {
        _window(tester, _smallest, textScale: scale);
        await tester.pumpWidget(_testApp(_authenticationService()));
        await tester.pumpAndSettle();
        await _createAccount(tester);

        final acknowledge = find.widgetWithText(
          FilledButton,
          'Acknowledge recovery codes',
        );
        expect(acknowledge.hitTestable(), findsOneWidget);
        final codes = find.byType(SelectableText);
        await tester.ensureVisible(codes.last);
        await tester.pumpAndSettle();
        expect(codes.last.hitTestable(), findsOneWidget);
        expect(acknowledge.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'GivenRecoveryCodesPending_WhenLeftByTheBarrierEscapeOrBack_ThenOnlyTheButtonLeavesThem',
    (tester) async {
      _window(tester, _smallest);
      final service = _authenticationService();
      await tester.pumpWidget(_testApp(service));
      await tester.pumpAndSettle();
      await _createAccount(tester);
      final dialog = find.byType(RecoveryCodeDialog);
      expect(dialog, findsOneWidget);
      expect(
        find.descendant(of: dialog, matching: find.byType(BifrostDialogLayout)),
        findsOneWidget,
      );

      for (final leave in <Future<void> Function()>[
        () => tester.tapAt(const Offset(20, 320)),
        () => tester.tapAt(const Offset(880, 620)),
        () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
        // Unanswered, the system's back would close the application.
        () async => expect(await tester.binding.handlePopRoute(), isTrue),
      ]) {
        await leave();
        await tester.pumpAndSettle();
        expect(dialog, findsOneWidget);
        expect(service.currentSession, isNull);
      }

      await tester.tap(find.text('Acknowledge recovery codes'));
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.text('Foundation ready'), findsOneWidget);
    },
  );

  testWidgets(
    'GivenRecoveryCodesPending_WhenTheTitleBarIsUsed_ThenTheWindowStillAnswers',
    (tester) async {
      final window = _RecordingWindow();
      await tester.pumpWidget(
        _testApp(_authenticationService(), window: window),
      );
      await tester.pumpAndSettle();
      await _createAccount(tester);

      await tester.tap(find.byTooltip('Minimize Maestro'));
      await tester.pump();
      await tester.drag(find.text('Maestro').first, const Offset(40, 0));
      await tester.pump();
      await tester.tap(find.byTooltip('Close Maestro'));
      await tester.pump();

      expect(window.commands, <String>['minimize', 'beginDrag', 'close']);
    },
  );

  for (final (mode, system) in <(ThemeMode, Brightness)>[
    (ThemeMode.dark, Brightness.light),
    (ThemeMode.light, Brightness.dark),
  ]) {
    testWidgets(
      'GivenThe${mode.name}AppOnA${system.name}System_WhenRecoveryCodesAreShown_ThenPagePanesDialogAndBarrierFollowTheApp',
      (tester) async {
        tester.platformDispatcher.platformBrightnessTestValue = system;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await tester.pumpWidget(
          _testApp(_authenticationService(), themeMode: mode),
        );
        await tester.pumpAndSettle();
        await _createAccount(tester);

        final theme = maestroTheme(
          mode == ThemeMode.dark ? Brightness.dark : Brightness.light,
        );
        final colors = theme.extension<BifrostColors>()!;
        Color? material(Finder of) => tester
            .widget<Material>(
              find.descendant(of: of, matching: find.byType(Material)).first,
            )
            .color;
        expect(
          material(find.byType(AlertDialog)),
          theme.dialogTheme.backgroundColor,
        );
        expect(material(find.byType(MaestroPane).last), colors.background);
        expect(
          tester
              .widget<SelectableText>(find.byType(SelectableText).first)
              .style,
          BifrostTextStyles.mono.copyWith(color: colors.text),
        );
        final barrier = tester
            .widgetList<ModalBarrier>(find.byType(ModalBarrier))
            .where((barrier) => barrier.color != null)
            .single
            .color!;
        expect(barrier.withValues(alpha: 1), theme.colorScheme.scrim);
        expect(barrier.a, closeTo(0.54, 0.01));
      },
    );
  }
}

/// The smallest window Maestro has.
const Size _smallest = Size(900, 640);

/// The scroll view the authentication form is in.
final Finder _formScroll = find
    .ancestor(
      of: find.byKey(const Key('authentication-form-panel')),
      matching: find.byType(SingleChildScrollView),
    )
    .first;

void _window(WidgetTester tester, Size size, {double textScale = 1}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Brings the control called [label] into view and presses it.
Future<void> _press(WidgetTester tester, String label) async {
  final control = find.text(label).last;
  await tester.ensureVisible(control);
  await tester.pumpAndSettle();
  await tester.tap(control);
  await tester.pumpAndSettle();
}

Future<void> _fill(WidgetTester tester, String label, String value) =>
    tester.enterText(find.widgetWithText(TextField, label), value);

Future<void> _createAccount(WidgetTester tester) async {
  await _press(tester, 'Create local account');
  await _fill(tester, 'Email address', 'new@example.com');
  await _fill(tester, 'Password', 'strong-password');
  final create = find.widgetWithText(FilledButton, 'Create local account');
  await tester.ensureVisible(create);
  await tester.pumpAndSettle();
  await tester.tap(create);
  await tester.pumpAndSettle();
}

Future<void> _mismatchedRecovery(WidgetTester tester) async {
  await _press(tester, 'Recover local account');
  await _fill(tester, 'New password', 'replacement-password');
  await _fill(tester, 'Confirm new password', 'another-password');
  await _press(tester, 'Recover local account');
}

Future<void> _refusedSettings(WidgetTester tester) async {
  await _press(tester, 'Authentication settings');
  await _fill(tester, 'Google OAuth client ID', 'not a client');
  await _fill(tester, 'Heimdall scope UUID', 'not a scope');
  await _press(tester, 'Save authentication settings');
}

/// [message] is drawn with the error tone's icon, beside its words.
void _expectErrorMessage(WidgetTester tester, String message) {
  final feedback = find.ancestor(
    of: find.text(message),
    matching: find.byType(MaestroFeedback),
  );
  expect(feedback, findsOneWidget);
  expect(tester.widget<MaestroFeedback>(feedback).tone, BifrostTone.error);
  expect(
    find.descendant(
      of: feedback,
      matching: find.byIcon(BifrostTone.error.icon),
    ),
    findsOneWidget,
  );
}

AuthenticationService _deniedService() => _authenticationService(
  operatingSystemResult: const FailureResult<void>(
    SecurityFailure(
      code: 'authentication.operating_system.denied',
      message: 'Operating-system authentication was denied.',
    ),
  ),
);

final class _RecordingWindow implements DesktopWindowPort {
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

Widget _testApp(
  AuthenticationService service, {
  WidgetBuilder? authenticatedBuilder,
  AuthenticationSettingsRepository? settingsRepository,
  AuthenticationPort authenticationPort = const _CapabilityAuthenticationPort(
    Capability(
      id: 'operating-system-authentication',
      state: CapabilityState.available,
      message: 'Windows credentials are available.',
    ),
  ),
  ThemeMode themeMode = ThemeMode.system,
  DesktopWindowPort window = const NoopDesktopWindowPort(),
}) {
  final appearanceController = AppearanceController(
    repository: _AppearancePreferenceRepository(),
    initialMode: AppearanceMode.system,
  );
  addTearDown(appearanceController.dispose);
  return ProviderScope(
    overrides: [
      authenticationServiceProvider.overrideWithValue(service),
      authenticationPortProvider.overrideWithValue(authenticationPort),
      authenticationSettingsRepositoryProvider.overrideWithValue(
        settingsRepository ?? _Settings(),
      ),
    ],
    child: MaterialApp(
      theme: maestroTheme(Brightness.light),
      darkTheme: maestroTheme(Brightness.dark),
      themeMode: themeMode,
      home: AuthenticationPage(
        appearanceController: appearanceController,
        window: window,
        authenticatedBuilder:
            authenticatedBuilder ?? (_) => const Text('Foundation ready'),
      ),
    ),
  );
}

bool _primaryFocusIsWithin(WidgetTester tester, Finder finder) {
  final focusContext = tester.binding.focusManager.primaryFocus?.context;
  if (focusContext == null) return false;
  final targets = finder.evaluate().toSet();
  var current = focusContext as Element;
  while (true) {
    if (targets.contains(current)) return true;
    Element? parent;
    current.visitAncestorElements((ancestor) {
      parent = ancestor;
      return false;
    });
    final next = parent;
    if (next == null) return false;
    current = next;
  }
}

void _expectContainedAndHitTestable(WidgetTester tester, Finder finder) {
  expect(finder, findsOneWidget);
  expect(finder.hitTestable(), findsOneWidget);
  final rect = tester.getRect(finder);
  final logicalSize = tester.view.physicalSize / tester.view.devicePixelRatio;
  expect(rect.left, greaterThanOrEqualTo(0));
  expect(rect.top, greaterThanOrEqualTo(0));
  expect(rect.right, lessThanOrEqualTo(logicalSize.width));
  expect(rect.bottom, lessThanOrEqualTo(logicalSize.height));
}

final class _AppearancePreferenceRepository
    implements AppearancePreferenceRepository {
  @override
  Future<AppearanceMode> load() async => AppearanceMode.system;

  @override
  Future<void> save(AppearanceMode mode) async {}
}

AuthenticationService _authenticationService({
  _MemoryAuthenticationRepository? users,
  _MemoryPasswordVerifierStore? verifiers,
  PasswordHasher? hasher,
  OperatingSystemAuthenticator? operatingSystemAuthentication,
  Result<void> operatingSystemResult = const Success<void>(null),
  RecoveryCodeRepository? recoveryCodes,
  GoogleBrowserAuthorization googleAuthorization = const _GoogleAuthorization(),
  ExternalAuthenticationGateway externalGateway = const _ExternalGateway(),
  DateTime Function()? clock,
  SessionExpiryScheduler? scheduleExpiry,
}) {
  var nextId = 0;
  final repository = users ?? _MemoryAuthenticationRepository();
  return AuthenticationService(
    users: repository,
    verifiers: verifiers ?? _MemoryPasswordVerifierStore(),
    hasher: hasher ?? const _PlainPasswordHasher(),
    audits: repository,
    operatingSystemAuthentication:
        operatingSystemAuthentication ??
        _FakeOperatingSystemAuthenticator(operatingSystemResult),
    recoveryCodes: recoveryCodes ?? _RecoveryCodes(),
    settings: _Settings(),
    googleAuthorization: googleAuthorization,
    externalGateway: externalGateway,
    newRecoveryCodeSet: () => NewRecoveryCodeSet.generate(Random(7)),
    clock: clock ?? () => DateTime.utc(2026, 8, 5),
    newId: () => 'id-${nextId++}',
    scheduleExpiry: scheduleExpiry,
  );
}

LocalUser _passwordUser({required String email}) {
  return LocalUser(
    id: 'person',
    email: NormalizedEmail.parse(email),
    authenticationMethod: AuthenticationMethod.emailPassword,
    verifierKey: 'verifier-person',
    createdAt: DateTime.utc(2026, 8, 5),
    lastAuthenticatedAt: null,
  );
}

final class _MemoryAuthenticationRepository
    implements LocalUserRepository, AuditRepository {
  @override
  Future<FailedAuthenticationHistory> recentFailedAuthentications({
    required String target,
    required DateTime since,
  }) async => FailedAuthenticationHistory.none;

  final List<LocalUser> users = <LocalUser>[];
  final List<AuthenticationAuditEvent> events = <AuthenticationAuditEvent>[];

  @override
  Future<void> append(AuthenticationAuditEvent event) async =>
      events.add(event);

  @override
  Future<void> deleteEvent(String eventId) async {
    events.removeWhere((event) => event.id == eventId);
  }

  @override
  Future<void> delete(String userId) async {
    users.removeWhere((user) => user.id == userId);
  }

  @override
  Future<LocalUser?> findByEmail(NormalizedEmail email) async {
    for (final user in users) {
      if (user.email?.value == email.value) {
        return user;
      }
    }
    return null;
  }

  @override
  Future<LocalUser?> findOperatingSystemUser() async {
    for (final user in users) {
      if (user.authenticationMethod == AuthenticationMethod.operatingSystem) {
        return user;
      }
    }
    return null;
  }

  @override
  Future<void> save(LocalUser user) async => users.add(user);

  @override
  Future<void> updateLastAuthenticatedAt(String userId, DateTime value) async {}
}

final class _MemoryPasswordVerifierStore implements PasswordVerifierStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String verifier) async {
    values[key] = verifier;
  }
}

final class _PlainPasswordHasher implements PasswordHasher {
  const _PlainPasswordHasher();

  @override
  Future<String> create(String password) async => password;

  @override
  Future<bool> verify(String verifier, String password) async {
    return verifier == password;
  }
}

final class _CompletingPasswordHasher implements PasswordHasher {
  const _CompletingPasswordHasher(this.completion);

  final Completer<String> completion;

  @override
  Future<String> create(String password) => completion.future;

  @override
  Future<bool> verify(String verifier, String password) async => false;
}

final class _FakeOperatingSystemAuthenticator
    implements OperatingSystemAuthenticator {
  const _FakeOperatingSystemAuthenticator(this.result);

  final Result<void> result;

  @override
  Future<Result<void>> authenticateCurrentUser() async => result;
}

final class _CapabilityAuthenticationPort implements AuthenticationPort {
  const _CapabilityAuthenticationPort(this.capability);

  final Capability capability;

  @override
  Future<Result<void>> authenticateCurrentUser() async =>
      const Success<void>(null);

  @override
  Future<Capability> probe() async => capability;
}

final class _CompletingOperatingSystemAuthenticator
    implements OperatingSystemAuthenticator {
  final Completer<Result<void>> _completion = Completer<Result<void>>();

  void complete(Result<void> result) => _completion.complete(result);

  @override
  Future<Result<void>> authenticateCurrentUser() => _completion.future;
}

final class _CountingOperatingSystemAuthenticator
    implements OperatingSystemAuthenticator {
  int attempts = 0;

  @override
  Future<Result<void>> authenticateCurrentUser() async {
    attempts++;
    return const Success<void>(null);
  }
}

final class _RecoveryCodes implements RecoveryCodeRepository {
  final Set<String> unusedDigests = <String>{};

  @override
  Future<bool> consumeUnusedDigest(
    String userId,
    String digest,
    DateTime consumedAt,
  ) async => unusedDigests.remove(digest);

  @override
  Future<void> saveAll(String userId, List<StoredRecoveryCode> codes) async {}
}

final class _Settings implements AuthenticationSettingsRepository {
  @override
  Future<ExternalAuthenticationConfiguration?> load() async =>
      ExternalAuthenticationConfiguration(
        clientId: 'desktop-client.apps.googleusercontent.com',
        scopeId: '9c91b0e2-bc9f-4ca7-bbb3-6d503e8e6c92',
      );

  @override
  Future<void> save(ExternalAuthenticationConfiguration configuration) async {}
}

final class _ControllableSettingsRepository
    implements AuthenticationSettingsRepository {
  Completer<ExternalAuthenticationConfiguration?>? loadCompletion;
  Completer<void>? saveCompletion;
  ExternalAuthenticationConfiguration? configuration;

  @override
  Future<ExternalAuthenticationConfiguration?> load() async {
    return loadCompletion?.future ?? configuration;
  }

  @override
  Future<void> save(ExternalAuthenticationConfiguration configuration) async {
    await saveCompletion?.future;
    this.configuration = configuration;
  }
}

final class _GoogleAuthorization implements GoogleBrowserAuthorization {
  const _GoogleAuthorization();

  @override
  Future<GoogleIdToken> authorize(
    ExternalAuthenticationConfiguration configuration,
  ) async => throw UnimplementedError();

  @override
  Future<void> cancelActiveAuthorization() async {}
}

final class _ExternalGateway implements ExternalAuthenticationGateway {
  const _ExternalGateway();

  @override
  Future<ExternalTokenGrant> signInWithGoogle({
    required String scopeId,
    required String idToken,
  }) async => throw UnimplementedError();
}

final class _SuccessfulGoogleAuthorization
    implements GoogleBrowserAuthorization {
  const _SuccessfulGoogleAuthorization();

  @override
  Future<GoogleIdToken> authorize(
    ExternalAuthenticationConfiguration configuration,
  ) async => const GoogleIdToken('google-id-token');

  @override
  Future<void> cancelActiveAuthorization() async {}
}

final class _SuccessfulExternalGateway
    implements ExternalAuthenticationGateway {
  @override
  Future<ExternalTokenGrant> signInWithGoogle({
    required String scopeId,
    required String idToken,
  }) async {
    final header = base64Url.encode(utf8.encode('{"alg":"none"}'));
    final payload = base64Url.encode(utf8.encode('{"sub":"google-subject"}'));
    return ExternalTokenGrant(
      token: '$header.$payload.signature',
      expiresAt: DateTime.utc(2026, 8, 5, 1),
      emailVerified: true,
    );
  }
}
