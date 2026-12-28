// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/cached_ign_tile_provider.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/track.dart';
import 'package:cime/widgets/specific/map/map_empty_backdrop.dart';
import 'package:cime/widgets/specific/map/saved_point_pin.dart';

/// Aperçu cartographique carré pleine largeur sur fond Plan IGN avec le tracé
/// de l'activité et coins arrondis (100 % offline-first via le cache de tuiles).
final class TrackMapPreview extends StatefulWidget {
  const TrackMapPreview({
    super.key,
    required this.track,
    this.borderRadius = 20.0,
    this.aspectRatio = 1.0,
    this.compact = false,
    this.clipCompact = true,
    this.interactive = false,
  });

  final Track track;
  final double borderRadius;

  /// Si `null`, la carte remplit les contraintes de son parent.
  final double? aspectRatio;

  /// Mode vignette compacte (pour les cartes de liste) : marges réduites et tracé proéminent.
  final bool compact;

  /// Si `false`, laisse le parent gérer le découpage (ex. morphing de sélection).
  final bool clipCompact;

  /// Autorise le déplacement et le zoom directement dans l'aperçu.
  final bool interactive;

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
    final interaction = InteractionOptions(
      flags: widget.interactive
          ? (InteractiveFlag.all & ~InteractiveFlag.rotate)
          : InteractiveFlag.none,
    );

    if (points.length >= 2) {
      final bounds = LatLngBounds.fromPoints(points);
      final latSpan = (bounds.north - bounds.south).abs();
      final lngSpan = (bounds.east - bounds.west).abs();
      if (latSpan > 0.00015 || lngSpan > 0.00015) {
        return MapOptions(
          backgroundColor: Colors.transparent,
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
        backgroundColor: Colors.transparent,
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
      backgroundColor: Colors.transparent,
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

    final mapBody = DecoratedBox(
      decoration: BoxDecoration(color: AppColors.iceMistBlue),
      child: Stack(
        children: <Widget>[
                if (provider != null)
                  FlutterMap(
                    options: _buildMapOptions(points),
                    children: <Widget>[
                      const MapEmptyBackdrop(),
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
                              strokeWidth: widget.compact ? 6.2 : 7.4,
                              color: AppColors.pureWhite.withAlpha(235),
                            ),
                            Polyline(
                              points: points,
                              strokeWidth: widget.compact ? 4.4 : 5.4,
                              color: widget.track.isActivity
                                  ? AppColors.deepMidnightBlue
                                  : AppColors.electricCobalt,
                            ),
                            Polyline(
                              points: points,
                              strokeWidth: widget.compact ? 1.6 : 2.0,
                              color: AppColors.pureWhite.withAlpha(235),
                              pattern: StrokePattern.dashed(
                                segments: const <double>[5.0, 6.0],
                              ),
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
                if (!widget.compact)
                  Positioned(
                    right: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.snowWhite.withAlpha(215),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '© IGN',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                          color: AppColors.inkBlack,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );

    final inner = RepaintBoundary(child: mapBody);
    final clipped = widget.compact
        ? (widget.clipCompact
            ? ClipPath(
                clipBehavior: Clip.antiAliasWithSaveLayer,
                clipper: const _M3ExpressiveMapClipper(),
                child: inner,
              )
            : inner)
        : ClipRRect(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            clipBehavior: Clip.antiAliasWithSaveLayer,
            child: inner,
          );

    final content = widget.interactive ? clipped : IgnorePointer(child: clipped);

    final ratio = widget.aspectRatio;
    if (ratio == null) return content;
    return AspectRatio(aspectRatio: ratio, child: content);
  }
}

/// Silhouette organique Material 3 Expressive (cookie/trèfle doux) pour les
/// aperçus cartographiques IGN de la liste du Carnet.
final class _M3ExpressiveMapClipper extends CustomClipper<Path> {
  const _M3ExpressiveMapClipper();

  @override
  Path getClip(Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final baseR = size.shortestSide * 0.5;
    const int samples = 96;
    final path = Path();

    for (int i = 0; i <= samples; i++) {
      final theta = (i / samples) * math.pi * 2;
      // Forme cookie/nuage M3 Expressive pure (rayon max 0.995 : jamais coupée par le cadre)
      final r = baseR * (0.905 + 0.09 * math.cos(8.0 * theta));
      final x = center.dx + r * math.cos(theta);
      final y = center.dy + r * math.sin(theta);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(_M3ExpressiveMapClipper oldClipper) => true;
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
