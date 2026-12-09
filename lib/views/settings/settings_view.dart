import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/safety_warning_dialog.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/services/backup_service.dart';
import 'package:cime/widgets/modern_toggle.dart';
import 'package:cime/widgets/page_bottom_artwork.dart';

/// Paramètres minimalistes sans titre en haut :
/// Apparence (thème sombre), Sauvegarde (export/import), GPS & Batterie, À propos.
final class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  static const BackupService _backupService = BackupService();

  Future<void> _exportBackup(BuildContext context) async {
    HapticFeedback.selectionClick();
    final scope = AppScope.of(context);
    final json = _backupService.encodeBackup(
      tracks: scope.trackController.tracks,
      isDarkMode: scope.themeController.isDarkMode,
      accuracyMode: scope.trackController.accuracyMode,
    );
    final now = DateTime.now();
    final stamp =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

    try {
      final savedPath = await FilePicker.saveFile(
        dialogTitle: 'Exporter une sauvegarde Cîme',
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
    HapticFeedback.selectionClick();
    final scope = AppScope.of(context);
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
      if (data.isDarkMode != null) {
        scope.themeController.setDarkMode(data.isDarkMode ?? false);
      }
      if (data.accuracyMode != null) {
        scope.trackController.setAccuracyMode(
          data.accuracyMode ?? GpsAccuracyMode.balanced,
        );
      }
      if (!context.mounted) return;
      final label = restored > 0
          ? 'Sauvegarde importée ($restored trace${restored > 1 ? 's' : ''})'
          : 'Sauvegarde importée';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(label)));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fichier de sauvegarde invalide')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final trackController = scope.trackController;
    final themeController = scope.themeController;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0A0F1A) : AppColors.snowWhite;
    final primaryText = isDark ? AppColors.snowWhite : AppColors.deepMidnightBlue;
    final secondaryText =
        isDark ? const Color(0xFF94A3B8) : AppColors.neutralGray;
    final pillIdleBg =
        isDark ? const Color(0xFF162136) : const Color(0xFFEBF1F8);
    final pillActiveBg =
        isDark ? AppColors.electricCobalt : AppColors.deepMidnightBlue;

    return ColoredBox(
      color: bgColor,
      child: Stack(
        children: <Widget>[
          const Align(
            alignment: Alignment.bottomCenter,
            child: IgnorePointer(
              child: PageBottomArtwork(
                tab: AppTab.settings,
                assetPath: 'assets/images/bg_3.png',
              ),
            ),
          ),
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: Listenable.merge(<Listenable>[
                  trackController,
                  themeController,
                ]),
                builder: (context, _) {
                  return ListView(
                    key: const PageStorageKey<String>('settings_list'),
                    padding: const EdgeInsets.fromLTRB(
                      AppDimensions.screenMargin,
                      20,
                      AppDimensions.screenMargin,
                      180,
                    ),
                    children: <Widget>[
                      Text(
                        'Apparence',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 14),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          themeController.toggle();
                        },
                        behavior: HitTestBehavior.opaque,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: pillIdleBg,
                            borderRadius: BorderRadius.circular(
                              AppDimensions.pillRadius,
                            ),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                themeController.isDarkMode
                                    ? Icons.dark_mode_rounded
                                    : Icons.light_mode_rounded,
                                size: 20,
                                color: primaryText,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Thème sombre',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                    color: primaryText,
                                  ),
                                ),
                              ),
                              ModernToggle(
                                value: themeController.isDarkMode,
                                onChanged: themeController.setDarkMode,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'Sauvegarde',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _BackupPillButton(
                              icon: Icons.upload_rounded,
                              label: 'Exporter',
                              backgroundColor: pillActiveBg,
                              foregroundColor: AppColors.pureWhite,
                              onTap: () => _exportBackup(context),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _BackupPillButton(
                              icon: Icons.download_rounded,
                              label: 'Importer',
                              backgroundColor: pillIdleBg,
                              foregroundColor: primaryText,
                              onTap: () => _importBackup(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'GPS & Batterie',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          for (final mode in GpsAccuracyMode.values)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                child: GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    trackController.setAccuracyMode(mode);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 240),
                                    curve: AppAnimations.appleCurve,
                                    height: 44,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color:
                                          trackController.accuracyMode == mode
                                              ? pillActiveBg
                                              : pillIdleBg,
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
                                            trackController.accuracyMode == mode
                                                ? AppColors.pureWhite
                                                : primaryText,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'À propos',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 14),
                      GestureDetector(
                        onTap: () => SafetyWarningDialog.show(context),
                        child: Text(
                          'Clause de sécurité montagne',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                            color: primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${IgnConfig.attribution} — Licence Ouverte / Etalab 2.0',
                        style: TextStyle(fontSize: 12.5, color: secondaryText),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _BackupPillButton extends StatelessWidget {
  const _BackupPillButton({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 18, color: foregroundColor),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: foregroundColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
