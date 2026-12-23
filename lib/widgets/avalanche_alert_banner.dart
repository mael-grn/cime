import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/models/avalanche_alert_event.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Bannière flottante minimaliste affichée en haut de l'écran lors de l'entrée
/// dans une zone avalanche estimée 4/5 (Fort) ou 5/5 (Extrême) en activité.
/// Conforme à DESIGN.md : frosted glass, zéro ombre, texte strictement neutre.
final class AvalancheAlertBanner extends StatelessWidget {
  const AvalancheAlertBanner({
    super.key,
    required this.event,
    required this.onDismiss,
  });

  final AvalancheAlertEvent? event;
  final VoidCallback onDismiss;

  static const Duration _animDuration = Duration(milliseconds: 340);

  @override
  Widget build(BuildContext context) {
    final active = event;
    final visible = active != null;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final badgeColor = active != null && active.isExtreme
        ? AppColors.slope45
        : AppColors.slope40;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, -1.2),
        duration: _animDuration,
        curve: AppAnimations.appleCurve,
        child: AnimatedOpacity(
          opacity: visible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 240),
          curve: AppAnimations.appleCurve,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.screenMargin,
              12,
              AppDimensions.screenMargin,
              0,
            ),
            child: FrostedGlassSurface(
              borderRadius: BorderRadius.circular(22),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: badgeColor,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.warning_rounded,
                        color: AppColors.snowWhite,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            active?.title ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: primaryText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            active?.metricsSummary ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    CimeCloseButton(
                      size: 32,
                      iconSize: 16,
                      isPrimary: false,
                      onTap: onDismiss,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
