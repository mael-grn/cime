// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/widgets/form/cime_wave_toggle_button.dart';

/// Bouton carte circulaire compact (`42 × 42`) aligné sur `CimeWaveToggleButton` :
/// surface lisse à relief bombé au repos et remplissage progressif depuis le bas
/// lorsqu'il est actif.
final class MapControlButton extends StatelessWidget {
  const MapControlButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.isActive = false,
    this.blurEnabled = true,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool isActive;
  final bool blurEnabled;

  static const double _size = 56.0;

  @override
  Widget build(BuildContext context) {
    return CimeWaveToggleButton(
      width: _size,
      height: _size,
      isActive: isActive,
      pressedScale: 0.91,
      onTap: onTap,
      builder: (context, fgColor) => Icon(icon, color: fgColor, size: 23),
    );
  }
}
