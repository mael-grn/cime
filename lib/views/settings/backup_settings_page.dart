// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/confirm_reset_settings_dialog.dart';
import 'package:cime/enums/app_color_palette.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/services/backup_service.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';

/// Sous-page « Sauvegarde & Export » : export/import JSON et réinitialisation.
final class BackupSettingsPage extends StatelessWidget {
  const BackupSettingsPage({super.key});

  static const BackupService _backupService = BackupService();

  Future<void> _exportBackup(BuildContext context) async {
    final scope = AppScope.of(context);
    scope.settingsController.triggerHaptic();
    final json = _backupService.encodeBackup(
      tracks: scope.trackController.tracks,
      isDarkMode: scope.themeController.isDarkMode,
      themeMode: scope.themeController.themeMode,
      accuracyMode: scope.trackController.accuracyMode,
    );
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

    try {
      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Exporter une sauvegarde Cime',
        fileName: 'cime_backup_$stamp.json',
        bytes: Uint8List.fromList(utf8.encode(json)),
      );
      if (savedPath == null || !context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sauvegarde exportée')),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’exporter la sauvegarde')),
      );
    }
  }

  Future<void> _importBackup(BuildContext context) async {
    final scope = AppScope.of(context);
    scope.settingsController.triggerHaptic();
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['json'],
    );
    final path = picked.firstOrNull?.path;
    if (path == null) return;

    try {
      final content = await File(path).readAsString();
      final data = _backupService.decodeBackup(content);
      final restored = scope.trackController.restoreTracks(data.tracks);
      final restoredTheme = data.themeMode;
      if (restoredTheme != null) {
        scope.themeController.setThemeMode(restoredTheme);
      } else if (data.isDarkMode != null) {
        scope.themeController.setDarkMode(data.isDarkMode ?? false);
      }
      if (data.accuracyMode != null) {
        scope.trackController.setAccuracyMode(
          data.accuracyMode ?? GpsAccuracyMode.balanced,
        );
      }
      if (!context.mounted) return;
      final label = restored > 0
          ? 'Sauvegarde importée ($restored élément${restored > 1 ? 's' : ''})'
          : 'Sauvegarde importée';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(label)));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fichier de sauvegarde invalide')),
      );
    }
  }

  Future<void> _resetTutorials(BuildContext context) async {
    final scope = AppScope.of(context);
    scope.settingsController.triggerHaptic();
    await scope.settingsController.resetTutorials();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Tutoriels réinitialisés')),
    );
  }

  Future<void> _resetSettings(BuildContext context) async {
    final scope = AppScope.of(context);
    scope.settingsController.triggerHaptic();
    final confirmed = await ConfirmResetSettingsDialog.show(context);
    if (!confirmed || !context.mounted) return;
    await scope.settingsController.resetToDefaults();
    scope.themeController.setThemeMode(ThemeMode.system);
    scope.themeController.setColorPalette(AppColorPalette.glacier);
    scope.trackController.setAccuracyMode(GpsAccuracyMode.balanced);
    scope.trackController.setAutoPauseEnabled(true);
    scope.trackController.setSpeedHapticsEnabled(false);
    scope.trackController.setGForceHapticsEnabled(false);
    scope.trackController.setGForceMaxG(2.5);
    scope.trackController.setSpeedHapticThresholds(low: 15, mid: 35, high: 55);
    scope.mapController.setBaseLayer(LayerType.planIgn);
    scope.mapController.setSlopesOpacity(0.55);
    scope.mapController.setNorthLocked(false);
    scope.snowController.updateAlgorithmConfig(
      scope.settingsController.snowAlgorithmConfig,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    Widget buildActionRow(IconData icon, String label) {
      return Row(
        children: <Widget>[
          Icon(icon, size: 20, color: primaryText),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w500,
                color: primaryText,
              ),
            ),
          ),
          Icon(Icons.chevron_right_rounded, size: 20, color: secondaryText),
        ],
      );
    }

    return CimeSubPage(
      title: 'Sauvegarde & Export',
      children: <Widget>[
        CimeGroupedColumn(
          children: <Widget>[
            CimeGroupedTapTile(
              onTap: () => _exportBackup(context),
              child: buildActionRow(
                Icons.upload_rounded,
                'Exporter une sauvegarde',
              ),
            ),
            CimeGroupedTapTile(
              onTap: () => _importBackup(context),
              child: buildActionRow(
                Icons.download_rounded,
                'Importer une sauvegarde',
              ),
            ),
            CimeGroupedTapTile(
              onTap: () => _resetTutorials(context),
              child: buildActionRow(
                Icons.school_outlined,
                'Réinitialiser les tutoriels',
              ),
            ),
            CimeGroupedTapTile(
              onTap: () => _resetSettings(context),
              child: buildActionRow(
                Icons.restart_alt_rounded,
                'Réinitialiser les réglages',
              ),
            ),
          ],
        ),
      ],
    );
  }
}
