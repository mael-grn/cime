import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/views/settings/about_settings_page.dart';
import 'package:cime/views/settings/appearance_settings_page.dart';
import 'package:cime/views/settings/backup_settings_page.dart';
import 'package:cime/views/settings/gps_settings_page.dart';
import 'package:cime/views/settings/map_settings_page.dart';
import 'package:cime/views/settings/snow_algorithm_settings_page.dart';
import 'package:cime/views/settings/storage_settings_page.dart';
import 'package:cime/views/settings/tests_settings_page.dart';
import 'package:cime/views/settings/units_settings_page.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';
import 'package:cime/widgets/generic/scroll_nav_fade_wrapper.dart';

/// Vue principale des Réglages regroupée en grandes catégories (`CimeSectionCard`),
/// chacune contenant une liste épurée de sous-pages cliquables.
final class SettingsView extends StatelessWidget {
  const SettingsView({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final themeController = scope.themeController;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = AppColors.scaffoldBg(isDark);

    return ColoredBox(
      color: bgColor,
      child: SafeArea(
        bottom: false,
        child: ScrollNavFadeWrapper(
          child: ListenableBuilder(
                  listenable: themeController,
                  builder: (context, _) {
                    final (IconData themeIcon, _) =
                        AppearanceSettingsPage.summaryFor(
                      themeController.themeMode,
                    );

                    return ListView(
                      key: const PageStorageKey<String>('settings_list'),
                      padding: const EdgeInsets.fromLTRB(
                        AppDimensions.screenMargin,
                        18,
                        AppDimensions.screenMargin,
                        180,
                      ),
                      children: <Widget>[
                        _SettingsCategorySection(
                          title: 'Affichage & Interface',
                          items: <_SettingsRowItem>[
                            _SettingsRowItem(
                              icon: themeIcon,
                              title: 'Apparence',
                              onTap: () => CimeSubPage.push<void>(
                                context,
                                builder: (_) => const AppearanceSettingsPage(),
                              ),
                            ),
                            _SettingsRowItem(
                              icon: Icons.straighten_rounded,
                              title: 'Unités',
                              onTap: () => CimeSubPage.push<void>(
                                context,
                                builder: (_) => const UnitsSettingsPage(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        _SettingsCategorySection(
                          title: 'Carte & Montagne',
                          items: <_SettingsRowItem>[
                            _SettingsRowItem(
                              icon: Icons.map_outlined,
                              title: 'Carte',
                              onTap: () => CimeSubPage.push<void>(
                                context,
                                builder: (_) => const MapSettingsPage(),
                              ),
                            ),
                            _SettingsRowItem(
                              icon: Icons.gps_fixed_rounded,
                              title: 'GPS & Batterie',
                              onTap: () => CimeSubPage.push<void>(
                                context,
                                builder: (_) => const GpsSettingsPage(),
                              ),
                            ),
                            _SettingsRowItem(
                              icon: Icons.ac_unit_rounded,
                              title: 'Algorithme neige',
                              onTap: () => CimeSubPage.push<void>(
                                context,
                                builder: (_) =>
                                    const SnowAlgorithmSettingsPage(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        _SettingsCategorySection(
                          title: 'Stockage & Données',
                          items: <_SettingsRowItem>[
                            _SettingsRowItem(
                              icon: Icons.sd_storage_outlined,
                              title: 'Stockage & Hors-ligne',
                              onTap: () => CimeSubPage.push<void>(
                                context,
                                builder: (_) => const StorageSettingsPage(),
                              ),
                            ),
                            _SettingsRowItem(
                              icon: Icons.save_alt_rounded,
                              title: 'Sauvegarde & Export',
                              onTap: () => CimeSubPage.push<void>(
                                context,
                                builder: (_) => const BackupSettingsPage(),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        _SettingsCategorySection(
                          title: 'Sécurité & Application',
                          items: <_SettingsRowItem>[
                            _SettingsRowItem(
                              icon: Icons.shield_outlined,
                              title: 'Sécurité & À propos',
                              onTap: () => CimeSubPage.push<void>(
                                context,
                                builder: (_) => const AboutSettingsPage(),
                              ),
                            ),
                            _SettingsRowItem(
                              icon: Icons.science_outlined,
                              title: 'Tests',
                              onTap: () => CimeSubPage.push<void>(
                                context,
                                builder: (_) => const TestsSettingsPage(),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
    );
  }
}

final class _SettingsRowItem {
  const _SettingsRowItem({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
}

final class _SettingsCategorySection extends StatelessWidget {
  const _SettingsCategorySection({
    required this.title,
    required this.items,
  });

  final String title;
  final List<_SettingsRowItem> items;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(left: 10, bottom: 10),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.15,
              color: primaryText,
            ),
          ),
        ),
        CimeGroupedColumn(
          children: <Widget>[
            for (final item in items)
              CimeGroupedTapTile(
                onTap: () {
                  AppScope.of(context).settingsController.triggerHaptic();
                  item.onTap();
                },
                child: Row(
                  children: <Widget>[
                    Icon(item.icon, size: 21, color: primaryText),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w500,
                          color: primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 21,
                      color: secondaryText,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
