import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_pill_button.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Action sélectionnée depuis le bouton `+` de l'onglet Traces.
enum TracksAddAction {
  startActivity,
  addPoint,
  importGpx,
  createFolder,
  downloadData,
}

/// Popup unifiée ouverte depuis le bouton `+` de l'onglet Traces pour choisir
/// entre lancer une activité, ajouter un point ou importer un GPX.
final class TracksAddDialog extends StatelessWidget {
  const TracksAddDialog({
    super.key,
    this.allowCreateFolder = true,
  });

  final bool allowCreateFolder;

  static Future<TracksAddAction?> show(
    BuildContext context, {
    bool allowCreateFolder = true,
  }) {
    return CimeBottomSheet.show<TracksAddAction>(
      context,
      builder: (_) => TracksAddDialog(allowCreateFolder: allowCreateFolder),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;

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
                  'Ajouter',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: titleColor,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              CimePillButton(
                variant: CimeButtonVariant.primary,
                onPressed: () {
                  CimeHaptics.medium();
                  Navigator.of(context).pop(TracksAddAction.startActivity);
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.play_arrow_rounded, size: 22),
                    SizedBox(width: 10),
                    Text('Lancer une activité'),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              CimePillButton(
                variant: CimeButtonVariant.secondary,
                onPressed: () {
                  CimeHaptics.selection();
                  Navigator.of(context).pop(TracksAddAction.addPoint);
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.place_rounded, size: 20),
                    SizedBox(width: 10),
                    Text('Ajouter un point'),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              CimePillButton(
                variant: CimeButtonVariant.secondary,
                onPressed: () {
                  CimeHaptics.selection();
                  Navigator.of(context).pop(TracksAddAction.importGpx);
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.upload_file_rounded, size: 20),
                    SizedBox(width: 10),
                    Text('Importer un GPX'),
                  ],
                ),
              ),
              if (allowCreateFolder) ...<Widget>[
                const SizedBox(height: 10),
                CimePillButton(
                  variant: CimeButtonVariant.secondary,
                  onPressed: () {
                    CimeHaptics.selection();
                    Navigator.of(context).pop(TracksAddAction.createFolder);
                  },
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(Icons.create_new_folder_outlined, size: 20),
                      SizedBox(width: 10),
                      Text('Créer un dossier'),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 10),
              CimePillButton(
                variant: CimeButtonVariant.secondary,
                onPressed: () {
                  CimeHaptics.selection();
                  Navigator.of(context).pop(TracksAddAction.downloadData);
                },
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(Icons.download_rounded, size: 20),
                    SizedBox(width: 10),
                    Text('Télécharger les données'),
                  ],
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
