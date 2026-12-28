// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/widgets/form/cime_animated_input.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Données saisies pour sauvegarder un point géographique.
final class SavedPointDraft {
  const SavedPointDraft({
    required this.name,
    required this.lat,
    required this.lng,
  });

  final String name;
  final double lat;
  final double lng;
}

/// Popup minimaliste permettant de sauvegarder un point géographique dans Traces
/// avec validation en direct (nom requis, unicité du nom, coordonnées valides).
final class SavePointDialog extends StatefulWidget {
  const SavePointDialog({
    super.key,
    required this.initialLat,
    required this.initialLng,
    this.existingNames = const <String>{},
  });

  final double initialLat;
  final double initialLng;
  final Set<String> existingNames;

  static Future<SavedPointDraft?> show(
    BuildContext context, {
    required double initialLat,
    required double initialLng,
    Set<String> existingNames = const <String>{},
  }) {
    return CimeBottomSheet.show<SavedPointDraft>(
      context,
      builder: (_) => SavePointDialog(
        initialLat: initialLat,
        initialLng: initialLng,
        existingNames: existingNames,
      ),
    );
  }

  @override
  State<SavePointDialog> createState() => _SavePointDialogState();
}

final class _SavePointDialogState extends State<SavePointDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _latController;
  late final TextEditingController _lngController;
  late final Set<String> _normalizedExistingNames;

  @override
  void initState() {
    super.initState();
    _normalizedExistingNames = widget.existingNames
        .map((n) => n.trim().toLowerCase())
        .where((n) => n.isNotEmpty)
        .toSet();
    _nameController = TextEditingController();
    _latController =
        TextEditingController(text: widget.initialLat.toStringAsFixed(5));
    _lngController =
        TextEditingController(text: widget.initialLng.toStringAsFixed(5));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  void _closeWithResult(SavedPointDraft? result) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop(result);
  }

  ({
    bool isValid,
    String? message,
    bool nameError,
    bool coordsError,
    bool isHardError,
    double? lat,
    double? lng,
  }) _validate() {
    final name = _nameController.text.trim();
    final lat = double.tryParse(_latController.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lngController.text.trim().replaceAll(',', '.'));
    final coordsValid = lat != null &&
        lng != null &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180;

    if (name.isEmpty) {
      return (
        isValid: false,
        message: 'Veuillez saisir un nom',
        nameError: false,
        coordsError: !coordsValid,
        isHardError: !coordsValid,
        lat: lat,
        lng: lng,
      );
    }

    if (_normalizedExistingNames.contains(name.toLowerCase())) {
      return (
        isValid: false,
        message: 'Ce nom est déjà utilisé',
        nameError: true,
        coordsError: !coordsValid,
        isHardError: true,
        lat: lat,
        lng: lng,
      );
    }

    if (!coordsValid) {
      return (
        isValid: false,
        message: 'Coordonnées invalides',
        nameError: false,
        coordsError: true,
        isHardError: true,
        lat: lat,
        lng: lng,
      );
    }

    return (
      isValid: true,
      message: null,
      nameError: false,
      coordsError: false,
      isHardError: false,
      lat: lat,
      lng: lng,
    );
  }

  void _submit() {
    final v = _validate();
    final lat = v.lat;
    final lng = v.lng;
    if (!v.isValid || lat == null || lng == null) return;
    CimeHaptics.medium();
    _closeWithResult(
      SavedPointDraft(
        name: _nameController.text.trim(),
        lat: lat,
        lng: lng,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    final v = _validate();

    return Stack(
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
                  'Nouveau point',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              CimeAnimatedInput(
                controller: _nameController,
                hint: 'Nom (sommet, refuge, parking…)',
                hasError: v.nameError,
                textInputAction: TextInputAction.next,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: CimeAnimatedInput(
                      controller: _latController,
                      hint: 'Latitude',
                      hasError: v.coordsError,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: CimeAnimatedInput(
                      controller: _lngController,
                      hint: 'Longitude',
                      hasError: v.coordsError,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                        signed: true,
                      ),
                      textInputAction: TextInputAction.done,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (_) => _submit(),
                    ),
                  ),
                ],
              ),
              if (v.message != null) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  v.message ?? '',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: v.isHardError
                        ? AppColors.primaryText(isDark)
                        : AppColors.secondaryText(isDark),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              CimePillButton(
                onPressed: v.isValid ? _submit : null,
                child: const Text('Enregistrer'),
              ),
            ],
          ),
        ),
        Positioned(
          top: CimeCloseButton.cornerInset,
          right: CimeCloseButton.cornerInset,
          child: CimeCloseButton(
            onTap: () => _closeWithResult(null),
          ),
        ),
      ],
    );
  }
}
