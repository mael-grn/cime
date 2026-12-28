// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// Enveloppe une vue défilante et affiche en permanence un dégradé vertical
/// (couleur de fond -> transparent) derrière la barre de navigation.
final class ScrollNavFadeWrapper extends StatelessWidget {
  const ScrollNavFadeWrapper({
    super.key,
    required this.child,
  });

  final Widget child;

  static const double _fadeExtraHeight = 132.0;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = AppColors.scaffoldBg(isDark);
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final fadeHeight = bottomInset + _fadeExtraHeight;

    return Stack(
      children: <Widget>[
        child,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: fadeHeight,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  stops: const <double>[0.0, 0.42, 0.74, 1.0],
                  colors: <Color>[
                    bgColor,
                    bgColor.withAlpha(0xEA),
                    bgColor.withAlpha(0x7A),
                    bgColor.withAlpha(0x00),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
