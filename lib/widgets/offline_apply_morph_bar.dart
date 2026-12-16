import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/offline_grid_controller.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/cime_loader.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Pilule de gestion hors-ligne (même verre dépoli que la barre de navigation) :
/// - En haut : poids actuel -> poids après modifications (ou `... / ... Mo` + `%`)
/// - En bas : bouton « Valider les changements » (désactivé si aucun changement)
///   qui se transforme directement en une barre de progression épaisse par Mo.
final class OfflineApplyMorphBar extends StatefulWidget {
  const OfflineApplyMorphBar({
    super.key,
    required this.controller,
    required this.onApply,
    this.blurEnabled = true,
  });

  final OfflineGridController controller;
  final VoidCallback onApply;
  final bool blurEnabled;

  @override
  State<OfflineApplyMorphBar> createState() => _OfflineApplyMorphBarState();
}

final class _OfflineApplyMorphBarState extends State<OfflineApplyMorphBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _morphController;
  late final Animation<double> _morph;

  @override
  void initState() {
    super.initState();
    _morphController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
      reverseDuration: const Duration(milliseconds: 380),
      value: widget.controller.isApplying ? 1.0 : 0.0,
    );
    _morph = CurvedAnimation(
      parent: _morphController,
      curve: AppAnimations.appleCurve,
      reverseCurve: AppAnimations.appleReverseCurve,
    );
    widget.controller.addListener(_syncMorph);
  }

  @override
  void didUpdateWidget(covariant OfflineApplyMorphBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_syncMorph);
      widget.controller.addListener(_syncMorph);
      _syncMorph();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncMorph);
    _morphController.dispose();
    super.dispose();
  }

  void _syncMorph() {
    if (!mounted) return;
    if (widget.controller.isApplying) {
      _morphController.forward();
    } else {
      _morphController.reverse();
    }
  }

  String _formatMb(double mb) {
    if (mb < 10) return mb.toStringAsFixed(1);
    return mb.toStringAsFixed(0);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final accentColor = AppColors.primaryText(isDark);
        final ctrl = widget.controller;
        final isApplying = ctrl.isApplying;
        final hasChanges = ctrl.hasPendingChanges;
        final currentMb = _formatMb(ctrl.currentOccupiedMb);
        final projectedMb = _formatMb(ctrl.projectedOccupiedMb);
        final downloadedMb = _formatMb(ctrl.downloadedMb);
        final totalMb = _formatMb(ctrl.totalDownloadMb);
        final percent = (ctrl.byteProgress * 100).round().clamp(0, 100);
        final isOnlyRemove = !isApplying &&
            ctrl.pendingAdd.isEmpty &&
            ctrl.pendingRemove.isNotEmpty;

        final Color idleButtonColor;
        final Color idleLabelColor;
        if (!hasChanges) {
          idleButtonColor = isDark
              ? AppColors.pureWhite.withAlpha(0x24)
              : AppColors.deepMidnightBlue.withAlpha(0x1F);
          idleLabelColor = isDark
              ? AppColors.snowWhite.withAlpha(0x7A)
              : AppColors.deepMidnightBlue.withAlpha(0x6E);
        } else if (isOnlyRemove) {
          idleButtonColor = AppColors.dangerRed;
          idleLabelColor = AppColors.pureWhite;
        } else {
          idleButtonColor = AppColors.primaryAccent(isDark);
          idleLabelColor = AppColors.pureWhite;
        }

        return FrostedGlassSurface(
          borderRadius: BorderRadius.circular(28),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          blurEnabled: widget.blurEnabled,
          child: AnimatedBuilder(
            animation: _morph,
            builder: (context, _) {
              final t = _morph.value.clamp(0.0, 1.0);
              final barHeight = ui.lerpDouble(46.0, 34.0, t) ?? 46.0;
              final buttonBg = Color.lerp(
                    idleButtonColor,
                    AppColors.deepMidnightBlue.withAlpha(0x22),
                    t,
                  ) ??
                  idleButtonColor;
              final labelOpacity = (1.0 - t * 2.8).clamp(0.0, 1.0);
              final fillOpacity = ((t - 0.15) / 0.55).clamp(0.0, 1.0);

              return Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  // Ligne supérieure : Mo actuel -> Mo après modifs OU .../... Mo + %
                  SizedBox(
                    height: 22,
                    child: Stack(
                      alignment: Alignment.center,
                      children: <Widget>[
                        if (1.0 - t > 0.01)
                          Opacity(
                            opacity: (1.0 - t * 2.2).clamp(0.0, 1.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Text(
                                  '$currentMb Mo',
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: AppColors.neutralGray,
                                  ),
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 8),
                                  child: Icon(
                                    Icons.arrow_forward_rounded,
                                    size: 15,
                                    color: AppColors.neutralGray,
                                  ),
                                ),
                                Text(
                                  '$projectedMb Mo',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: hasChanges
                                        ? accentColor
                                        : AppColors.neutralGray,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (t > 0.01)
                          Opacity(
                            opacity: ((t - 0.25) / 0.55).clamp(0.0, 1.0),
                            child: Row(
                              children: <Widget>[
                                CimeLoader(
                                  size: 15,
                                  color: accentColor,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  '$downloadedMb / $totalMb Mo',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: const <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: accentColor,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  '$percent %',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    fontFeatures: const <FontFeature>[
                                      FontFeature.tabularFigures(),
                                    ],
                                    color: accentColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // Bouton "Valider les changements" qui se transforme en barre épaisse
                  GestureDetector(
                    onTap: (!hasChanges || isApplying) ? null : widget.onApply,
                    behavior: HitTestBehavior.opaque,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: Container(
                        width: double.infinity,
                        height: barHeight,
                        color: buttonBg,
                        child: Stack(
                          alignment: Alignment.center,
                          children: <Widget>[
                            // Remplissage de la barre épaisse piloté par Mo
                            if (fillOpacity > 0.01)
                              Positioned.fill(
                                child: Opacity(
                                  opacity: fillOpacity,
                                  child: TweenAnimationBuilder<double>(
                                    tween: Tween<double>(
                                      end: ctrl.byteProgress.clamp(0.0, 1.0),
                                    ),
                                    duration: const Duration(milliseconds: 260),
                                    curve: Curves.easeOutCubic,
                                    builder: (context, value, _) {
                                      return FractionallySizedBox(
                                        alignment: Alignment.centerLeft,
                                        widthFactor: value,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            gradient: LinearGradient(
                                              colors: isDark
                                                  ? <Color>[
                                                      AppColors.darkAccentBlue,
                                                      AppColors
                                                          .darkAccentHighlight,
                                                    ]
                                                  : <Color>[
                                                      AppColors.deepMidnightBlue,
                                                      AppColors.electricCobalt,
                                                    ],
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            // Libellé du bouton avant transformation
                            if (labelOpacity > 0.01)
                              Opacity(
                                opacity: labelOpacity,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.check_rounded,
                                      size: 18,
                                      color: idleLabelColor,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Valider les changements',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: idleLabelColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}
