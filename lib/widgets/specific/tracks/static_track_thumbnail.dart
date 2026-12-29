// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/track_thumbnail_service.dart';

/// Affiche la miniature PNG statique d'un élément (point ou tracé) depuis le
/// cache local (RAM -> fichier disque -> génération unique).
/// Ne recharge jamais lors d'un tap, maintien, sélection ou scroll.
final class StaticTrackThumbnail extends StatefulWidget {
  const StaticTrackThumbnail({
    super.key,
    required this.track,
  });

  final Track track;

  @override
  State<StaticTrackThumbnail> createState() => _StaticTrackThumbnailState();
}

final class _StaticTrackThumbnailState extends State<StaticTrackThumbnail> {
  Uint8List? _bytes;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _bytes = TrackThumbnailService.instance.getMemory(widget.track.id);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bytes == null && !_loaded) {
      _loaded = true;
      _load();
    }
  }

  @override
  void didUpdateWidget(covariant StaticTrackThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) {
      _bytes = TrackThumbnailService.instance.getMemory(widget.track.id);
      _loaded = false;
      if (_bytes == null) {
        _loaded = true;
        _load();
      }
    }
  }

  Future<void> _load() async {
    final requestedId = widget.track.id;
    final scope = AppScope.of(context);
    final bytes = await TrackThumbnailService.instance.getOrGenerate(
      track: widget.track,
      cacheService: scope.tileCacheService,
      httpClient: scope.httpTileClient,
    );
    if (mounted && bytes != null && widget.track.id == requestedId) {
      setState(() => _bytes = bytes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return ColoredBox(
        color: isDark
            ? AppColors.pureWhite.withAlpha(0x12)
            : AppColors.inkBlack.withAlpha(0x0A),
      );
    }
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
    );
  }
}
