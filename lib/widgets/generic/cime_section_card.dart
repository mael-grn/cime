// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/widgets/generic/frosted_glass_surface.dart';

/// Conteneur global unifié pour toutes les sections et cartes de l'application
/// (éléments du Carnet, sections des Réglages, etc.), strictement aligné sur
/// le style des popups `CimeBottomSheet` (surface opaque bruitée, reflet bleu
/// doux vers le bas, biseau lumineux intérieur et ombre ambiante).
final class CimeSectionCard extends StatelessWidget {
  const CimeSectionCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 24.0,
    this.customBorderRadius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final BorderRadius? customBorderRadius;

  @override
  Widget build(BuildContext context) {
    return FrostedGlassSurface(
      borderRadius: customBorderRadius ?? BorderRadius.circular(borderRadius),
      padding: padding,
      blueSheen: true,
      softSheen: true,
      child: child,
    );
  }
}
