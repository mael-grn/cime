import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/cime_section_card.dart';
import 'package:cime/widgets/cime_selectable_card.dart';
import 'package:cime/widgets/static_track_thumbnail.dart';

/// Tuile de l'onglet Traces avec hauteur fixe :
/// - Aperçu cartographique Plan IGN + tracé prenant 1/3 de la largeur à gauche
/// - Toutes les données (titre, date, métriques / coordonnées) alignées à droite.
final class TrackSummaryCard extends StatelessWidget {
  const TrackSummaryCard({
    super.key,
    required this.track,
    required this.onTap,
    this.isSelected = false,
    this.onLongPress,
    this.borderRadius,
  });

  final Track track;
  final VoidCallback onTap;
  final bool isSelected;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;

  static const double cardHeight = 122.0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    final title = track.massif.isNotEmpty ? track.massif : track.name;

    return CimeSelectableCard(
      isSelected: isSelected,
      customBorderRadius: borderRadius,
      onTap: onTap,
      onLongPress: onLongPress ?? () {},
      child: CimeSectionCard(
          customBorderRadius: borderRadius,
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            height: TrackSummaryCard.cardHeight - 28,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AspectRatio(
                  aspectRatio: 1.0,
                  child: _SelectableTrackPreview(
                    isSelected: isSelected,
                    child: StaticTrackThumbnail(
                      key: ValueKey<String>('card_thumb_${track.id}'),
                      track: track,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.25,
                                  color: primaryText,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            TrackTypeTag(track: track),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          GeoUtils.formatDateShort(track.createdAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: secondaryText,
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
  }
}

/// Tag pilule compact indiquant le type d'entrée (Point, Activité ou Tracé).
final class TrackTypeTag extends StatelessWidget {
  const TrackTypeTag({super.key, required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final neutralFg = AppColors.primaryText(isDark);
    final neutralBg = isDark
        ? AppColors.pureWhite.withAlpha(0x16)
        : AppColors.iconContainerLight;
    final (String label, Color bg, Color fg) = track.isPoint
        ? ('Point', neutralBg, neutralFg)
        : track.isActivity
            ? ('Activité', neutralBg, neutralFg)
            : ('Tracé', neutralBg, neutralFg);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
          color: fg,
        ),
      ),
    );
  }
}

/// Morphose la silhouette de l'aperçu cartographique sur place (sans décalage)
/// de la forme 8 lobes vers la forme suivante M3 Expressive (6 lobes doux),
/// avec fondu vert et apparition fluide du check centré.
final class _SelectableTrackPreview extends StatelessWidget {
  const _SelectableTrackPreview({
    required this.isSelected,
    required this.child,
  });

  final bool isSelected;
  final Widget child;

  static const Color _selectedGreen = Color(0xFF2E9E5B);

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: isSelected ? 1.0 : 0.0),
      duration: AppAnimations.expressiveDefaultDuration,
      curve: Curves.easeOutCubic,
      builder: (context, t, mapChild) {
        final clamped = t.clamp(0.0, 1.0);
        final checkT = ((clamped - 0.15) / 0.85).clamp(0.0, 1.0);

        return ClipPath(
          clipBehavior: Clip.antiAliasWithSaveLayer,
          clipper: _SelectedShapeClipper(morphT: clamped),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              ?mapChild,
              if (clamped > 0.005)
                ColoredBox(
                  color: _selectedGreen.withAlpha((clamped * 255).round()),
                ),
              if (checkT > 0.005)
                Center(
                  child: Opacity(
                    opacity: checkT,
                    child: Transform.scale(
                      scale: 0.55 + 0.45 * checkT,
                      child: const Icon(
                        Icons.check_rounded,
                        size: 36,
                        color: AppColors.pureWhite,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      child: child,
    );
  }
}

final class _SelectedShapeClipper extends CustomClipper<Path> {
  const _SelectedShapeClipper({required this.morphT});

  final double morphT;

  @override
  Path getClip(Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final baseR = size.shortestSide * 0.5;
    const int samples = 96;
    final path = Path();

    for (int i = 0; i <= samples; i++) {
      final theta = (i / samples) * math.pi * 2;
      // Forme de base (8 lobes) -> forme suivante avec plus d'angles (12 lobes)
      final rFrom = 0.905 + 0.09 * math.cos(8.0 * theta);
      final rTo = 0.91 + 0.085 * math.cos(12.0 * theta);
      final r = baseR * (rFrom + (rTo - rFrom) * morphT);
      final x = center.dx + r * math.cos(theta);
      final y = center.dy + r * math.sin(theta);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(_SelectedShapeClipper oldClipper) =>
      oldClipper.morphT != morphT;
}
