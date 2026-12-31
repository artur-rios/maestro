import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:maestro/platform/process/native_process_tree.dart';
import 'package:maestro/platform/process/process_tree_factory.dart';

/// Windows only: what a started program receives as its arguments (#62).
///
/// Run with `--dart-define=MAESTRO_TEST_DART=<path to dart.exe>`: the Dart VM
/// is the program whose arguments are read back.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  const dartExecutable = String.fromEnvironment('MAESTRO_TEST_DART');

  Future<Directory> temporaryDirectory() async {
    final directory = await Directory.systemTemp.createTemp('maestro-argv-');
    addTearDown(() => directory.delete(recursive: true));
    return directory;
  }

  testWidgets(
    'GivenAwkwardArguments_WhenAProgramIsStarted_ThenItReceivesThemUnchanged',
    (tester) async {
      if (!Platform.isWindows) {
        return;
      }
      expect(dartExecutable, isNotEmpty);
      expect(await File(dartExecutable).exists(), isTrue);
      final directory = await temporaryDirectory();
      final echo = File('${directory.path}\\echo.dart');
      await echo.writeAsString('''
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> arguments) async {
  stdout.add(utf8.encode(jsonEncode(arguments)));
  await stdout.flush();
}
''');
      // Each of these was split, merged or dropped by Windows PowerShell 5.1.
      final arguments = <String>[
        'a"b',
        '',
        r'x\ y\',
        '"quoted"',
        r'trailing\',
        '--title=a "b" c',
        'a" --force "b',
        r'\\"',
        '',
        'two\nlines',
        'título ü',
        'last',
      ];

      final owned = await ProcessTreeFactory.current().start(
        ProcessStartRequest(
          executable: dartExecutable,
          arguments: <String>[echo.path, ...arguments],
        ),
      );
      final output = owned.stdout.transform(utf8.decoder).join();
      final errors = owned.stderr.transform(utf8.decoder).join();
      final exitCode = await owned.exitCode;

      expect(exitCode, 0, reason: await errors);
      expect(jsonDecode(await output), arguments, reason: await errors);
    },
  );

  testWidgets(
    'GivenAProgramThatFails_WhenStarted_ThenItsExitCodeAndErrorOutputArrive',
    (tester) async {
      if (!Platform.isWindows) {
        return;
      }
      expect(dartExecutable, isNotEmpty);
      final directory = await temporaryDirectory();
      final failing = File('${directory.path}\\failing.dart');
      await failing.writeAsString('''
import 'dart:io';

Future<void> main(List<String> arguments) async {
  stderr.write('told:\${arguments.single}');
  await stderr.flush();
  exit(7);
}
''');

      final owned = await ProcessTreeFactory.current().start(
        ProcessStartRequest(
          executable: dartExecutable,
          arguments: <String>[failing.path, 'a "b" c'],
          workingDirectory: directory.path,
        ),
      );
      final errors = owned.stderr.transform(utf8.decoder).join();
      await owned.stdout.drain<void>();

      expect(await owned.exitCode, 7);
      expect(await errors, contains('told:a "b" c'));
    },
  );

  testWidgets(
    'GivenAProgramReadingItsInput_WhenStarted_ThenWhatIsWrittenReachesIt',
    (tester) async {
      if (!Platform.isWindows) {
        return;
      }
      expect(dartExecutable, isNotEmpty);
      final directory = await temporaryDirectory();
      final reader = File('${directory.path}\\reader.dart');
      await reader.writeAsString('''
import 'dart:convert';
import 'dart:io';

Future<void> main() async {
  final text = await stdin.transform(utf8.decoder).join();
  stdout.add(utf8.encode('read:\$text'));
  await stdout.flush();
}
''');

      final owned = await ProcessTreeFactory.current().start(
        ProcessStartRequest(
          executable: dartExecutable,
          arguments: <String>[reader.path],
        ),
      );
      final output = owned.stdout.transform(utf8.decoder).join();
      final errors = owned.stderr.transform(utf8.decoder).join();
      owned.stdin.add(utf8.encode('olá'));
      await owned.stdin.close();

      expect(await owned.exitCode, 0, reason: await errors);
      expect(await output, 'read:olá');
    },
  );

  testWidgets(
    'GivenACommandScript_WhenStarted_ThenItStillRunsThroughTheCallOperator',
    (tester) async {
      if (!Platform.isWindows) {
        return;
      }
      final directory = await temporaryDirectory();
      final script = File('${directory.path}\\answer.cmd');
      await script.writeAsString('@echo off\r\necho ran:%1\r\nexit /b 3\r\n');

      final owned = await ProcessTreeFactory.current().start(
        ProcessStartRequest(
          executable: script.path,
          arguments: const <String>['plain'],
        ),
      );
      final output = owned.stdout.transform(utf8.decoder).join();
      await owned.stderr.drain<void>();

      expect(await owned.exitCode, 3);
      expect(await output, contains('ran:plain'));
    },
  );
}
