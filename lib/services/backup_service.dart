// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/track.dart';
import 'package:cime/models/waypoint.dart';

/// Données restaurées depuis un fichier de sauvegarde Cime.
final class CimeBackupData {
  const CimeBackupData({
    required this.tracks,
    this.isDarkMode,
    this.themeMode,
    this.accuracyMode,
  });

  final List<Track> tracks;
  final bool? isDarkMode;
  final ThemeMode? themeMode;
  final GpsAccuracyMode? accuracyMode;
}

/// Service d'export et d'import de sauvegarde complète (traces, activités, réglages)
/// au format JSON portable.
final class BackupService {
  const BackupService();

  static const int _schemaVersion = 1;

  String encodeBackup({
    required List<Track> tracks,
    required bool isDarkMode,
    ThemeMode themeMode = ThemeMode.system,
    required GpsAccuracyMode accuracyMode,
  }) {
    final payload = <String, Object?>{
      'app': 'cime',
      'version': _schemaVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'settings': <String, Object?>{
        'isDarkMode': isDarkMode,
        'themeMode': themeMode.name,
        'accuracyMode': accuracyMode.name,
      },
      'tracks': tracks.map(_trackToMap).toList(growable: false),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  CimeBackupData decodeBackup(String jsonContent) {
    final decoded = jsonDecode(jsonContent);
    if (decoded is! Map<Object?, Object?>) {
      throw const FormatException('Format de sauvegarde invalide.');
    }
    final rawTracks = decoded['tracks'];
    if (rawTracks is! List<Object?>) {
      throw const FormatException('Liste des traces manquante.');
    }

    final tracks = <Track>[];
    for (final item in rawTracks) {
      final track = _tryTrackFromMap(item);
      if (track != null) tracks.add(track);
    }

    bool? isDarkMode;
    ThemeMode? themeMode;
    GpsAccuracyMode? accuracyMode;
    final rawSettings = decoded['settings'];
    if (rawSettings is Map<Object?, Object?>) {
      final dark = rawSettings['isDarkMode'];
      if (dark is bool) isDarkMode = dark;
      final themeName = rawSettings['themeMode'];
      if (themeName is String) {
        for (final mode in ThemeMode.values) {
          if (mode.name == themeName) {
            themeMode = mode;
            break;
          }
        }
      }
      final modeName = rawSettings['accuracyMode'];
      if (modeName is String) {
        for (final mode in GpsAccuracyMode.values) {
          if (mode.name == modeName) {
            accuracyMode = mode;
            break;
          }
        }
      }
    }

    return CimeBackupData(
      tracks: tracks,
      isDarkMode: isDarkMode,
      themeMode: themeMode,
      accuracyMode: accuracyMode,
    );
  }

  Map<String, Object?> _trackToMap(Track t) {
    return <String, Object?>{
      'id': t.id,
      'name': t.name,
      'massif': t.massif,
      'createdAt': t.createdAt.toIso8601String(),
      'distanceMeters': t.distanceMeters,
      'elevationGainMeters': t.elevationGainMeters,
      'elevationLossMeters': t.elevationLossMeters,
      'isActivity': t.isActivity,
      'isPoint': t.isPoint,
      'durationMs': t.duration?.inMilliseconds,
      'maxSpeedKmh': t.maxSpeedKmh,
      'points': t.points
          .map(
            (p) => <String, Object?>{
              'lat': p.lat,
              'lng': p.lng,
              'ele': p.elevationM,
              'ts': p.timestamp?.toIso8601String(),
            },
          )
          .toList(growable: false),
      'waypoints': t.waypoints
          .map(
            (w) => <String, Object?>{
              'id': w.id,
              'name': w.name,
              'lat': w.lat,
              'lng': w.lng,
              'ele': w.elevationM,
              'note': w.note,
            },
          )
          .toList(growable: false),
    };
  }

  Track? _tryTrackFromMap(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;
    final id = raw['id'];
    final name = raw['name'];
    if (id is! String || name is! String) return null;

    final massif = raw['massif'] is String ? raw['massif'] as String : 'Alpes';
    final createdRaw = raw['createdAt'];
    final createdAt = createdRaw is String
        ? (DateTime.tryParse(createdRaw) ?? DateTime.now())
        : DateTime.now();

    final points = <ElevationPoint>[];
    final rawPoints = raw['points'];
    if (rawPoints is List<Object?>) {
      for (final p in rawPoints) {
        if (p is Map<Object?, Object?> && p['lat'] is num && p['lng'] is num) {
          final tsRaw = p['ts'];
          points.add(
            ElevationPoint(
              lat: (p['lat'] as num).toDouble(),
              lng: (p['lng'] as num).toDouble(),
              elevationM: p['ele'] is num ? (p['ele'] as num).toDouble() : null,
              timestamp: tsRaw is String ? DateTime.tryParse(tsRaw) : null,
            ),
          );
        }
      }
    }

    final waypoints = <Waypoint>[];
    final rawWpts = raw['waypoints'];
    if (rawWpts is List<Object?>) {
      for (final w in rawWpts) {
        if (w is Map<Object?, Object?> &&
            w['id'] is String &&
            w['name'] is String &&
            w['lat'] is num &&
            w['lng'] is num) {
          waypoints.add(
            Waypoint(
              id: w['id'] as String,
              name: w['name'] as String,
              lat: (w['lat'] as num).toDouble(),
              lng: (w['lng'] as num).toDouble(),
              elevationM: w['ele'] is num ? (w['ele'] as num).toDouble() : null,
              note: w['note'] is String ? w['note'] as String : null,
            ),
          );
        }
      }
    }

    final durationMs = raw['durationMs'];
    return Track(
      id: id,
      name: name,
      massif: massif,
      createdAt: createdAt,
      distanceMeters: raw['distanceMeters'] is num
          ? (raw['distanceMeters'] as num).toDouble()
          : 0.0,
      elevationGainMeters: raw['elevationGainMeters'] is num
          ? (raw['elevationGainMeters'] as num).toDouble()
          : 0.0,
      elevationLossMeters: raw['elevationLossMeters'] is num
          ? (raw['elevationLossMeters'] as num).toDouble()
          : 0.0,
      isActivity: raw['isActivity'] is bool ? raw['isActivity'] as bool : false,
      isPoint: raw['isPoint'] is bool ? raw['isPoint'] as bool : false,
      duration:
          durationMs is num ? Duration(milliseconds: durationMs.toInt()) : null,
      maxSpeedKmh: raw['maxSpeedKmh'] is num
          ? (raw['maxSpeedKmh'] as num).toDouble()
          : null,
      points: points,
      waypoints: waypoints,
    );
  }
}
