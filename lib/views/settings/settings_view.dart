import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/safety_warning_dialog.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/widgets/frosted_mesh_background.dart';

/// Paramètres minimalistes : batterie GPS, sécurité montagne et mentions IGN.
final class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final trackController = AppScope.of(context).trackController;

    return Scaffold(
      body: FrostedMeshBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppDimensions.screenMargin,
                  12,
                  AppDimensions.screenMargin,
                  0,
                ),
                child: Row(
                  children: <Widget>[
                    GestureDetector(
                      onTap: () => Navigator.of(context).pop(),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.pureWhite,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Text('Réglages', style: AppTypography.screenTitle),
                  ],
                ),
              ),
              const SizedBox(height: AppDimensions.sectionGap),
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    color: AppColors.pureWhite,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(AppDimensions.sheetTopRadius),
                    ),
                  ),
                  child: ListenableBuilder(
                    listenable: trackController,
                    builder: (context, _) {
                      return ListView(
                        padding: const EdgeInsets.all(
                          AppDimensions.screenMargin,
                        ),
                        children: <Widget>[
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
                                      child: Container(
                                        height: 44,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: trackController.accuracyMode ==
                                                  mode
                                              ? AppColors.inkBlack
                                              : AppColors.iconContainerLight,
                                          borderRadius: BorderRadius.circular(
                                            AppDimensions.pillRadius,
                                          ),
                                        ),
                                        child: Text(
                                          mode.label,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color:
                                                trackController.accuracyMode ==
                                                        mode
                                                    ? AppColors.pureWhite
                                                    : AppColors.inkBlack,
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
            ],
          ),
        ),
      ),
    );
  }
}
