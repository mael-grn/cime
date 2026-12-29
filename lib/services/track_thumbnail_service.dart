// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:io';
import 'dart:typed_data';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/tile_cache_service.dart';
import 'package:cime/services/track_thumbnail_renderer.dart';

/// Génère et met en cache localement (RAM + fichier PNG `<appDir>/track_thumbnails/`)
/// une miniature statique 256×256 (fond Plan IGN + tracé ou point) par élément.
/// Élimine tout `FlutterMap` des listes et des épingles : zéro rechargement, zéro
/// appel réseau après génération, 100 % hors-ligne.
final class TrackThumbnailService {
  TrackThumbnailService._();

  static final TrackThumbnailService instance = TrackThumbnailService._();

  static const String _fileVersionSuffix = '_v3.png';

  final Map<String, Uint8List> _memCache = <String, Uint8List>{};
  final Map<String, Future<Uint8List?>> _inFlight =
      <String, Future<Uint8List?>>{};
  Directory? _dir;

  /// Lecture synchrone L1 RAM (0 ms, évite tout flash lors des rebuilds).
  Uint8List? getMemory(String trackId) => _memCache[trackId];

  Future<Directory> _thumbDir() async {
    final existing = _dir;
    if (existing != null) return existing;
    final appDir = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(appDir.path, 'track_thumbnails'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    } else {
      await _purgeLegacyThumbnails(dir);
    }
    _dir = dir;
    return dir;
  }

  /// Supprime les anciennes miniatures (`_v2.png`, etc.) qui ont pu être
  /// corrompues avant le correctif de cycle de vie des textures GPU.
  Future<void> _purgeLegacyThumbnails(Directory dir) async {
    try {
      await for (final entity in dir.list()) {
        if (entity is File && !entity.path.endsWith(_fileVersionSuffix)) {
          await entity.delete();
        }
      }
    } catch (_) {}
  }

  Future<File> _fileFor(String trackId) async {
    final dir = await _thumbDir();
    final safeId = trackId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return File(p.join(dir.path, '$safeId$_fileVersionSuffix'));
  }

  /// Retourne la miniature depuis la RAM, puis le disque, sinon la génère une fois.
  Future<Uint8List?> getOrGenerate({
    required Track track,
    required TileCacheService cacheService,
    required HttpTileClient httpClient,
  }) {
    final mem = _memCache[track.id];
    if (mem != null) return Future<Uint8List?>.value(mem);

    final running = _inFlight[track.id];
    if (running != null) return running;

    final future = _loadOrBuild(
      track: track,
      cacheService: cacheService,
      httpClient: httpClient,
    );
    _inFlight[track.id] = future;
    return future.whenComplete(() => _inFlight.remove(track.id));
  }

  Future<void> delete(String trackId) async {
    _memCache.remove(trackId);
    try {
      final file = await _fileFor(trackId);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  Future<void> clearAll() async {
    _memCache.clear();
    try {
      final dir = await _thumbDir();
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is File) {
            await entity.delete();
          }
        }
      }
    } catch (_) {}
  }

  Future<int> totalSizeBytes() async {
    try {
      final dir = await _thumbDir();
      if (!await dir.exists()) return 0;
      var total = 0;
      await for (final entity in dir.list()) {
        if (entity is File) {
          total += await entity.length();
        }
      }
      return total;
    } catch (_) {
      return 0;
    }
  }

  Future<Uint8List?> _loadOrBuild({
    required Track track,
    required TileCacheService cacheService,
    required HttpTileClient httpClient,
  }) async {
    try {
      final file = await _fileFor(track.id);
      if (await file.exists()) {
        final diskBytes = await file.readAsBytes();
        if (diskBytes.isNotEmpty) {
          _memCache[track.id] = diskBytes;
          return diskBytes;
        }
      }
    } catch (_) {}

    final rendered = await TrackThumbnailRenderer.render(
      track: track,
      cacheService: cacheService,
      httpClient: httpClient,
    );
    if (rendered == null) return null;

    if (rendered.isComplete) {
      _memCache[track.id] = rendered.bytes;
      try {
        final file = await _fileFor(track.id);
        await file.writeAsBytes(rendered.bytes, flush: false);
      } catch (_) {}
    }
    return rendered.bytes;
  }
}
