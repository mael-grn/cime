import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';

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
/// (pré-rempli avec la position GPS ou le centre carte actuel).
final class SavePointDialog extends StatefulWidget {
  const SavePointDialog({
    super.key,
    required this.initialLat,
    required this.initialLng,
  });

  final double initialLat;
  final double initialLng;

  static Future<SavedPointDraft?> show(
    BuildContext context, {
    required double initialLat,
    required double initialLng,
  }) {
    return CimeBottomSheet.show<SavedPointDraft>(
      context,
      builder: (_) => SavePointDialog(
        initialLat: initialLat,
        initialLng: initialLng,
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
  String? _errorText;

  @override
  void initState() {
    super.initState();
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

  void _submit() {
    final lat = double.tryParse(_latController.text.trim().replaceAll(',', '.'));
    final lng = double.tryParse(_lngController.text.trim().replaceAll(',', '.'));
    if (lat == null ||
        lng == null ||
        lat < -90 ||
        lat > 90 ||
        lng < -180 ||
        lng > 180) {
      setState(() => _errorText = 'Coordonnées invalides');
      return;
    }
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(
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
    final fieldBg = isDark ? const Color(0x1FFFFFFF) : AppColors.iconContainerLight;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Nouveau point',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(context).maybePop();
                },
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: fieldBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.close_rounded, size: 18, color: titleColor),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _FlatTextField(
            controller: _nameController,
            hint: 'Nom (sommet, refuge, parking…)',
            backgroundColor: fieldBg,
            textColor: titleColor,
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _FlatTextField(
                  controller: _latController,
                  hint: 'Latitude',
                  backgroundColor: fieldBg,
                  textColor: titleColor,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  textInputAction: TextInputAction.next,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _FlatTextField(
                  controller: _lngController,
                  hint: 'Longitude',
                  backgroundColor: fieldBg,
                  textColor: titleColor,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                    signed: true,
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                ),
              ),
            ],
          ),
          if (_errorText != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _errorText ?? '',
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: AppColors.slope40,
              ),
            ),
          ],
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: AppDimensions.buttonHeight,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: isDark
                    ? AppColors.electricCobalt
                    : AppColors.deepMidnightBlue,
                foregroundColor: AppColors.pureWhite,
                shape: const StadiumBorder(),
                elevation: 0,
              ),
              onPressed: _submit,
              child: const Text(
                'Enregistrer',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

final class _FlatTextField extends StatelessWidget {
  const _FlatTextField({
    required this.controller,
    required this.hint,
    required this.backgroundColor,
    required this.textColor,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final Color backgroundColor;
  final Color textColor;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        onSubmitted: onSubmitted,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: textColor,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(
            fontSize: 14,
            color: AppColors.neutralGray,
          ),
          isDense: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
        ),
      ),
    );
  }
}
