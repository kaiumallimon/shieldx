import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:material_ui/material_ui.dart';

/// App-wide loading indicator: staggered dots wave in the brand blue,
/// replacing the stock circular spinner everywhere.
class AppLoading extends StatelessWidget {
  const AppLoading({super.key, this.size = 36, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return LoadingAnimationWidget.staggeredDotsWave(
      color: color ?? const Color(0xFF007AFF),
      size: size,
    );
  }
}
