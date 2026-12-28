// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/carnet_node.dart';
import 'package:cime/widgets/generic/cime_section_card.dart';
import 'package:cime/widgets/form/cime_selectable_card.dart';

/// Carte représentant un dossier (`CarnetFolderComposite`) dans la liste du Carnet.
final class CarnetFolderCard extends StatelessWidget {
  const CarnetFolderCard({
    super.key,
    required this.folder,
    required this.onTap,
    this.isSelected = false,
    this.onLongPress,
    this.borderRadius,
  });

  final CarnetFolderComposite folder;
  final VoidCallback onTap;
  final bool isSelected;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final count = folder.itemCount;
    final subtitle = count == 0
        ? 'Vide'
        : (count == 1 ? '1 élément' : '$count éléments');

    return CimeSelectableCard(
      isSelected: isSelected,
      customBorderRadius: borderRadius,
      onTap: onTap,
      onLongPress: onLongPress ?? () {},
      child: CimeSectionCard(
        customBorderRadius: borderRadius,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: <Widget>[
            AnimatedContainer(
              duration: AppAnimations.expressiveDefaultDuration,
              curve: Curves.easeOutCubic,
              width: isSelected ? 36 : 24,
              height: isSelected ? 36 : 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFF2E9E5B)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(isSelected ? 12 : 18),
              ),
              child: AnimatedSwitcher(
                duration: AppAnimations.expressiveFastDuration,
                transitionBuilder: (child, anim) => ScaleTransition(
                  scale: CurvedAnimation(
                    parent: anim,
                    curve: AppAnimations.expressiveSpringCurve,
                  ),
                  child: FadeTransition(opacity: anim, child: child),
                ),
                child: isSelected
                    ? const Icon(
                        Icons.check_rounded,
                        key: ValueKey<String>('folder_check'),
                        size: 20,
                        color: AppColors.pureWhite,
                      )
                    : Icon(
                        Icons.folder_rounded,
                        key: const ValueKey<String>('folder_icon'),
                        size: 24,
                        color: primaryText,
                      ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                folder.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.2,
                  color: primaryText,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              subtitle,
              maxLines: 1,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: secondaryText,
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              Icons.chevron_right_rounded,
              size: 22,
              color: secondaryText,
            ),
          ],
        ),
      ),
    );
  }
}
