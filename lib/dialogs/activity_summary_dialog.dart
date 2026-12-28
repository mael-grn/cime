// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/specific/tracks/track_map_preview.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Popup ancrée en bas affichant le résumé de l'activité terminée :
/// titre + ville de départ, aperçu carré IGN du tracé, puis les données.
/// Retourne `true` lorsque l'utilisateur valide pour l'ajouter en haut de la liste.
final class ActivitySummaryDialog extends StatelessWidget {
  const ActivitySummaryDialog({
    super.key,
    required this.track,
  });

  final Track track;

  static Future<bool> show(
    BuildContext context, {
    required Track track,
    Rect? sourceRect,
    double sourceRadius = 28.0,
    Widget? morphOverlayChild,
  }) async {
    final validated = await CimeBottomSheet.show<bool>(
      context,
      barrierDismissible: true,
      sourceRect: sourceRect,
      sourceRadius: sourceRadius,
      morphOverlayChild: morphOverlayChild,
      builder: (_) => ActivitySummaryDialog(track: track),
    );
    return validated ?? false;
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = AppColors.primaryText(isDark);
    final subtitleColor =
        isDark ? AppColors.iceMistBlue.withAlpha(185) : AppColors.neutralGray;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.86;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Stack(
        children: <Widget>[
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.screenMargin,
              20,
              AppDimensions.screenMargin,
              20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 42),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Activité terminée',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: titleColor,
                        ),
                      ),
                      if (track.massif.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          track.massif,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                            color: subtitleColor,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TrackMapPreview(track: track),
                const SizedBox(height: 16),
                Text(
                  _formatDuration(track.duration ?? Duration.zero),
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.8,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _SummaryCell(
                        label: 'DISTANCE',
                        value: GeoUtils.formatDistance(track.distanceMeters),
                        labelColor: subtitleColor,
                        valueColor: titleColor,
                      ),
                    ),
                    Expanded(
                      child: _SummaryCell(
                        label: 'D+',
                        value:
                            GeoUtils.formatElevation(track.elevationGainMeters),
                        labelColor: subtitleColor,
                        valueColor: titleColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _SummaryCell(
                        label: 'D-',
                        value: '-${track.elevationLossMeters.round()} m',
                        labelColor: subtitleColor,
                        valueColor: titleColor,
                      ),
                    ),
                    Expanded(
                      child: _SummaryCell(
                        label: 'VITESSE MAX',
                        value:
                            '${(track.maxSpeedKmh ?? 0).toStringAsFixed(0)} km/h',
                        labelColor: subtitleColor,
                        valueColor: titleColor,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                CimePillButton(
                  height: 52,
                  onPressed: () {
                    CimeHaptics.medium();
                    Navigator.of(context).pop(true);
                  },
                  child: const Text('VALIDER'),
                ),
              ],
            ),
          ),
          Positioned(
            top: CimeCloseButton.cornerInset,
            right: CimeCloseButton.cornerInset,
            child: CimeCloseButton(
              onTap: () => Navigator.of(context).maybePop(false),
            ),
          ),
        ],
      ),
    );
  }
}

final class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    required this.labelColor,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color labelColor;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: labelColor,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
