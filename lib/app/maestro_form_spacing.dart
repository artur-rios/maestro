import 'package:bifrost_ui/bifrost_ui.dart';

/// Shared vertical rhythm for input-heavy surfaces, on Bifrost's spacing
/// steps.
abstract final class MaestroFormSpacing {
  static const double sectionToControl = BifrostSpace.s16;
  static const double fieldToField = BifrostSpace.s12;
  static const double controlToAction = BifrostSpace.s16;
  static const double feedback = BifrostSpace.s8;
}
