import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/carnet_folder.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_animated_input.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_grouped_column.dart';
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

  Future<void> _openCreateFolderPopup() async {
    final created = await FolderPickerDialog.show(
      context,
      folders: const <CarnetFolder>[],
      isCreateOnly: true,
    );
    final name = created?.newFolderName;
    if (name != null && mounted) {
      Navigator.of(context).pop<FolderPickResult>(
        FolderPickResult.create(name),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final tileBg = isDark ? AppColors.darkPillIdle : AppColors.pillIdleLight;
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
              if (widget.isCreateOnly) ...<Widget>[
                const SizedBox(height: 16),
                CimeAnimatedInput(
                  controller: _nameController,
                  hint: 'Nom du dossier...',
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _submitNewFolder(),
                ),
                const SizedBox(height: 14),
                CimePillButton(
                  onPressed: canCreate ? _submitNewFolder : null,
                  child: const Text('Créer le dossier'),
                ),
              ] else ...<Widget>[
                if (widget.showRootOption ||
                    widget.folders.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 16),
                  CimeGroupedColumn(
                    tileColor: tileBg,
                    itemPadding: EdgeInsets.zero,
                    children: <Widget>[
                      if (widget.showRootOption)
                        CimePressable(
                          onTap: () {
                            CimeHaptics.selection();
                            Navigator.of(context).pop<FolderPickResult>(
                              const FolderPickResult.root(),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 15,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.drive_file_move_rtl_rounded,
                                  size: 20,
                                  color: primaryText,
                                ),
                                const SizedBox(width: 14),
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
                          onTap: () {
                            CimeHaptics.selection();
                            Navigator.of(context).pop<FolderPickResult>(
                              FolderPickResult.existing(folder.id),
                            );
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 15,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.folder_rounded,
                                  size: 20,
                                  color: primaryText,
                                ),
                                const SizedBox(width: 14),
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
                ],
                const SizedBox(height: 14),
                CimePillButton(
                  variant: CimeButtonVariant.primary,
                  onPressed: () {
                    CimeHaptics.selection();
                    _openCreateFolderPopup();
                  },
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.create_new_folder_rounded, size: 19),
                      SizedBox(width: 8),
                      Text('Créer un dossier'),
                    ],
                  ),
                ),
              ],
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
