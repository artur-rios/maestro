import 'package:material_ui/material_ui.dart';

/// The mark's size before the name in the title bar.
const double maestroTitleMarkSize = 20;

/// The mark's size at the head of the sign-in page's identity panel.
const double maestroIdentityMarkSize = 32;

/// Maestro's mark, on its own dark tile in both themes, as Bifrost draws it.
///
/// It stands beside the application's name, which says what it would: it is
/// left out of the semantics.
final class MaestroMark extends StatelessWidget {
  const MaestroMark({required this.size, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/brand/mark.png',
      width: size,
      height: size,
      excludeFromSemantics: true,
    );
  }
}
