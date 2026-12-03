import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/offline_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/utils/geo_utils.dart';

/// Modale de téléchargement d'une zone cartographique hors-ligne.
final class DownloadZoneSheet extends StatefulWidget {
  const DownloadZoneSheet({
    super.key,
    required this.controller,
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
  });

  final OfflineController controller;
  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;

  static Future<void> show(
    BuildContext context, {
    required OfflineController controller,
    required double minLat,
    required double maxLat,
    required double minLng,
    required double maxLng,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.pureWhite,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppDimensions.sheetTopRadius),
        ),
      ),
      builder: (_) => DownloadZoneSheet(
        controller: controller,
        minLat: minLat,
        maxLat: maxLat,
        minLng: minLng,
        maxLng: maxLng,
      ),
    );
  }

  @override
  State<DownloadZoneSheet> createState() => _DownloadZoneSheetState();
}

final class _DownloadZoneSheetState extends State<DownloadZoneSheet> {
  final TextEditingController _nameController = TextEditingController(
    text: 'Massif Chamonix',
  );
  bool _includeSlopes = true;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tiles = GeoUtils.tilesInBounds(
      minLat: widget.minLat,
      maxLat: widget.maxLat,
      minLng: widget.minLng,
      maxLng: widget.maxLng,
      minZoom: 12,
      maxZoom: 14,
    );
    final layerCount = _includeSlopes ? 2 : 1;
    final totalTiles = tiles.length * layerCount;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppDimensions.screenMargin,
          24,
          AppDimensions.screenMargin,
          MediaQuery.viewInsetsOf(context).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Zone hors-ligne', style: AppTypography.sectionTitle),
            const SizedBox(height: 16),
            TextField(
              controller: _nameController,
              style: AppTypography.listTitle,
              decoration: InputDecoration(
                filled: true,
                fillColor: AppColors.iconContainerLight,
                hintText: 'Nom du massif',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    'Inclure pentes 30°–45°',
                    style: AppTypography.listTitle,
                  ),
                ),
                Switch.adaptive(
                  value: _includeSlopes,
                  activeTrackColor: AppColors.inkBlack,
                  onChanged: (v) => setState(() => _includeSlopes = v),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Zoom 12–14 · ~$totalTiles tuiles',
              style: AppTypography.listSubtitle,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: AppDimensions.buttonHeight,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.inkBlack,
                  foregroundColor: AppColors.pureWhite,
                ),
                onPressed: () {
                  final layers = <LayerType>[
                    LayerType.planIgn,
                    if (_includeSlopes) LayerType.slopes,
                  ];
                  final name = _nameController.text.trim().isEmpty
                      ? 'Zone hors-ligne'
                      : _nameController.text.trim();
                  widget.controller.downloadRegion(
                    name: name,
                    minLat: widget.minLat,
                    maxLat: widget.maxLat,
                    minLng: widget.minLng,
                    maxLng: widget.maxLng,
                    minZoom: 12,
                    maxZoom: 14,
                    layers: layers,
                  );
                  Navigator.of(context).pop();
                },
                child: const Text('TÉLÉCHARGER'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
