import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/enums/slope_threshold.dart';

/// Pilule flottante agrandie des filtres/couches 1-clic + légende des pentes intégrée.
/// S'efface doucement pendant les déplacements sur la carte ([isHidden]).
final class FloatingLayersDock extends StatelessWidget {
  const FloatingLayersDock({
    super.key,
    required this.controller,
    required this.isHidden,
  });

  final MapStateController controller;
  final bool isHidden;

  static const Duration _duration = Duration(milliseconds: 280);
  static const Curve _curve = Cubic(0.22, 1.0, 0.36, 1.0);

  void _cycleSlopesOpacity() {
    final current = controller.slopesLayer.opacity;
    final next = current < 0.45
        ? 0.55
        : current < 0.72
            ? 0.82
            : 0.32;
    controller.setSlopesOpacity(next);
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: isHidden,
      child: AnimatedOpacity(
        opacity: isHidden ? 0.0 : 1.0,
        duration: _duration,
        curve: _curve,
        child: AnimatedSlide(
          offset: isHidden ? const Offset(0, 0.25) : Offset.zero,
          duration: _duration,
          curve: _curve,
          child: AnimatedScale(
            scale: isHidden ? 0.94 : 1.0,
            duration: _duration,
            curve: _curve,
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final isOrtho = controller.baseLayer == LayerType.ortho;
                final slopesOn = controller.slopesLayer.isVisible;
                final slopesPct = (controller.slopesLayer.opacity * 100).round();
                final tracesOn = controller.winterRoutesLayer.isVisible;

                return ClipRRect(
                  borderRadius: BorderRadius.circular(26),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
                      decoration: BoxDecoration(
                        color: const Color(0x9EFFFFFF),
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                _LayerPill(
                                  label: isOrtho ? 'Sat' : 'IGN',
                                  icon: isOrtho
                                      ? Icons.satellite_alt_rounded
                                      : Icons.terrain_rounded,
                                  isActive: true,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    controller.setBaseLayer(
                                      isOrtho
                                          ? LayerType.planIgn
                                          : LayerType.ortho,
                                    );
                                  },
                                ),
                                const SizedBox(width: 6),
                                _LayerPill(
                                  label: 'Pentes',
                                  isActive: slopesOn,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    controller.toggleSlopes();
                                  },
                                ),
                                if (slopesOn) ...<Widget>[
                                  const SizedBox(width: 6),
                                  _LayerPill(
                                    label: '$slopesPct%',
                                    isActive: false,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      _cycleSlopesOpacity();
                                    },
                                  ),
                                ],
                                const SizedBox(width: 6),
                                _LayerPill(
                                  label: 'Traces',
                                  isActive: tracesOn,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    controller.toggleWinterRoutes();
                                  },
                                ),
                                const SizedBox(width: 6),
                                _LayerPill(
                                  icon: Icons.cloud_off_rounded,
                                  isActive: controller.offlineOnly,
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    controller.setOfflineOnly(
                                      !controller.offlineOnly,
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          AnimatedSize(
                            duration: _duration,
                            curve: _curve,
                            child: Padding(
                              padding: const EdgeInsets.only(
                                top: 7,
                                bottom: 1,
                                left: 8,
                                right: 8,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  if (slopesOn) ...<Widget>[
                                    for (final t
                                        in SlopeThreshold.values) ...<Widget>[
                                      Container(
                                        width: 8,
                                        height: 8,
                                        decoration: BoxDecoration(
                                          color: t.color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        t.label,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.inkBlack,
                                        ),
                                      ),
                                      const SizedBox(width: 9),
                                    ],
                                  ],
                                  const Text(
                                    IgnConfig.attribution,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0x990A0D14),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

final class _LayerPill extends StatelessWidget {
  const _LayerPill({
    this.label,
    this.icon,
    required this.isActive,
    required this.onTap,
  });

  final String? label;
  final IconData? icon;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fgColor = isActive ? AppColors.pureWhite : AppColors.inkBlack;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
        height: 44,
        padding: EdgeInsets.symmetric(horizontal: label != null ? 15 : 13),
        decoration: BoxDecoration(
          color: isActive ? AppColors.inkBlack : Colors.transparent,
          borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 18, color: fgColor),
              if (label != null) const SizedBox(width: 6),
            ],
            if (label != null)
              Text(
                label ?? '',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: fgColor,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
