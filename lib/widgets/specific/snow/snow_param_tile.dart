// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/snow_param_info_dialog.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/form/modern_opacity_slider.dart';
import 'package:cime/widgets/form/modern_toggle.dart';

/// En-tête de section épuré pour les réglages de l'algorithme neige.
final class SnowParamSectionHeader extends StatelessWidget {
  const SnowParamSectionHeader({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 10),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.15,
          color: AppColors.primaryText(isDark),
        ),
      ),
    );
  }
}

/// Paramètre activable/désactivable avec curseur(s) repliable(s) en douceur.
final class SnowToggleParamTile extends StatelessWidget {
  const SnowToggleParamTile({
    super.key,
    required this.title,
    required this.enabled,
    required this.onToggle,
    this.valueLabel,
    this.infoDescription,
    this.sliders = const <Widget>[],
  });

  final String title;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final String? valueLabel;
  final String? infoDescription;
  final List<Widget> sliders;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final info = infoDescription;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: primaryText,
                      ),
                    ),
                  ),
                  if (info != null)
                    _ParamInfoButton(title: title, description: info),
                ],
              ),
            ),
            if (enabled && valueLabel != null) ...<Widget>[
              Text(
                valueLabel ?? '',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                  color: secondaryText,
                ),
              ),
              const SizedBox(width: 10),
            ],
            ModernToggle(value: enabled, onChanged: onToggle),
          ],
        ),
        if (sliders.isNotEmpty)
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: AppAnimations.appleCurve,
            alignment: Alignment.topCenter,
            child: enabled
                ? Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: sliders,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );
  }
}

/// Curseur compact avec libellé optionnel (pour seuils ou sous-paramètres).
final class SnowSliderParamTile extends StatelessWidget {
  const SnowSliderParamTile({
    super.key,
    required this.title,
    required this.valueLabel,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.infoDescription,
    this.pillLabelBuilder,
    this.compactHeader = false,
  });

  final String title;
  final String valueLabel;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final String? infoDescription;
  final String Function(double value)? pillLabelBuilder;
  final bool compactHeader;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final info = infoDescription;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      title,
                      style: TextStyle(
                        fontSize: compactHeader ? 13 : 15,
                        fontWeight: FontWeight.w500,
                        color: compactHeader
                            ? AppColors.secondaryText(isDark)
                            : AppColors.primaryText(isDark),
                      ),
                    ),
                  ),
                  if (info != null)
                    _ParamInfoButton(title: title, description: info),
                ],
              ),
            ),
            Text(
              valueLabel,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                color: AppColors.secondaryText(isDark),
              ),
            ),
          ],
        ),
        ModernOpacitySlider(
          value: value,
          min: min,
          max: max,
          onChanged: onChanged,
          labelBuilder: pillLabelBuilder,
        ),
      ],
    );
  }
}

final class _ParamInfoButton extends StatelessWidget {
  const _ParamInfoButton({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        CimeHaptics.selection();
        SnowParamInfoDialog.show(
          context,
          title: title,
          description: description,
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Icon(
          Icons.info_outline_rounded,
          size: 16,
          color: AppColors.secondaryText(isDark),
        ),
      ),
    );
  }
}
