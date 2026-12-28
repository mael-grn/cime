// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/gps_eco_warning_dialog.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/form/cime_segmented_control.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';
import 'package:cime/widgets/form/modern_opacity_slider.dart';
import 'package:cime/widgets/form/modern_toggle.dart';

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
        final secondaryText = AppColors.secondaryText(isDark);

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
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Pause automatique dans les activités',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              color: primaryText,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Ignore les micro-déplacements à l\'arrêt pour ne pas fausser la trace.',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              color: secondaryText,
                            ),
                          ),
                        ],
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
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Alerte zone avalanche (risque 4+)',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w500,
                                  color: primaryText,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Sonne et vibre en activité dès l\'entrée en zone 4/5 ou 5/5.',
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ModernToggle(
                          value: settings.avalancheAlertsEnabled,
                          onChanged: (enabled) {
                            settings.setAvalancheAlertsEnabled(enabled);
                            trackController.setAvalancheAlertsEnabled(enabled);
                          },
                        ),
                      ],
                    ),
                    if (settings.avalancheAlertsEnabled) ...<Widget>[
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'Détection des pistes à proximité',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: primaryText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Désactive l\'alerte à moins de 50 m d\'une piste balisée (hors freeride).',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    height: 1.35,
                                    color: secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          ModernToggle(
                            value: settings.avalanchePisteExclusionEnabled,
                            onChanged: (enabled) {
                              settings.setAvalanchePisteExclusionEnabled(
                                enabled,
                              );
                              trackController.setAvalanchePisteExclusionEnabled(
                                enabled,
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Retour haptique de vitesse',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w500,
                                  color: primaryText,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Vibre par impulsions en descente selon les paliers de vitesse réglés.',
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ModernToggle(
                          value: settings.speedHapticsEnabled,
                          onChanged: (enabled) {
                            settings.setSpeedHapticsEnabled(enabled);
                            trackController.setSpeedHapticsEnabled(enabled);
                          },
                        ),
                      ],
                    ),
                    if (settings.speedHapticsEnabled) ...<Widget>[
                      const SizedBox(height: 16),
                      _SpeedThresholdSlider(
                        label: 'Palier faible',
                        valueKmh: settings.speedHapticLowKmh,
                        min: 5,
                        max: 45,
                        previewIntervalMs: 700,
                        onPreviewPulse: () => CimeHaptics.speedPulse(1),
                        primaryText: primaryText,
                        secondaryText: AppColors.secondaryText(isDark),
                        onChanged: (v) {
                          settings.setSpeedHapticThresholds(low: v);
                          trackController.setSpeedHapticThresholds(
                            low: settings.speedHapticLowKmh,
                            mid: settings.speedHapticMidKmh,
                            high: settings.speedHapticHighKmh,
                          );
                        },
                      ),
                      const SizedBox(height: 8),
                      _SpeedThresholdSlider(
                        label: 'Palier fort',
                        valueKmh: settings.speedHapticHighKmh,
                        min: (settings.speedHapticLowKmh + 5).toDouble(),
                        max: 110,
                        previewIntervalMs: 750,
                        onPreviewPulse: () => CimeHaptics.speedPulse(2),
                        primaryText: primaryText,
                        secondaryText: AppColors.secondaryText(isDark),
                        onChanged: (v) {
                          settings.setSpeedHapticThresholds(high: v);
                          trackController.setSpeedHapticThresholds(
                            low: settings.speedHapticLowKmh,
                            mid: settings.speedHapticMidKmh,
                            high: settings.speedHapticHighKmh,
                          );
                        },
                      ),
                    ],
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Vibration force G',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w500,
                                  color: primaryText,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Vibre en continu proportionnellement aux G encaissés en virage.',
                                style: TextStyle(
                                  fontSize: 13,
                                  height: 1.35,
                                  color: secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ModernToggle(
                          value: settings.gForceHapticsEnabled,
                          onChanged: (enabled) {
                            settings.setGForceHapticsEnabled(enabled);
                            trackController.setGForceHapticsEnabled(enabled);
                          },
                        ),
                      ],
                    ),
                    if (settings.gForceHapticsEnabled) ...<Widget>[
                      const SizedBox(height: 16),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              'Échelle max (zone morte 1,25 G)',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: AppColors.secondaryText(isDark),
                              ),
                            ),
                          ),
                          Text(
                            '${settings.gForceMaxG.toStringAsFixed(1)} G',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                              color: primaryText,
                            ),
                          ),
                        ],
                      ),
                      ModernOpacitySlider(
                        value: settings.gForceMaxG,
                        min: 1.5,
                        max: 4.0,
                        labelBuilder: (v) => '${v.toStringAsFixed(1)} G',
                        onChanged: (v) {
                          settings.setGForceMaxG(v);
                          trackController.setGForceMaxG(settings.gForceMaxG);
                        },
                      ),
                    ],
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

final class _SpeedThresholdSlider extends StatelessWidget {
  const _SpeedThresholdSlider({
    required this.label,
    required this.valueKmh,
    required this.min,
    required this.max,
    required this.previewIntervalMs,
    required this.onPreviewPulse,
    required this.primaryText,
    required this.secondaryText,
    required this.onChanged,
  });

  final String label;
  final int valueKmh;
  final double min;
  final double max;
  final int previewIntervalMs;
  final VoidCallback onPreviewPulse;
  final Color primaryText;
  final Color secondaryText;
  final ValueChanged<int> onChanged;

  void _playPreview() {
    onPreviewPulse();
    Timer(Duration(milliseconds: previewIntervalMs), onPreviewPulse);
    Timer(Duration(milliseconds: previewIntervalMs * 2), onPreviewPulse);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: secondaryText,
                ),
              ),
            ),
            Text(
              '$valueKmh km/h',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                color: primaryText,
              ),
            ),
            const SizedBox(width: 8),
            Tooltip(
              message: 'Tester la vibration',
              child: CimeCloseButton(
                size: 32,
                iconSize: 16,
                icon: Icons.vibration_rounded,
                isPrimary: false,
                onTap: _playPreview,
              ),
            ),
          ],
        ),
        ModernOpacitySlider(
          value: valueKmh.toDouble().clamp(min, max),
          min: min,
          max: max,
          labelBuilder: (v) => '${v.round()} km/h',
          onChanged: (v) => onChanged(v.round()),
        ),
      ],
    );
  }
}
