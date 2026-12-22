import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/carnet_folder.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_animated_input.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_info_panel.dart';
import 'package:cime/widgets/cime_pill_button.dart';
import 'package:cime/widgets/cime_press_darken.dart';

/// Résultat retourné par [FolderPickerDialog] : soit la racine, soit un dossier existant (id),
/// soit un nouveau nom de dossier à créer.
final class FolderPickResult {
  const FolderPickResult.root()
      : existingFolderId = null,
        newFolderName = null,
        isRoot = true;
  const FolderPickResult.existing(this.existingFolderId)
      : newFolderName = null,
        isRoot = false;
  const FolderPickResult.create(this.newFolderName)
      : existingFolderId = null,
        isRoot = false;

  final String? existingFolderId;
  final String? newFolderName;
  final bool isRoot;
}

/// Popup permettant de choisir un dossier existant (ou la racine) ou d'en créer un nouveau
/// dans le SGF du Carnet.
final class FolderPickerDialog extends StatefulWidget {
  const FolderPickerDialog({
    super.key,
    required this.folders,
    required this.isCreateOnly,
    required this.showRootOption,
  });

  final List<CarnetFolder> folders;
  final bool isCreateOnly;
  final bool showRootOption;

  static Future<FolderPickResult?> show(
    BuildContext context, {
    required List<CarnetFolder> folders,
    bool isCreateOnly = false,
    bool showRootOption = false,
  }) {
    return CimeBottomSheet.show<FolderPickResult>(
      context,
      builder: (_) => FolderPickerDialog(
        folders: folders,
        isCreateOnly: isCreateOnly,
        showRootOption: showRootOption,
      ),
    );
  }

  @override
  State<FolderPickerDialog> createState() => _FolderPickerDialogState();
}

final class _FolderPickerDialogState extends State<FolderPickerDialog> {
  final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submitNewFolder() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;
    CimeHaptics.selection();
    Navigator.of(context).pop<FolderPickResult>(FolderPickResult.create(name));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final canCreate = _nameController.text.trim().isNotEmpty;

    return Stack(
      children: <Widget>[
        SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(right: 46),
                child: Text(
                  widget.isCreateOnly
                      ? 'Nouveau dossier'
                      : 'Déplacer vers un dossier',
                  style: AppTypography.sectionTitle.copyWith(
                    color: primaryText,
                  ),
                ),
              ),
              if (!widget.isCreateOnly &&
                  (widget.showRootOption ||
                      widget.folders.isNotEmpty)) ...<Widget>[
                const SizedBox(height: 16),
                CimeInfoPanel(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      if (widget.showRootOption)
                        CimePressable(
                          overlayBorderRadius: BorderRadius.circular(16),
                          onTap: () {
                            CimeHaptics.selection();
                            Navigator.of(context).pop<FolderPickResult>(
                              const FolderPickResult.root(),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.drive_file_move_rtl_outlined,
                                  size: 20,
                                  color: primaryText,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    'Racine de la Bibliothèque',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.listTitle.copyWith(
                                      color: primaryText,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 20,
                                  color: secondaryText,
                                ),
                              ],
                            ),
                          ),
                        ),
                      for (final folder in widget.folders)
                        CimePressable(
                          overlayBorderRadius: BorderRadius.circular(16),
                          onTap: () {
                            CimeHaptics.selection();
                            Navigator.of(context).pop<FolderPickResult>(
                              FolderPickResult.existing(folder.id),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.folder_outlined,
                                  size: 20,
                                  color: primaryText,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    folder.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.listTitle.copyWith(
                                      color: primaryText,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  size: 20,
                                  color: secondaryText,
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (!widget.isCreateOnly) ...<Widget>[
                Text(
                  'NOUVEAU DOSSIER',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: secondaryText,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              CimeAnimatedInput(
                controller: _nameController,
                hint: 'Nom du dossier...',
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submitNewFolder(),
              ),
              const SizedBox(height: 14),
              CimePillButton(
                onPressed: canCreate ? _submitNewFolder : null,
                child: Text(
                  widget.isCreateOnly ? 'Créer le dossier' : 'Créer et déplacer',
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
