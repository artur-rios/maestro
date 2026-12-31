/// Builds the argument part of a Windows command line that the Microsoft C
/// runtime and `CommandLineToArgvW` split back into exactly [arguments].
///
/// Windows hands a process one command-line string; the program splits it
/// itself. An argument that is passed along unescaped is split wherever the
/// program's rules say so: an embedded `"` opens or closes a quoted run, so
/// text Maestro does not control (a pull request title, a model name) could
/// add options of its own to `git` or `gh`, and an empty argument vanishes.
///
/// The rules, as documented for the Microsoft C runtime:
///
/// * an argument that is empty, or holds a space, a tab, a line break or a
///   `"`, is wrapped in double quotes;
/// * inside the quotes a `"` is written `\"`;
/// * backslashes are literal, except a run of them directly before a `"`
///   (an embedded one, or the closing one), which is doubled.
///
/// A NUL cannot be part of a command line, so an argument holding one is
/// refused.
String windowsCommandLineArguments(Iterable<String> arguments) =>
    arguments.map(windowsCommandLineArgument).join(' ');

/// One argument, quoted so that it comes back as itself.
String windowsCommandLineArgument(String argument) {
  if (argument.contains('\u0000')) {
    throw ArgumentError.value(
      argument,
      'argument',
      'A Windows command-line argument cannot hold a NUL character.',
    );
  }
  if (argument.isNotEmpty && !_needsQuotes.hasMatch(argument)) {
    return argument;
  }
  final quoted = StringBuffer('"');
  var backslashes = 0;
  for (final unit in argument.codeUnits) {
    if (unit == _backslash) {
      backslashes += 1;
      continue;
    }
    if (unit == _quote) {
      // The run before a quote is doubled, and one more escapes the quote.
      quoted
        ..write(r'\' * (backslashes * 2 + 1))
        ..writeCharCode(_quote);
    } else {
      quoted
        ..write(r'\' * backslashes)
        ..writeCharCode(unit);
    }
    backslashes = 0;
  }
  // A trailing run would otherwise escape the closing quote.
  quoted
    ..write(r'\' * (backslashes * 2))
    ..writeCharCode(_quote);
  return quoted.toString();
}

const int _backslash = 0x5c;
const int _quote = 0x22;
final RegExp _needsQuotes = RegExp('[ \t\n\r\v\f"]');
