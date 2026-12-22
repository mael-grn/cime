import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/delete_track_dialog.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/views/tracks/library_all_content_page.dart';
import 'package:cime/views/tracks/track_detail_page.dart';
import 'package:cime/widgets/cime_pill_button.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';
import 'package:cime/widgets/scroll_nav_fade_wrapper.dart';

/// Page principale « Bibliothèque » :
/// - Section « Derniers éléments consultés » (scroll horizontal)
/// - Section « Éléments épinglés » (uniquement des éléments de la bibliothèque)
/// - Gros bouton « Voir tout le contenu » ouvrant la liste complète.
final class TracksView extends StatelessWidget {
  const TracksView({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final mutedText = AppColors.secondaryText(isDark);
    final cardBg = isDark
        ? AppColors.pureWhite.withAlpha(0x0E)
        : AppColors.inkBlack.withAlpha(0x05);
    final viewPadding = MediaQuery.viewPaddingOf(context);

    return ColoredBox(
      color: AppColors.scaffoldBg(isDark),
      child: ScrollNavFadeWrapper(
        child: ListenableBuilder(
          listenable: scope.trackController,
          builder: (context, _) {
            final tracks = scope.trackController.tracks;
            final folders = scope.trackController.folders;
            final recentTracks = List<Track>.of(tracks)
              ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
            final recentSlice = recentTracks.take(8).toList(growable: false);
            final summary = folders.isNotEmpty
                ? '${tracks.length} élément(s) · ${folders.length} dossier(s)'
                : '${tracks.length} élément(s)';

            return ListView(
              padding: EdgeInsets.fromLTRB(
                0,
                viewPadding.top + 18,
                0,
                viewPadding.bottom + 110,
              ),
              children: <Widget>[
                // 1. Derniers éléments consultés
                _SectionHeader(
                  title: 'Derniers éléments consultés',
                  color: mutedText,
                ),
                const SizedBox(height: 10),
                if (recentSlice.isNotEmpty)
                  SizedBox(
                    height: 82,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.screenMargin,
                      ),
                      itemCount: recentSlice.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 10),
                      itemBuilder: (context, index) {
                        final track = recentSlice[index];
                        return _RecentLibraryTile(
                          track: track,
                          primaryText: primaryText,
                          mutedText: mutedText,
                          onTap: () {
                            CimeHaptics.selection();
                            TrackDetailPage.push(
                              context,
                              track: track,
                              mapController: scope.mapController,
                              onOpenOnMap: () {
                                scope.mapController.focusOnTrack(track);
                                scope.navigationController
                                    .selectTab(AppTab.map);
                              },
                              onDelete: () async {
                                final ok = await DeleteTrackDialog.show(
                                  context,
                                  track: track,
                                );
                                if (!ok) return false;
                                scope.mapController.hideTrack(track.id);
                                scope.trackController.removeTrack(track.id);
                                return true;
                              },
                            );
                          },
                        );
                      },
                    ),
                  )
                else
                  _EmptySectionCard(
                    icon: Icons.history_rounded,
                    message: 'Aucun élément récent pour le moment.',
                    cardBg: cardBg,
                    mutedText: mutedText,
                  ),
                const SizedBox(height: 24),
                // 2. Éléments épinglés (éléments de la bibliothèque uniquement)
                _SectionHeader(
                  title: 'Éléments épinglés',
                  color: mutedText,
                ),
                const SizedBox(height: 10),
                _EmptySectionCard(
                  icon: Icons.push_pin_outlined,
                  message:
                      'Aucun élément épinglé pour le moment.',
                  cardBg: cardBg,
                  mutedText: mutedText,
                ),
                const SizedBox(height: 28),
                // 3. Gros bouton « Voir tout le contenu »
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppDimensions.screenMargin,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      CimePillButton(
                        variant: CimeButtonVariant.primary,
                        height: 54,
                        onPressed: () {
                          CimeHaptics.selection();
                          LibraryAllContentPage.push(context);
                        },
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(Icons.folder_open_rounded, size: 20),
                            SizedBox(width: 10),
                            Text('Voir tout le contenu'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        summary,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: mutedText,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

final class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.color});

  final String title;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.screenMargin,
      ),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

final class _EmptySectionCard extends StatelessWidget {
  const _EmptySectionCard({
    required this.icon,
    required this.message,
    required this.cardBg,
    required this.mutedText,
  });

  final IconData icon;
  final String message;
  final Color cardBg;
  final Color mutedText;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.screenMargin,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: <Widget>[
            Icon(icon, size: 18, color: mutedText),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: TextStyle(fontSize: 13, color: mutedText),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _RecentLibraryTile extends StatelessWidget {
  const _RecentLibraryTile({
    required this.track,
    required this.primaryText,
    required this.mutedText,
    required this.onTap,
  });

  final Track track;
  final Color primaryText;
  final Color mutedText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isPoint = track.points.length <= 1;
    final subtitle = isPoint
        ? (track.massif.isNotEmpty ? track.massif : 'Point enregistré')
        : '${(track.distanceMeters / 1000.0).toStringAsFixed(1)} km · +${track.elevationGainMeters.round()} m';
    return CimePressable(
      onTap: onTap,
      child: SizedBox(
        width: 176,
        child: FrostedGlassSurface(
          borderRadius: BorderRadius.circular(20),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    isPoint ? Icons.place_rounded : Icons.route_rounded,
                    size: 16,
                    color: primaryText,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      track.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: mutedText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
