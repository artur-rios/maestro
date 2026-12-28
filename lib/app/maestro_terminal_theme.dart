import 'package:bifrost_ui/bifrost_ui.dart';
import 'package:maestro/app/maestro_theme_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xterm/xterm.dart';

/// The terminal's text: Meslo, whose Nerd Font glyphs a shell's prompt draws.
const TerminalStyle maestroTerminalStyle = TerminalStyle(
  fontFamily: 'MesloLGM Nerd Font',
  fontFamilyFallback: <String>['monospace'],
  fontSize: 13,
  height: 1.2,
);

/// The terminal's colours, dark in both themes (Decision 6 of the Bifrost
/// redesign): Bifrost's dark background and text, Maestro's dark accent for
/// the cursor and the selection, and an ANSI palette built on Bifrost's dark
/// tones.
///
/// Every colour but ANSI black reaches 4.5:1 on the background, plain and
/// selected. Black is the palette's dark, which programs fill with or print
/// on a coloured fill: it is held to 4.5:1 as text on each coloured fill, and
/// each colour to it on a black fill. Bright black is a grey, not one of
/// those fills; black on it is legible too, at about 11:1.
///
/// The same tokens return the same instance: xterm lays every line out again
/// when it is given another.
TerminalTheme maestroTerminalTheme(BuildContext context) =>
    maestroTerminalThemeOf(MaestroThemeTokens.of(context));

/// [maestroTerminalTheme] for the theme that has these [tokens].
TerminalTheme maestroTerminalThemeOf(MaestroThemeTokens tokens) =>
    _themes.putIfAbsent(tokens, () => _terminalTheme(tokens));

final Map<MaestroThemeTokens, TerminalTheme> _themes =
    Map<MaestroThemeTokens, TerminalTheme>.identity();

TerminalTheme _terminalTheme(MaestroThemeTokens tokens) {
  const neutrals = BifrostNeutrals.dark;
  const tones = BifrostSemantics.dark;
  final accent = BifrostAccents.maestro.dark;
  return TerminalTheme(
    background: tokens.terminalSurface,
    foreground: neutrals.text,
    // xterm paints the cursor's block and the selection over the text, so
    // what is under them shows only through their transparency. No opacity
    // gives the cursor 3:1 on the background and the character under it the
    // 4.5:1 of text: this one gives each at least 3:1, with the most room.
    cursor: accent.withValues(alpha: 0.58),
    selection: accent.withValues(alpha: 0.25),
    black: const Color(0xFF000000),
    red: tones.error,
    green: tones.success,
    yellow: tones.warning,
    blue: tones.info,
    magenta: const Color(0xFFD68FE6),
    cyan: const Color(0xFF4CC5CF),
    white: const Color(0xFFD6D6D6),
    brightBlack: const Color(0xFFBDBDBD),
    brightRed: const Color(0xFFFFB4AB),
    brightGreen: const Color(0xFF7FE3B0),
    brightYellow: const Color(0xFFFFD58A),
    brightBlue: const Color(0xFFAFD1FF),
    brightMagenta: const Color(0xFFEBB8F7),
    brightCyan: const Color(0xFF8BE6EC),
    // Never drawn: xterm 4.0.0 gives colour 15 the colour of `white`.
    brightWhite: neutrals.text,
    searchHitBackground: tones.warning,
    searchHitBackgroundCurrent: accent,
    searchHitForeground: tokens.terminalSurface,
  );
}
