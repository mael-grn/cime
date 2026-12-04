import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';

/// Slider d'opacité classique, net et lisse en `Deep Midnight Blue`,
/// verrouillé exactement sous la position du doigt.
final class FluidSlopeSlider extends StatelessWidget {
  const FluidSlopeSlider({
    super.key,
    required this.value,
  });

  /// Position normalisée [0.0 .. 1.0] du centre du bouton dans la piste.
  final double value;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
      child: CustomPaint(
        painter: _ClassicPillSliderPainter(value: value),
      ),
    );
  }
}

final class _ClassicPillSliderPainter extends CustomPainter {
  const _ClassicPillSliderPainter({required this.value});

  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final thumbDiameter = size.height;
    final radius = thumbDiameter / 2;
    final travel = (size.width - thumbDiameter).clamp(0.0, size.width);
    final fillRight = thumbDiameter + (value.clamp(0.0, 1.0) * travel);

    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, fillRight, size.height),
      Radius.circular(radius),
    );
    canvas.drawRRect(rrect, Paint()..color = AppColors.deepMidnightBlue);
  }

  @override
  bool shouldRepaint(covariant _ClassicPillSliderPainter oldDelegate) {
    return oldDelegate.value != value;
  }
}
