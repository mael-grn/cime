import 'package:flutter/animation.dart';

/// Courbes d'animation globales de Cîme (style Apple : départ vif et lisible
/// puis longue décélération progressive, à l'ouverture comme à la fermeture).
abstract final class AppAnimations {
  static const Curve appleCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve appleReverseCurve = FlippedCurve(appleCurve);
}
