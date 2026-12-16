import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/cached_ign_tile_provider.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/track.dart';
import 'package:cime/widgets/saved_point_pin.dart';

/// Aperçu cartographique carré pleine largeur sur fond Plan IGN avec le tracé
/// de l'activité et coins arrondis (100 % offline-first via le cache de tuiles).
final class TrackMapPreview extends StatefulWidget {
  const TrackMapPreview({
    super.key,
    required this.track,
    this.borderRadius = 20.0,
    this.aspectRatio = 1.0,
    this.compact = false,
  });

  final Track track;
  final double borderRadius;

  /// Si `null`, la carte remplit les contraintes de son parent.
  final double? aspectRatio;

  /// Mode vignette compacte (pour les cartes de liste) : marges réduites et tracé proéminent.
  final bool compact;

  @override
  State<TrackMapPreview> createState() => _TrackMapPreviewState();
}

final class _TrackMapPreviewState extends State<TrackMapPreview> {
  CachedIgnTileProvider? _tileProvider;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_tileProvider == null) {
      final scope = AppScope.of(context);
      _tileProvider = CachedIgnTileProvider(
        layer: LayerType.planIgn,
        cacheService: scope.tileCacheService,
        httpClient: scope.httpTileClient,
      );
    }
  }

  MapOptions _buildMapOptions(List<LatLng> points) {
    const interaction = InteractionOptions(flags: InteractiveFlag.none);

    if (points.length >= 2) {
      final bounds = LatLngBounds.fromPoints(points);
      final latSpan = (bounds.north - bounds.south).abs();
      final lngSpan = (bounds.east - bounds.west).abs();
      if (latSpan > 0.00015 || lngSpan > 0.00015) {
        return MapOptions(
          interactionOptions: interaction,
          minZoom: IgnConfig.minZoom,
          maxZoom: IgnConfig.maxZoom,
          initialCameraFit: CameraFit.bounds(
            bounds: bounds,
            padding: EdgeInsets.all(widget.compact ? 6 : 18),
            maxZoom: 16.5,
          ),
        );
      }
      return MapOptions(
        interactionOptions: interaction,
        minZoom: IgnConfig.minZoom,
        maxZoom: IgnConfig.maxZoom,
        initialCenter: points.first,
        initialZoom: 15.5,
      );
    }

    final center = points.isNotEmpty
        ? points.first
        : const LatLng(IgnConfig.defaultLat, IgnConfig.defaultLng);
    return MapOptions(
      interactionOptions: interaction,
      minZoom: IgnConfig.minZoom,
      maxZoom: IgnConfig.maxZoom,
      initialCenter: center,
      initialZoom: points.isNotEmpty ? 15.5 : 13.5,
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final points = widget.track.points
        .map((p) => LatLng(p.lat, p.lng))
        .toList(growable: false);
    final provider = _tileProvider;

    final content = RepaintBoundary(
      child: IgnorePointer(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(widget.borderRadius),
          child: DecoratedBox(
            decoration: BoxDecoration(color: AppColors.iceMistBlue),
            child: Stack(
              children: <Widget>[
                if (provider != null)
                  FlutterMap(
                    options: _buildMapOptions(points),
                    children: <Widget>[
                      TileLayer(
                        tileProvider: provider,
                        maxNativeZoom: 17,
                        panBuffer: 0,
                        tileDisplay: const TileDisplay.fadeIn(
                          duration: Duration(milliseconds: 120),
                        ),
                      ),
                      if (points.length >= 2)
                        PolylineLayer(
                          polylines: <Polyline>[
                            Polyline(
                              points: points,
                              strokeWidth: widget.compact ? 5.6 : 6.8,
                              color: AppColors.pureWhite.withAlpha(235),
                            ),
                            Polyline(
                              points: points,
                              strokeWidth: widget.compact ? 3.4 : 4.2,
                              color: AppColors.electricCobalt,
                            ),
                          ],
                        ),
                      if (points.isNotEmpty)
                        MarkerLayer(
                          markers: <Marker>[
                            if (widget.track.isPoint)
                              Marker(
                                point: points.first,
                                width: 34,
                                height: 32,
                                alignment: Alignment.topCenter,
                                child: const Align(
                                  alignment: Alignment.bottomCenter,
                                  child: SavedPointPin(),
                                ),
                              )
                            else ...<Marker>[
                              Marker(
                                point: points.first,
                                width: widget.compact ? 11 : 14,
                                height: widget.compact ? 11 : 14,
                                child: _TrackDot(
                                  color: AppColors.deepMidnightBlue,
                                ),
                              ),
                              if (points.length >= 2)
                                Marker(
                                  point: points.last,
                                  width: widget.compact ? 11 : 14,
                                  height: widget.compact ? 11 : 14,
                                  child: _TrackDot(
                                    color: AppColors.electricCobalt,
                                  ),
                                ),
                            ],
                          ],
                        ),
                    ],
                  ),
                // Attribution obligatoire IGN Géoplateforme
                Positioned(
                  right: widget.compact ? 5 : 8,
                  bottom: widget.compact ? 5 : 8,
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: widget.compact ? 5 : 7,
                      vertical: widget.compact ? 2 : 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.snowWhite.withAlpha(215),
                      borderRadius: BorderRadius.circular(
                        widget.compact ? 6 : 8,
                      ),
                    ),
                    child: Text(
                      '© IGN',
                      style: TextStyle(
                        fontSize: widget.compact ? 7.5 : 9,
                        fontWeight: FontWeight.w600,
                        color: AppColors.deepMidnightBlue,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final ratio = widget.aspectRatio;
    if (ratio == null) return content;
    return AspectRatio(aspectRatio: ratio, child: content);
  }
}

final class _TrackDot extends StatelessWidget {
  const _TrackDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.pureWhite, width: 2.5),
      ),
    );
  }
}
