import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:maestro/platform/process/windows_command_line.dart';

void main() {
  test('GivenPlainArguments_WhenBuilt_ThenTheyAreLeftUnquoted', () {
    expect(
      windowsCommandLineArguments(<String>['status', '--short', r'C:\repo']),
      r'status --short C:\repo',
    );
  });

  test('GivenAnEmptyArgument_WhenBuilt_ThenItIsWrittenAsAnEmptyPair', () {
    expect(windowsCommandLineArguments(<String>['a', '', 'b']), 'a "" b');
  });

  test('GivenAnEmbeddedQuote_WhenBuilt_ThenItIsEscaped', () {
    expect(windowsCommandLineArgument('a"b'), r'"a\"b"');
    expect(
      windowsCommandLineArgument('--title=a "b" c'),
      r'"--title=a \"b\" c"',
    );
  });

  test('GivenBackslashesBeforeAQuote_WhenBuilt_ThenTheRunIsDoubled', () {
    expect(windowsCommandLineArgument(r'a\\"b'), r'"a\\\\\"b"');
    expect(windowsCommandLineArgument(r'x\ y\'), r'"x\ y\\"');
  });

  test(
    'GivenBackslashesWithNothingToQuote_WhenBuilt_ThenTheyStayAsTheyAre',
    () {
      expect(windowsCommandLineArgument(r'trailing\'), r'trailing\');
      expect(windowsCommandLineArgument(r'C:\a\b'), r'C:\a\b');
    },
  );

  test('GivenANulCharacter_WhenBuilt_ThenTheArgumentIsRefused', () {
    expect(() => windowsCommandLineArgument('a\u0000b'), throwsArgumentError);
  });

  test('GivenTheArgumentsOfTheIssue_WhenSplitAgain_ThenTheyAreUnchanged', () {
    // What Windows PowerShell 5.1 split, merged or dropped (#62).
    const arguments = <String>[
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
      'tab\there',
    ];

    expect(_split(windowsCommandLineArguments(arguments)), arguments);
  });

  test('GivenRandomArguments_WhenSplitAgain_ThenTheyAreUnchanged', () {
    final random = Random(62);
    const alphabet = <String>['a', ' ', '"', r'\', '\t', '-', '='];
    for (var round = 0; round < 20000; round += 1) {
      final arguments = List<String>.generate(
        1 + random.nextInt(4),
        (_) => List<String>.generate(
          random.nextInt(7),
          (_) => alphabet[random.nextInt(alphabet.length)],
        ).join(),
      );

      expect(_split(windowsCommandLineArguments(arguments)), arguments);
    }
  });
}

/// The Microsoft C runtime's rules (2008 and later) for the arguments after
/// the program's name: what `git`, `gh` and the Dart VM do with the line.
List<String> _split(String line) {
  final arguments = <String>[];
  var index = 0;
  while (true) {
    while (index < line.length && (line[index] == ' ' || line[index] == '\t')) {
      index += 1;
    }
    if (index >= line.length) {
      return arguments;
    }
    final argument = StringBuffer();
    var quoted = false;
    while (index < line.length) {
      var backslashes = 0;
      while (index < line.length && line[index] == r'\') {
        backslashes += 1;
        index += 1;
      }
      if (index < line.length && line[index] == '"') {
        argument.write(r'\' * (backslashes ~/ 2));
        if (backslashes.isOdd) {
          argument.write('"');
          index += 1;
        } else if (quoted &&
            index + 1 < line.length &&
            line[index + 1] == '"') {
          argument.write('"');
          index += 2;
        } else {
          quoted = !quoted;
          index += 1;
        }
        continue;
      }
      argument.write(r'\' * backslashes);
      if (index >= line.length) {
        break;
      }
      if (!quoted && (line[index] == ' ' || line[index] == '\t')) {
        break;
      }
      argument.write(line[index]);
      index += 1;
    }
    arguments.add(argument.toString());
  }
}
