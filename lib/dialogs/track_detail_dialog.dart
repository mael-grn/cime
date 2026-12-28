// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/specific/tracks/track_card_parts.dart';
import 'package:cime/widgets/specific/tracks/track_map_preview.dart';
import 'package:cime/widgets/specific/tracks/track_summary_card.dart';

/// Popup officielle affichant le détail d'une trace, activité ou point sauvegardé :
/// aperçu IGN cliquable, stats (ou uniquement coordonnées pour un point),
/// case à cocher "Afficher" et suppression.
final class TrackDetailDialog extends StatelessWidget {
  const TrackDetailDialog({
    super.key,
    required this.track,
    required this.mapController,
    required this.onOpenOnMap,
    required this.onDelete,
  });

  final Track track;
  final MapStateController mapController;
  final VoidCallback onOpenOnMap;
  final VoidCallback onDelete;

  static Future<void> show(
    BuildContext context, {
    required Track track,
    required MapStateController mapController,
    required VoidCallback onOpenOnMap,
    required VoidCallback onDelete,
  }) {
    return CimeBottomSheet.show<void>(
      context,
      builder: (_) => TrackDetailDialog(
        track: track,
        mapController: mapController,
        onOpenOnMap: onOpenOnMap,
        onDelete: onDelete,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = AppColors.primaryText(isDark);
    final title = track.massif.isNotEmpty ? track.massif : track.name;
    final formattedDuration = track.duration != null
        ? GeoUtils.formatDuration(track.duration ?? Duration.zero)
        : null;

    return Stack(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.25,
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          GeoUtils.formatDateShort(track.createdAt),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.neutralGray,
                          ),
                        ),
                        const SizedBox(width: 8),
                        TrackTypeTag(track: track),
                      ],
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 14),
          GestureDetector(
            onTap: () {
              CimeHaptics.medium();
              Navigator.of(context).pop();
              onOpenOnMap();
            },
            behavior: HitTestBehavior.opaque,
            child: SizedBox(
              width: double.infinity,
              height: 196,
              child: TrackMapPreview(
                track: track,
                borderRadius: 22,
                aspectRatio: null,
              ),
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: track.isPoint
                ? 74.0
                : (formattedDuration != null ? 132.0 : 78.0),
            child: TrackStatsPanel(
              track: track,
              formattedDuration: formattedDuration,
            ),
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: mapController,
            builder: (context, _) {
              return SizedBox(
                height: 48,
                child: TrackCardActionsRow(
                  isVisibleOnMap: mapController.isTrackVisible(track.id),
                  onToggleMapVisibility: () =>
                      mapController.toggleTrackVisibility(track),
                  onDelete: () {
                    Navigator.of(context).pop();
                    onDelete();
                  },
                ),
              );
            },
          ),
        ],
      ),
        ),
        Positioned(
          top: CimeCloseButton.cornerInset,
          right: CimeCloseButton.cornerInset,
          child: CimeCloseButton(
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ),
      ],
    );
  }
}
