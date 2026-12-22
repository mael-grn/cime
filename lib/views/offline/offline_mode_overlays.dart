import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Cadre fixe avec coins arrondis pour le mode « Télécharger cette vue ».
final class ViewportFrameOverlay extends StatelessWidget {
  const ViewportFrameOverlay({super.key, required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final color = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    return IgnorePointer(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 132, 26, 232),
        child: CustomPaint(
          painter: _CornerBracketsPainter(color: color),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

final class _CornerBracketsPainter extends CustomPainter {
  const _CornerBracketsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = AppColors.deepMidnightBlue.withAlpha(0x18)
      ..style = PaintingStyle.fill;
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(22),
    );
    canvas.drawRRect(rect, fill);

    final stroke = Paint()
      ..color = color
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const len = 28.0;
    const r = 20.0;
    final w = size.width;
    final h = size.height;

    final path = Path()
      // Haut-gauche
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(len, 0)
      // Haut-droite
      ..moveTo(w - len, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, len)
      // Bas-droite
      ..moveTo(w, h - len)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(w - len, h)
      // Bas-gauche
      ..moveTo(len, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, h - len);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(covariant _CornerBracketsPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Rectangle redimensionnable interactif avec poignées aux 4 coins.
final class ResizableRectOverlay extends StatelessWidget {
  const ResizableRectOverlay({
    super.key,
    required this.rect,
    required this.onChanged,
  });

  final Rect rect;
  final ValueChanged<Rect> onChanged;

  static const double _minSize = 110.0;

  void _dragCorner(int corner, Offset delta, Size bounds) {
    var l = rect.left;
    var t = rect.top;
    var r = rect.right;
    var b = rect.bottom;
    if (corner == 0 || corner == 2) l = (l + delta.dx).clamp(16.0, r - _minSize);
    if (corner == 1 || corner == 3) r = (r + delta.dx).clamp(l + _minSize, bounds.width - 16.0);
    if (corner == 0 || corner == 1) t = (t + delta.dy).clamp(112.0, b - _minSize);
    if (corner == 2 || corner == 3) b = (b + delta.dy).clamp(t + _minSize, bounds.height - 216.0);
    onChanged(Rect.fromLTRB(l, t, r, b));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounds = Size(constraints.maxWidth, constraints.maxHeight);
        final corners = <Offset>[
          rect.topLeft,
          rect.topRight,
          rect.bottomLeft,
          rect.bottomRight,
        ];
        return Stack(
          children: <Widget>[
            Positioned.fromRect(
              rect: rect,
              child: GestureDetector(
                onPanUpdate: (d) {
                  final next = rect.shift(d.delta);
                  if (next.left >= 16 &&
                      next.right <= bounds.width - 16 &&
                      next.top >= 112 &&
                      next.bottom <= bounds.height - 216) {
                    onChanged(next);
                  }
                },
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppColors.deepMidnightBlue.withAlpha(0x28),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.pureWhite, width: 2.5),
                  ),
                ),
              ),
            ),
            for (var i = 0; i < corners.length; i++)
              Positioned(
                left: corners[i].dx - 16,
                top: corners[i].dy - 16,
                child: GestureDetector(
                  onPanUpdate: (d) => _dragCorner(i, d.delta, bounds),
                  child: Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    child: Container(
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.deepMidnightBlue, width: 3),
                        boxShadow: const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 6,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Overlay de dessin à main levée (lasso fermé).
final class LassoDrawOverlay extends StatelessWidget {
  const LassoDrawOverlay({
    super.key,
    required this.points,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
  });

  final List<Offset> points;
  final ValueChanged<Offset> onStart;
  final ValueChanged<Offset> onUpdate;
  final VoidCallback onEnd;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (d) => onStart(d.localPosition),
      onPanUpdate: (d) => onUpdate(d.localPosition),
      onPanEnd: (_) => onEnd(),
      child: CustomPaint(
        painter: _LassoPainter(points: points),
        child: const SizedBox.expand(),
      ),
    );
  }
}

final class _LassoPainter extends CustomPainter {
  const _LassoPainter({required this.points});

  final List<Offset> points;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    if (points.length > 4) path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.deepMidnightBlue.withAlpha(0x2E)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.pureWhite
        ..strokeWidth = 3.0
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _LassoPainter oldDelegate) =>
      oldDelegate.points != points;
}
