import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';

/// Pilule blanche lumineuse qui se déplace sous la carte, s'élargit à 100 %,
/// agrandit sa typographie et révèle les données supplémentaires à l'intérieur.
final class MorphingStatsPill extends StatelessWidget {
  const MorphingStatsPill({
    super.key,
    required this.track,
    required this.formattedDuration,
    required this.progress,
  });

  final Track track;
  final String? formattedDuration;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final t = progress.clamp(0.0, 1.0);
    final compactOpacity = (1.0 - t * 3.0).clamp(0.0, 1.0);
    final expandedOpacity = ((t - 0.30) / 0.55).clamp(0.0, 1.0);
    final radius = ui.lerpDouble(24.0, 24.0, t) ?? 24.0;

    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[Color(0xFAFFFFFF), Color(0xF0F1F6FC)],
        ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: const Color(0xCCFFFFFF), width: 0.9),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x120C1E3E),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            // État replié : 1 seule ligne alignée (durée + distance)
            if (compactOpacity > 0.01)
              Opacity(
                opacity: compactOpacity,
                child: OverflowBox(
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  alignment: Alignment.center,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        if (track.isPoint)
                          const Text(
                            'Point',
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.deepMidnightBlue,
                            ),
                          )
                        else if (formattedDuration != null) ...<Widget>[
                          Text(
                            formattedDuration ?? '',
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              fontFeatures: <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                              color: AppColors.deepMidnightBlue,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            GeoUtils.formatDistance(track.distanceMeters),
                            maxLines: 1,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              fontFeatures: <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                              color: AppColors.neutralGray,
                            ),
                          ),
                        ] else
                          Text(
                            GeoUtils.formatDistance(track.distanceMeters),
                            maxLines: 1,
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
                  ),
                ),
              ),
            // État déplié : police plus grande + toutes les données dans la pilule
            if (expandedOpacity > 0.01)
              Opacity(
                opacity: expandedOpacity,
                child: OverflowBox(
                  maxHeight: double.infinity,
                  alignment: Alignment.center,
                  child: Transform.scale(
                    scale: ui.lerpDouble(0.92, 1.0, expandedOpacity) ?? 1.0,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: track.isPoint
                          ? _PointCoordinatesInfo(track: track)
                          : _ExpandedPillGrid(
                              track: track,
                              formattedDuration: formattedDuration,
                            ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

final class _PointCoordinatesInfo extends StatelessWidget {
  const _PointCoordinatesInfo({required this.track});

  final Track track;

  static String _formatLat(double lat) {
    final hemi = lat >= 0 ? 'N' : 'S';
    return '${lat.abs().toStringAsFixed(4)}° $hemi';
  }

  static String _formatLng(double lng) {
    final hemi = lng >= 0 ? 'E' : 'O';
    return '${lng.abs().toStringAsFixed(4)}° $hemi';
  }

  @override
  Widget build(BuildContext context) {
    final point = track.points.firstOrNull;
    final coords = point != null
        ? '${_formatLat(point.lat)},  ${_formatLng(point.lng)}'
        : '—';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        const Text(
          'COORDONNÉES',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.7,
            color: AppColors.neutralGray,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          coords,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            color: AppColors.deepMidnightBlue,
          ),
        ),
      ],
    );
  }
}

final class _ExpandedPillGrid extends StatelessWidget {
  const _ExpandedPillGrid({
    required this.track,
    required this.formattedDuration,
  });

  final Track track;
  final String? formattedDuration;

  @override
  Widget build(BuildContext context) {
    final duration = formattedDuration;
    if (duration != null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _PillStatCell(
                  label: 'DURÉE',
                  value: duration,
                  large: true,
                ),
              ),
              Expanded(
                child: _PillStatCell(
                  label: 'DISTANCE',
                  value: GeoUtils.formatDistance(track.distanceMeters),
                  large: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _PillStatCell(
                  label: 'D+',
                  value: GeoUtils.formatElevation(track.elevationGainMeters),
                ),
              ),
              Expanded(
                child: _PillStatCell(
                  label: 'D-',
                  value: '-${track.elevationLossMeters.round()} m',
                ),
              ),
              if (track.isActivity)
                Expanded(
                  child: _PillStatCell(
                    label: 'VITESSE MAX',
                    value:
                        '${(track.maxSpeedKmh ?? 0).toStringAsFixed(0)} km/h',
                  ),
                ),
            ],
          ),
        ],
      );
    }

    return Row(
      children: <Widget>[
        Expanded(
          child: _PillStatCell(
            label: 'DISTANCE',
            value: GeoUtils.formatDistance(track.distanceMeters),
            large: true,
          ),
        ),
        Expanded(
          child: _PillStatCell(
            label: 'D+',
            value: GeoUtils.formatElevation(track.elevationGainMeters),
            large: true,
          ),
        ),
        Expanded(
          child: _PillStatCell(
            label: 'D-',
            value: '-${track.elevationLossMeters.round()} m',
            large: true,
          ),
        ),
      ],
    );
  }
}

final class _PillStatCell extends StatelessWidget {
  const _PillStatCell({
    required this.label,
    required this.value,
    this.large = false,
  });

  final String label;
  final String value;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: AppColors.neutralGray,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          style: TextStyle(
            fontSize: large ? 19 : 16,
            fontWeight: FontWeight.w700,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            color: AppColors.deepMidnightBlue,
          ),
        ),
      ],
    );
  }
}

/// Ligne d'actions dépliée : case à cocher "Afficher" + bouton supprimer rouge icône seule.
final class TrackCardActionsRow extends StatelessWidget {
  const TrackCardActionsRow({
    super.key,
    required this.isVisibleOnMap,
    required this.onToggleMapVisibility,
    required this.onDelete,
  });

  final bool isVisibleOnMap;
  final VoidCallback onToggleMapVisibility;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        GestureDetector(
          onTap: () {
            HapticFeedback.selectionClick();
            onToggleMapVisibility();
          },
          behavior: HitTestBehavior.opaque,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: AppAnimations.appleCurve,
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: isVisibleOnMap
                        ? AppColors.deepMidnightBlue
                        : AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isVisibleOnMap
                          ? AppColors.deepMidnightBlue
                          : const Color(0x450C1E3E),
                      width: 1.5,
                    ),
                  ),
                  child: AnimatedScale(
                    scale: isVisibleOnMap ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutBack,
                    child: const Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: AppColors.pureWhite,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'Afficher',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.deepMidnightBlue,
                  ),
                ),
              ],
            ),
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () {
            HapticFeedback.mediumImpact();
            onDelete();
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.slope40,
              borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
            ),
            child: const Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: AppColors.pureWhite,
            ),
          ),
        ),
      ],
    );
  }
}
