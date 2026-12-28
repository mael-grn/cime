// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/form/cime_segmented_control.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';
import 'package:cime/widgets/form/modern_toggle.dart';

/// Sous-page « Carte & Affichage » : fond au lancement et verrouillage Nord.
final class MapSettingsPage extends StatelessWidget {
  const MapSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final settings = scope.settingsController;
    final mapController = scope.mapController;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[settings, mapController]),
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final primaryText = AppColors.primaryText(isDark);
        final secondaryText = AppColors.secondaryText(isDark);

        return CimeSubPage(
          title: 'Carte',
          children: <Widget>[
            CimeGroupedColumn(
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Fond au lancement de l\'application',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    CimeSegmentedControl<LayerType>(
                      options: const <CimeSegmentOption<LayerType>>[
                        CimeSegmentOption<LayerType>(
                          value: LayerType.planIgn,
                          label: 'Plan IGN',
                        ),
                        CimeSegmentOption<LayerType>(
                          value: LayerType.ortho,
                          label: 'Satellite',
                        ),
                      ],
                      selected: settings.defaultBaseLayer,
                      onSelected: settings.setDefaultBaseLayer,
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
                            'Verrouiller au Nord',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              color: primaryText,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Garde la carte orientée plein Nord au lancement et bloque la rotation libre.',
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
                      value: settings.northLockByDefault,
                      onChanged: (locked) {
                        settings.setNorthLockByDefault(locked);
                        mapController.setNorthLocked(locked);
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
