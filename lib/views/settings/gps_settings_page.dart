import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/gps_eco_warning_dialog.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/widgets/cime_grouped_column.dart';
import 'package:cime/widgets/cime_segmented_control.dart';
import 'package:cime/widgets/cime_sub_page.dart';
import 'package:cime/widgets/modern_toggle.dart';

/// Sous-page « GPS & Batterie » : précision d'échantillonnage et pause automatique.
final class GpsSettingsPage extends StatelessWidget {
  const GpsSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final trackController = scope.trackController;
    final settings = scope.settingsController;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[trackController, settings]),
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final primaryText = AppColors.primaryText(isDark);

        return CimeSubPage(
          title: 'GPS & Batterie',
          children: <Widget>[
            CimeGroupedColumn(
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Précision GPS',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    CimeSegmentedControl<GpsAccuracyMode>(
                      fontSize: 13,
                      options: <CimeSegmentOption<GpsAccuracyMode>>[
                        for (final mode in GpsAccuracyMode.values)
                          CimeSegmentOption<GpsAccuracyMode>(
                            value: mode,
                            label: mode.label,
                          ),
                      ],
                      selected: trackController.accuracyMode,
                      onSelected: (mode) async {
                        if (mode == GpsAccuracyMode.eco) {
                          final confirmed =
                              await GpsEcoWarningDialog.show(context);
                          if (!confirmed) return;
                        }
                        trackController.setAccuracyMode(mode);
                      },
                    ),
                  ],
                ),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Pause automatique dans les activités',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w500,
                          color: primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ModernToggle(
                      value: settings.autoPauseEnabled,
                      onChanged: (enabled) {
                        settings.setAutoPauseEnabled(enabled);
                        trackController.setAutoPauseEnabled(enabled);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
