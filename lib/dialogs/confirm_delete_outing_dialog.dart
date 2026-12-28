// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_loader.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';

/// Demande confirmation avant de supprimer une sortie hors-ligne téléchargée.
/// Exécute [onConfirm] avec un loader intégré dans le bouton Supprimer avant de
/// se fermer.
final class ConfirmDeleteOutingDialog extends StatefulWidget {
  const ConfirmDeleteOutingDialog({
    super.key,
    required this.onConfirm,
  });

  final Future<void> Function() onConfirm;

  static Future<bool> show(
    BuildContext context, {
    required Future<void> Function() onConfirm,
  }) async {
    final result = await CimeBottomSheet.show<bool>(
      context,
      builder: (_) => ConfirmDeleteOutingDialog(onConfirm: onConfirm),
    );
    return result == true;
  }

  @override
  State<ConfirmDeleteOutingDialog> createState() =>
      _ConfirmDeleteOutingDialogState();
}

final class _ConfirmDeleteOutingDialogState
    extends State<ConfirmDeleteOutingDialog> {
  bool _isDeleting = false;

  Future<void> _handleConfirm() async {
    if (_isDeleting) return;
    CimeHaptics.medium();
    setState(() => _isDeleting = true);
    try {
      await widget.onConfirm();
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = AppColors.primaryText(isDark);
    final mutedColor = AppColors.secondaryText(isDark);

    return PopScope(
      canPop: !_isDeleting,
      child: Stack(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(right: 46),
                  child: Text(
                    'Supprimer la sortie ?',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: titleColor,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Toutes les données hors-ligne (cartes, calques et prévisions neige) de cette sortie seront définitivement supprimées.',
                  style: TextStyle(fontSize: 13.5, color: mutedColor),
                ),
                const SizedBox(height: 20),
                Opacity(
                  opacity: _isDeleting ? 0.45 : 1.0,
                  child: CimePillButton(
                    variant: CimeButtonVariant.secondary,
                    onPressed: _isDeleting
                        ? null
                        : () {
                            CimeHaptics.selection();
                            Navigator.of(context).pop(false);
                          },
                    child: const Text('Annuler'),
                  ),
                ),
                const SizedBox(height: 10),
                CimePillButton(
                  variant: CimeButtonVariant.danger,
                  onPressed: _isDeleting ? null : _handleConfirm,
                  child: _isDeleting
                      ? const CimeLoader(size: 18, color: AppColors.pureWhite)
                      : const Text('Supprimer'),
                ),
              ],
            ),
          ),
          Positioned(
            top: 14,
            right: 14,
            child: IgnorePointer(
              ignoring: _isDeleting,
              child: Opacity(
                opacity: _isDeleting ? 0.4 : 1.0,
                child: CimeCloseButton(
                  onTap: () => Navigator.of(context).pop(false),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
