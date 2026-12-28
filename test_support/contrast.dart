import 'package:material_ui/material_ui.dart';

/// WCAG's contrast ratio of [foreground] drawn on [background], from 1 to 21.
///
/// A translucent [foreground] is measured as it is seen, laid over the
/// background. The [background] must be opaque: what shows through it is not
/// known here, so the caller lays it over its own surface first.
double contrastRatio(Color foreground, Color background) {
  if (background.a < 1) {
    throw ArgumentError.value(
      background,
      'background',
      'is translucent: lay it over the surface behind it first',
    );
  }
  final a = Color.alphaBlend(foreground, background).computeLuminance();
  final b = background.computeLuminance();
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}

/// AA for text.
const double textContrast = 4.5;

/// AA for an icon or a control's edge.
const double iconContrast = 3;
