import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/coordinate_format.dart';
import 'package:cime/enums/unit_system.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/form/cime_segmented_control.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';

/// Sous-page « Unités & Coordonnées » : système métrique/impérial et format DD/DMS.
final class UnitsSettingsPage extends StatelessWidget {
  const UnitsSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = AppScope.of(context).settingsController;

    return ListenableBuilder(
      listenable: settings,
      builder: (context, _) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final primaryText = AppColors.primaryText(isDark);

        return CimeSubPage(
          title: 'Unités',
          children: <Widget>[
            CimeGroupedColumn(
              children: <Widget>[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Distance & Altitude',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    CimeSegmentedControl<UnitSystem>(
                      fontSize: 13.5,
                      options: const <CimeSegmentOption<UnitSystem>>[
                        CimeSegmentOption<UnitSystem>(
                          value: UnitSystem.metric,
                          label: 'Métrique (km, m)',
                        ),
                        CimeSegmentOption<UnitSystem>(
                          value: UnitSystem.imperial,
                          label: 'Impérial (mi, ft)',
                        ),
                      ],
                      selected: settings.unitSystem,
                      onSelected: settings.setUnitSystem,
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Format des coordonnées',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 12),
                    CimeSegmentedControl<CoordinateFormat>(
                      fontSize: 13.5,
                      options: const <CimeSegmentOption<CoordinateFormat>>[
                        CimeSegmentOption<CoordinateFormat>(
                          value: CoordinateFormat.decimalDegrees,
                          label: 'Décimal (DD)',
                        ),
                        CimeSegmentOption<CoordinateFormat>(
                          value: CoordinateFormat.dms,
                          label: 'Degrés (DMS)',
                        ),
                      ],
                      selected: settings.coordinateFormat,
                      onSelected: settings.setCoordinateFormat,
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
