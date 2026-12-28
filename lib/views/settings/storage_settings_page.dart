// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/settings_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/services/storage_manager_service.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_loader.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/form/cime_segmented_control.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';

/// Sous-page « Stockage & Hors-ligne » : occupation réelle du stockage local,
/// limite du cache temporaire et purge propre du cache temporaire.
final class StorageSettingsPage extends StatefulWidget {
  const StorageSettingsPage({super.key});

  @override
  State<StorageSettingsPage> createState() => _StorageSettingsPageState();
}

final class _StorageSettingsPageState extends State<StorageSettingsPage> {
  AppStorageStats? _stats;
  bool _clearingTemp = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_stats == null && !_clearingTemp) {
      _refreshStats();
    }
  }

  Future<void> _refreshStats() async {
    final storage = AppScope.of(context).storageManagerService;
    try {
      final stats = await storage.getStats();
      if (mounted) {
        setState(() => _stats = stats);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _stats = const AppStorageStats(
            tempCacheBytes: 0,
            offlineDataBytes: 0,
          ),
        );
      }
    }
  }

  Future<void> _clearTempCache() async {
    if (_clearingTemp) return;
    final scope = AppScope.of(context);
    scope.settingsController.triggerHaptic();
    setState(() => _clearingTemp = true);
    await Future.wait<void>(<Future<void>>[
      scope.storageManagerService.clearTemporaryCache(),
      Future<void>.delayed(const Duration(milliseconds: 380)),
    ]);
    scope.snowController.clearPointCaches();
    scope.mapController.bumpTileRefresh();
    await _refreshStats();
    if (!mounted) return;
    setState(() => _clearingTemp = false);
  }

  String _formatLimit(int mb) => mb >= 1024 ? '1 Go' : '$mb Mo';

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final settings = scope.settingsController;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final stats = _stats;

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        return CimeSubPage(
          title: 'Stockage & Hors-ligne',
          children: <Widget>[
            CimeGroupedColumn(
              children: <Widget>[
                if (stats == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Center(
                      child: CimeLoader(size: 24, color: primaryText),
                    ),
                  )
                else ...<Widget>[
                  _StorageStatRow(
                    label: 'Cache temporaire',
                    bytes: stats.tempCacheBytes,
                  ),
                  _StorageStatRow(
                    label: 'Données hors-ligne',
                    bytes: stats.offlineDataBytes,
                  ),
                ],
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Limite du cache',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    CimeSegmentedControl<int>(
                      fontSize: 13,
                      options: <CimeSegmentOption<int>>[
                        for (final mb in SettingsController.cacheLimitOptionsMb)
                          CimeSegmentOption<int>(
                            value: mb,
                            label: _formatLimit(mb),
                          ),
                      ],
                      selected: settings.cacheLimitMb,
                      onSelected: (limit) async {
                        settings.setCacheLimitMb(limit);
                        await scope.tileCacheService
                            .pruneTemporaryCacheToLimit(limit);
                        await _refreshStats();
                      },
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 22),
            CimePillButton(
              variant: CimeButtonVariant.secondary,
              height: 48,
              onPressed: _clearingTemp
                  ? () {}
                  : ((stats?.tempCacheBytes ?? 0) == 0 ? null : _clearTempCache),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: _clearingTemp
                    ? CimeLoader(
                        key: const ValueKey<String>('temp_loader'),
                        size: 20,
                        color: primaryText,
                      )
                    : const Text(
                        'Vider le cache temporaire',
                        key: ValueKey<String>('temp_label'),
                      ),
              ),
            ),
          ],
        );
      },
    );
  }
}

final class _StorageStatRow extends StatelessWidget {
  const _StorageStatRow({
    required this.label,
    required this.bytes,
  });

  final String label;
  final int bytes;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(fontSize: 14.5, color: secondaryText),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(end: bytes.toDouble()),
          duration: const Duration(milliseconds: 650),
          curve: Curves.easeOutCubic,
          builder: (context, animatedBytes, _) {
            return Text(
              GeoUtils.formatBytes(animatedBytes.round()),
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                color: primaryText,
              ),
            );
          },
        ),
      ],
    );
  }
}
