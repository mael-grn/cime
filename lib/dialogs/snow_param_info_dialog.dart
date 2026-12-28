// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';

/// Popup d'explication détaillée d'un paramètre de l'algorithme neige.
final class SnowParamInfoDialog extends StatelessWidget {
  const SnowParamInfoDialog({
    super.key,
    required this.title,
    required this.description,
  });

  final String title;
  final String description;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String description,
  }) {
    return CimeBottomSheet.show<void>(
      context,
      builder: (_) => SnowParamInfoDialog(
        title: title,
        description: description,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    return Stack(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppDimensions.screenMargin,
            20,
            AppDimensions.screenMargin,
            22,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 46),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                description,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.5,
                  color: secondaryText,
                ),
              ),
            ],
          ),
        ),
        Positioned(
          top: CimeCloseButton.cornerInset,
          right: CimeCloseButton.cornerInset,
          child: CimeCloseButton(
            onTap: () => Navigator.of(context).maybePop(),
          ),
        ),
      ],
    );
  }
}
