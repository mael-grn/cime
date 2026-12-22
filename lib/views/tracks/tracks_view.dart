import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/views/tracks/library_all_content_page.dart';
import 'package:cime/widgets/carnet_offline_zones_strip.dart';
import 'package:cime/widgets/cime_pill_button.dart';
import 'package:cime/widgets/scroll_nav_fade_wrapper.dart';

/// Page principale « Bibliothèque » :
/// - En-tête standard « Bibliothèque » en haut
/// - Carrousel horizontal des contenus épinglés (zones hors-ligne téléchargées)
/// - Gros bouton « Voir tout le contenu » ouvrant la liste complète (dossiers, sous-dossiers, tracés, points).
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
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            0,
            viewPadding.top + 18,
            0,
            viewPadding.bottom + 110,
          ),
          children: <Widget>[
            // Titre standard de page
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.screenMargin,
              ),
              child: Text(
                'Bibliothèque',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.7,
                  color: primaryText,
                ),
              ),
            ),
            const SizedBox(height: 22),
            // Contenus épinglés en scroll horizontal
            ListenableBuilder(
              listenable: scope.offlineController,
              builder: (context, _) {
                final regions = scope.offlineController.regions;
                if (regions.isNotEmpty) {
                  return CarnetOfflineZonesStrip(
                    regions: regions,
                    onOpenRegion: (region) {
                      scope.navigationController.enterOfflineRegion(region);
                    },
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.screenMargin,
                      ),
                      child: Text(
                        'Contenus épinglés',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: mutedText,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppDimensions.screenMargin,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              Icons.push_pin_outlined,
                              size: 18,
                              color: mutedText,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Aucun contenu épinglé. Télécharge une zone hors-ligne avec « + ».',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: mutedText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 26),
            // Gros bouton « Voir tout le contenu »
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.screenMargin,
              ),
              child: ListenableBuilder(
                listenable: scope.trackController,
                builder: (context, _) {
                  final tracksCount = scope.trackController.tracks.length;
                  final foldersCount = scope.trackController.folders.length;
                  final summary = foldersCount > 0
                      ? '$tracksCount élément(s) · $foldersCount dossier(s)'
                      : '$tracksCount élément(s)';
                  return Column(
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
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
