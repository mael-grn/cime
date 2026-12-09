import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/enums/snow_overlay_mode.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/widgets/cime_loader.dart';

/// Légende ultra-compacte + sélecteur Hauteur/Qualité intégrés au dock de couches.
final class SnowLegendRow extends StatelessWidget {
  const SnowLegendRow({
    super.key,
    required this.mode,
    required this.isLoading,
    required this.onToggleMode,
  });

  final SnowOverlayMode mode;
  final bool isLoading;
  final VoidCallback onToggleMode;

  static const List<(Color, String)> _depthSteps = <(Color, String)>[
    (Color(0xFFE0F2FE), '5'),
    (Color(0xFF7DD3FC), '30'),
    (Color(0xFF0EA5E9), '70'),
    (Color(0xFF2563EB), '120'),
    (Color(0xFF4338CA), '180'),
    (Color(0xFF7C3AED), '250+'),
  ];

  static const List<SnowQuality> _qualitySteps = <SnowQuality>[
    SnowQuality.powder,
    SnowQuality.windPacked,
    SnowQuality.crust,
    SnowQuality.springCorn,
    SnowQuality.wet,
  ];

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              onToggleMode();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.inkBlack,
                borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
              ),
              child: Text(
                mode.label.toUpperCase(),
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: AppColors.pureWhite,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (isLoading)
            const CimeLoader(
              size: 16,
              color: AppColors.inkBlack,
            )
          else if (mode == SnowOverlayMode.depth)
            for (final step in _depthSteps) ...<Widget>[
              _LegendDot(color: step.$1, label: step.$2),
              const SizedBox(width: 7),
            ]
          else
            for (final q in _qualitySteps) ...<Widget>[
              _LegendDot(color: q.color, label: q.shortLabel),
              const SizedBox(width: 7),
            ],
        ],
      ),
    );
  }
}

final class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 3),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: AppColors.inkBlack,
          ),
        ),
      ],
    );
  }
}
