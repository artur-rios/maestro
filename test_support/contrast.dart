import 'package:material_ui/material_ui.dart';

/// WCAG's contrast ratio of two opaque colours, from 1 to 21.
double contrastRatio(Color first, Color second) {
  final a = first.computeLuminance();
  final b = second.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}

/// AA for text.
const double textContrast = 4.5;

/// AA for an icon or a control's edge.
const double iconContrast = 3;
