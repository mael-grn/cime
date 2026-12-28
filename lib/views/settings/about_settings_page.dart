import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/safety_warning_dialog.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';

/// Sous-page « Sécurité & À propos » : clause de sécurité BERA et licences.
final class AboutSettingsPage extends StatelessWidget {
  const AboutSettingsPage({super.key});

  static const String _repoUrl = 'https://github.com/mael-grn/cime';
  static const String _repoDisplay = 'github.com/mael-grn/cime';
  static const String _appVersion = '0.1.0';

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settingsController;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    return CimeSubPage(
      title: 'Sécurité & À propos',
      children: <Widget>[
        CimeGroupedColumn(
          children: <Widget>[
            CimeGroupedTapTile(
              onTap: () {
                settings.triggerHaptic();
                SafetyWarningDialog.show(context);
              },
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Clause de sécurité',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w500,
                        color: primaryText,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: secondaryText,
                  ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Sources',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: primaryText,
                  ),
                ),
                Flexible(
                  child: Text(
                    '${IgnConfig.attribution} · Etalab 2.0',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: 13.5, color: secondaryText),
                  ),
                ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Licence',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: primaryText,
                  ),
                ),
                Text(
                  'MPL-2.0',
                  style: TextStyle(fontSize: 14, color: secondaryText),
                ),
              ],
            ),
            CimeGroupedTapTile(
              onTap: () {
                settings.triggerHaptic();
                Clipboard.setData(const ClipboardData(text: _repoUrl));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Lien du dépôt copié')),
                );
              },
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Code source',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: primaryText,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      _repoDisplay,
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 13.5, color: secondaryText),
                    ),
                  ),
                ],
              ),
            ),
            CimeGroupedTapTile(
              onTap: () {
                settings.triggerHaptic();
                showLicensePage(
                  context: context,
                  applicationName: 'Cime',
                  applicationVersion: _appVersion,
                  applicationLegalese:
                      'Distribué sous licence Mozilla Public License 2.0 (MPL-2.0).',
                );
              },
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Licences open source',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: primaryText,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: secondaryText,
                  ),
                ],
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  'Version',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: primaryText,
                  ),
                ),
                Text(
                  'Cime $_appVersion',
                  style: TextStyle(fontSize: 14, color: secondaryText),
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Développement',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Cette application a été principalement développée avec l’aide de l’intelligence artificielle.',
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.4,
                    color: secondaryText,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
