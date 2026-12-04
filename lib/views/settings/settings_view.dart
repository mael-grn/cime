import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/safety_warning_dialog.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/widgets/page_bottom_artwork.dart';

/// Paramètres minimalistes sur fond blanc légèrement bleuté avec `bg_3.png` en bas.
final class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final trackController = AppScope.of(context).trackController;

    return ColoredBox(
      color: AppColors.snowWhite,
      child: Column(
        children: <Widget>[
          Expanded(
            child: SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: trackController,
                builder: (context, _) {
                  return ListView(
                    key: const PageStorageKey<String>('settings_list'),
                    padding: const EdgeInsets.fromLTRB(
                      AppDimensions.screenMargin,
                      16,
                      AppDimensions.screenMargin,
                      16,
                    ),
                    children: <Widget>[
                      const Text(
                        'Réglages',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.5,
                          color: AppColors.deepMidnightBlue,
                        ),
                      ),
                      const SizedBox(height: 28),
                      const Text(
                        'GPS & Batterie',
                        style: AppTypography.sectionTitle,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          for (final mode in GpsAccuracyMode.values)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: GestureDetector(
                                  onTap: () =>
                                      trackController.setAccuracyMode(mode),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 240),
                                    curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: trackController.accuracyMode ==
                                              mode
                                          ? AppColors.deepMidnightBlue
                                          : const Color(0xFFEBF1F8),
                                      borderRadius: BorderRadius.circular(
                                        AppDimensions.pillRadius,
                                      ),
                                    ),
                                    child: Text(
                                      mode.label,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: trackController.accuracyMode ==
                                                mode
                                            ? AppColors.pureWhite
                                            : AppColors.deepMidnightBlue,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 32),
                      const Text(
                        'À propos',
                        style: AppTypography.sectionTitle,
                      ),
                      const SizedBox(height: 16),
                      GestureDetector(
                        onTap: () => SafetyWarningDialog.show(context),
                        child: const Text(
                          'Clause de sécurité montagne',
                          style: AppTypography.listTitle,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        '${IgnConfig.attribution} — Licence Ouverte / Etalab 2.0',
                        style: AppTypography.listSubtitle,
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const PageBottomArtwork(
            tab: AppTab.settings,
            assetPath: 'assets/images/bg_3.png',
          ),
        ],
      ),
    );
  }
}
