import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

/// The ShieldX logo mark (blue shield, white keyhole) from
/// assets/svgs/shieldx-mark.svg.
class ShieldXMark extends StatelessWidget {
  const ShieldXMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/svgs/shieldx-mark.svg',
      width: size,
      height: size,
    );
  }
}
