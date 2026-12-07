import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/offline_grid_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Bouton flottant « Appliquer » affichant `X Mo → Y Mo` qui se morph en une
/// barre de progression plein écran en verre dépoli (style barre de nav)
/// pilotée par Mo (`... / ... Mo` + `%`) pendant le téléchargement.
final class OfflineApplyMorphBar extends StatefulWidget {
  const OfflineApplyMorphBar({
    super.key,
    required this.controller,
    required this.onApply,
  });

  final OfflineGridController controller;
  final VoidCallback onApply;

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
      duration: const Duration(milliseconds: 540),
      reverseDuration: const Duration(milliseconds: 400),
      value: widget.controller.isApplying ? 1.0 : 0.0,
    );
    _morph = CurvedAnimation(
      parent: _morphController,
      curve: const Cubic(0.18, 1.0, 0.28, 1.0),
      reverseCurve: const Cubic(0.32, 0.0, 0.65, 1.0),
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
        final ctrl = widget.controller;
        final isApplying = ctrl.isApplying;
        final currentMb = _formatMb(ctrl.currentOccupiedMb);
        final projectedMb = _formatMb(ctrl.projectedOccupiedMb);
        final downloadedMb = _formatMb(ctrl.downloadedMb);
        final totalMb = _formatMb(ctrl.totalDownloadMb);
        final percent = (ctrl.byteProgress * 100).round().clamp(0, 100);
        final isOnlyRemove = !isApplying &&
            ctrl.pendingAdd.isEmpty &&
            ctrl.pendingRemove.isNotEmpty;

        return LayoutBuilder(
          builder: (context, constraints) {
            final fullWidth = constraints.maxWidth;
            final compactWidth = math.min(fullWidth, 252.0);

            return AnimatedBuilder(
              animation: _morph,
              builder: (context, _) {
                final t = _morph.value.clamp(0.0, 1.0);
                final width = ui.lerpDouble(compactWidth, fullWidth, t) ??
                    compactWidth;
                final height = ui.lerpDouble(52.0, 78.0, t) ?? 52.0;
                final radius = ui.lerpDouble(26.0, 26.0, t) ?? 26.0;
                final buttonOpacity = (1.0 - t * 2.6).clamp(0.0, 1.0);
                final progressOpacity = ((t - 0.30) / 0.55).clamp(0.0, 1.0);
                final solidBgColor = isOnlyRemove
                    ? AppColors.slope40
                    : AppColors.deepMidnightBlue;

                return GestureDetector(
                  onTap: isApplying ? null : widget.onApply,
                  behavior: HitTestBehavior.opaque,
                  child: SizedBox(
                    width: width,
                    height: height,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          // Fond verre dépoli (identique à la barre de nav) en fondu
                          if (t > 0.02)
                            Opacity(
                              opacity: t,
                              child: FrostedGlassSurface(
                                borderRadius: BorderRadius.circular(radius),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          // Fond pilule pleine "Appliquer" qui s'efface au morphisme
                          if (t < 0.98)
                            Opacity(
                              opacity: (1.0 - t).clamp(0.0, 1.0),
                              child: ColoredBox(color: solidBgColor),
                            ),
                          // Contenu bouton "Appliquer" + X Mo -> Y Mo
                          if (buttonOpacity > 0.01)
                            Opacity(
                              opacity: buttonOpacity,
                              child: OverflowBox(
                                maxWidth: double.infinity,
                                alignment: Alignment.center,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 18,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const Icon(
                                        Icons.check_rounded,
                                        size: 19,
                                        color: AppColors.pureWhite,
                                      ),
                                      const SizedBox(width: 8),
                                      const Text(
                                        'Appliquer',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.pureWhite,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0x28FFFFFF),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          '$currentMb → $projectedMb Mo',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: <FontFeature>[
                                              FontFeature.tabularFigures(),
                                            ],
                                            color: AppColors.pureWhite,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          // Contenu barre de progression par Mo + pourcentage
                          if (progressOpacity > 0.01)
                            Opacity(
                              opacity: progressOpacity,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 14,
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Text(
                                          '$downloadedMb / $totalMb Mo',
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            fontFeatures: <FontFeature>[
                                              FontFeature.tabularFigures(),
                                            ],
                                            color: AppColors.deepMidnightBlue,
                                          ),
                                        ),
                                        const Spacer(),
                                        Text(
                                          '$percent %',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: <FontFeature>[
                                              FontFeature.tabularFigures(),
                                            ],
                                            color: AppColors.deepMidnightBlue,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    _SmoothMbProgressBar(
                                      progress: ctrl.byteProgress,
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
            );
          },
        );
      },
    );
  }
}

final class _SmoothMbProgressBar extends StatelessWidget {
  const _SmoothMbProgressBar({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 8,
        width: double.infinity,
        color: const Color(0x220C1E3E),
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: progress.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) {
            return FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: value,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(
                    colors: <Color>[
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
    );
  }
}
