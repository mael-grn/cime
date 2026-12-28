// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';
import 'package:cime/models/ski_feature.dart';

/// Index spatial en mémoire (`0.1° × 0.1°`) des pistes et remontées embarquées.
/// Requête viewport < 0,1 ms sans réseau.
final class SkiResortIndex {
  const SkiResortIndex({
    required Map<int, List<SkiPiste>> pistesByCell,
    required Map<int, List<SkiLift>> liftsByCell,
  })  : _pistesByCell = pistesByCell,
        _liftsByCell = liftsByCell;

  static const double cellSizeDeg = 0.1;

  static const SkiResortIndex empty = SkiResortIndex(
    pistesByCell: <int, List<SkiPiste>>{},
    liftsByCell: <int, List<SkiLift>>{},
  );

  final Map<int, List<SkiPiste>> _pistesByCell;
  final Map<int, List<SkiLift>> _liftsByCell;

  bool get isEmpty => _pistesByCell.isEmpty && _liftsByCell.isEmpty;

  static int cellKey(int latIdx, int lonIdx) => (latIdx << 16) ^ (lonIdx & 0xFFFF);

  /// Retourne uniquement les pistes et remontées visibles dans l'emprise.
  SkiResortData queryBounds({
    required double south,
    required double west,
    required double north,
    required double east,
  }) {
    if (isEmpty) return SkiResortData.empty;

    final sIdx = (south / cellSizeDeg).floor();
    final wIdx = (west / cellSizeDeg).floor();
    final nIdx = (north / cellSizeDeg).floor();
    final eIdx = (east / cellSizeDeg).floor();

    final seenPistes = <int>{};
    final pistes = <SkiPiste>[];
    final seenLifts = <int>{};
    final lifts = <SkiLift>[];

    for (var latI = sIdx; latI <= nIdx; latI++) {
      for (var lonI = wIdx; lonI <= eIdx; lonI++) {
        final key = cellKey(latI, lonI);
        final cellPistes = _pistesByCell[key];
        if (cellPistes != null) {
          for (final p in cellPistes) {
            if (seenPistes.add(p.id)) pistes.add(p);
          }
        }
        final cellLifts = _liftsByCell[key];
        if (cellLifts != null) {
          for (final l in cellLifts) {
            if (seenLifts.add(l.id)) lifts.add(l);
          }
        }
      }
    }

    return SkiResortData(pistes: pistes, lifts: lifts);
  }
}

/// Charge une seule fois l'asset hors-ligne `assets/data/ski_resorts.json.gz`
/// (décompression gzip native + décodage delta 1e-6° ≈ 11 cm dans un Isolate).
final class SkiResortService {
  static const String assetPath = 'assets/data/ski_resorts.json.gz';

  static Future<SkiResortIndex>? _sharedLoad;
  static SkiResortIndex? _cachedIndex;

  static SkiResortIndex? get cachedIndex => _cachedIndex;

  Future<SkiResortIndex> loadIndex() {
    final existing = _cachedIndex;
    if (existing != null) return Future<SkiResortIndex>.value(existing);
    return _sharedLoad ??= _loadInternal();
  }

  Future<SkiResortIndex> _loadInternal() async {
    try {
      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final index = await compute(_decodeAndIndexAsset, bytes);
      _cachedIndex = index;
      return index;
    } catch (err) {
      debugPrint('[SkiResortService] Impossible de charger $assetPath: $err');
      _sharedLoad = null;
      return SkiResortIndex.empty;
    }
  }
}

const List<SkiPisteDifficulty> _diffByCode = <SkiPisteDifficulty>[
  SkiPisteDifficulty.novice,
  SkiPisteDifficulty.easy,
  SkiPisteDifficulty.intermediate,
  SkiPisteDifficulty.advanced,
  SkiPisteDifficulty.freeride,
  SkiPisteDifficulty.unknown,
];

const List<SkiLiftType> _liftByCode = <SkiLiftType>[
  SkiLiftType.cableCar,
  SkiLiftType.gondola,
  SkiLiftType.chairLift,
  SkiLiftType.dragLift,
  SkiLiftType.other,
];

const double _minPisteLengthMeters = 150.0;
const double _minAreaPerimeterMeters = 260.0;

double? _validElev(Object? raw) {
  if (raw is! num) return null;
  final v = raw.toDouble();
  return (v >= -500.0 && v <= 9000.0) ? v : null;
}

List<SkiTerrainSample> _parseFreerideSamples(Object? raw) {
  if (raw is! List<Object?> || raw.length < 3) {
    return const <SkiTerrainSample>[];
  }
  final out = <SkiTerrainSample>[];
  final count = raw.length ~/ 3;
  for (var i = 0; i < count; i++) {
    final e = raw[i * 3];
    final s = raw[i * 3 + 1];
    final a = raw[i * 3 + 2];
    if (e is num && s is num && a is num) {
      out.add((
        elevationM: e.toDouble(),
        slopeDeg: s.toDouble(),
        aspectDeg: a.toDouble(),
      ));
    }
  }
  return out;
}

SkiResortIndex _decodeAndIndexAsset(Uint8List gzBytes) {
  final rawBytes = gzip.decode(gzBytes);
  final decoded = jsonDecode(utf8.decode(rawBytes));
  if (decoded is! Map<String, Object?>) return SkiResortIndex.empty;

  final pistesByCell = <int, List<SkiPiste>>{};
  final liftsByCell = <int, List<SkiLift>>{};

  final rawPistes = decoded['p'];
  final rawPisteElevs = decoded['pe'] is List<Object?>
      ? decoded['pe'] as List<Object?>
      : null;
  final rawFreerideMap = decoded['fr'] is Map<String, Object?>
      ? decoded['fr'] as Map<String, Object?>
      : null;
  final rawOpenPistes = <SkiPiste>[];
  final areaPistes = <SkiPiste>[];

  if (rawPistes is List<Object?>) {
    for (var idx = 0; idx < rawPistes.length; idx++) {
      final entry = rawPistes[idx];
      if (entry is! List<Object?> || entry.length < 8) continue;
      final id = entry[0];
      final diffCode = entry[1];
      final name = entry[2];
      final ref = entry[3];
      if (id is! int || diffCode is! int || name is! String || ref is! String) {
        continue;
      }
      final points = _decodeDeltaCoords(entry, 4);
      if (points.length < 2) continue;

      final difficulty = (diffCode >= 0 && diffCode < _diffByCode.length)
          ? _diffByCode[diffCode]
          : SkiPisteDifficulty.unknown;
      if (difficulty == SkiPisteDifficulty.unknown) continue;
      final isClosed = points.length >= 4 &&
          points.first.latitude == points.last.latitude &&
          points.first.longitude == points.last.longitude;

      final elevIdx = idx * 2;
      final startElev =
          rawPisteElevs != null && elevIdx + 1 < rawPisteElevs.length
              ? _validElev(rawPisteElevs[elevIdx])
              : null;
      final endElev =
          rawPisteElevs != null && elevIdx + 1 < rawPisteElevs.length
              ? _validElev(rawPisteElevs[elevIdx + 1])
              : null;
      final frSamples = difficulty == SkiPisteDifficulty.freeride &&
              rawFreerideMap != null
          ? _parseFreerideSamples(rawFreerideMap['$id'])
          : const <SkiTerrainSample>[];

      if (isClosed) {
        final perim = SkiPiste.computeLengthMeters(points);
        if (perim >= _minAreaPerimeterMeters) {
          areaPistes.add(
            SkiPiste(
              id: id,
              name: name,
              difficulty: difficulty,
              points: points,
              ref: ref,
              isArea: true,
              lengthMeters: perim,
              startElevM: startElev,
              endElevM: endElev,
              freerideSamples: frSamples,
            ),
          );
        }
      } else {
        rawOpenPistes.add(
          SkiPiste(
            id: id,
            name: name,
            difficulty: difficulty,
            points: points,
            ref: ref,
            startElevM: startElev,
            endElevM: endElev,
            freerideSamples: frSamples,
          ),
        );
      }
    }
  }

  // 1. Indexe les polygones de surface damée (`area=yes`) significatifs
  for (final a in areaPistes) {
    for (final cell in _touchedCells(a.points)) {
      (pistesByCell[cell] ??= <SkiPiste>[]).add(a);
    }
  }

  // 2. Recolle les tronçons consécutifs d'une même piste et filtre < 150 m.
  final stitchedOpen = _stitchAndFilterOpenPistes(rawOpenPistes);
  for (final p in stitchedOpen) {
    for (final cell in _touchedCells(p.points)) {
      (pistesByCell[cell] ??= <SkiPiste>[]).add(p);
    }
  }

  final rawLifts = decoded['l'];
  final rawLiftElevs = decoded['le'] is List<Object?>
      ? decoded['le'] as List<Object?>
      : null;
  if (rawLifts is List<Object?>) {
    for (var idx = 0; idx < rawLifts.length; idx++) {
      final entry = rawLifts[idx];
      if (entry is! List<Object?> || entry.length < 7) continue;
      final id = entry[0];
      final typeCode = entry[1];
      final name = entry[2];
      if (id is! int || typeCode is! int || name is! String) continue;
      final points = _decodeDeltaCoords(entry, 3);
      if (points.length < 2) continue;

      final type = (typeCode >= 0 && typeCode < _liftByCode.length)
          ? _liftByCode[typeCode]
          : SkiLiftType.other;
      final elevIdx = idx * 2;
      final startElev =
          rawLiftElevs != null && elevIdx + 1 < rawLiftElevs.length
              ? _validElev(rawLiftElevs[elevIdx])
              : null;
      final endElev =
          rawLiftElevs != null && elevIdx + 1 < rawLiftElevs.length
              ? _validElev(rawLiftElevs[elevIdx + 1])
              : null;
      final lift = SkiLift(
        id: id,
        name: name,
        type: type,
        points: points,
        startElevM: startElev,
        endElevM: endElev,
      );
      for (final cell in _touchedCells(points)) {
        (liftsByCell[cell] ??= <SkiLift>[]).add(lift);
      }
    }
  }

  return SkiResortIndex(
    pistesByCell: pistesByCell,
    liftsByCell: liftsByCell,
  );
}

List<SkiPiste> _stitchAndFilterOpenPistes(List<SkiPiste> raw) {
  if (raw.isEmpty) return const <SkiPiste>[];

  int endpointKey(SkiPisteDifficulty d, LatLng pt) {
    final latI = (pt.latitude * 100000.0).round();
    final lonI = (pt.longitude * 100000.0).round();
    return ((d.index & 0x7) << 48) ^ ((latI & 0xFFFFFF) << 24) ^ (lonI & 0xFFFFFF);
  }

  final byEndpoint = <int, List<int>>{};
  for (var i = 0; i < raw.length; i++) {
    final p = raw[i];
    final kStart = endpointKey(p.difficulty, p.points.first);
    final kEnd = endpointKey(p.difficulty, p.points.last);
    (byEndpoint[kStart] ??= <int>[]).add(i);
    if (kEnd != kStart) {
      (byEndpoint[kEnd] ??= <int>[]).add(i);
    }
  }

  final used = List<bool>.filled(raw.length, false);
  final result = <SkiPiste>[];

  for (var i = 0; i < raw.length; i++) {
    if (used[i]) continue;
    used[i] = true;
    final seed = raw[i];
    final chain = List<LatLng>.of(seed.points);
    double? startElev = seed.startElevM;
    double? endElev = seed.endElevM;
    final samples = List<SkiTerrainSample>.of(seed.freerideSamples);

    while (true) {
      final k = endpointKey(seed.difficulty, chain.last);
      final adj = byEndpoint[k];
      if (adj == null || adj.length != 2) break;
      final nextIdx = adj[0] == i && adj[1] != i
          ? adj[1]
          : (used[adj[0]] ? adj[1] : adj[0]);
      if (used[nextIdx]) break;
      used[nextIdx] = true;
      final nextSeg = raw[nextIdx];
      final nextPts = nextSeg.points;
      if (endpointKey(seed.difficulty, nextPts.first) == k) {
        chain.addAll(nextPts.skip(1));
        endElev = nextSeg.endElevM;
      } else {
        chain.addAll(nextPts.reversed.skip(1));
        endElev = nextSeg.startElevM;
      }
      if (nextSeg.freerideSamples.isNotEmpty) {
        samples.addAll(nextSeg.freerideSamples);
      }
    }

    while (true) {
      final k = endpointKey(seed.difficulty, chain.first);
      final adj = byEndpoint[k];
      if (adj == null || adj.length != 2) break;
      final prevIdx = used[adj[0]] ? adj[1] : adj[0];
      if (used[prevIdx]) break;
      used[prevIdx] = true;
      final prevSeg = raw[prevIdx];
      final prevPts = prevSeg.points;
      if (endpointKey(seed.difficulty, prevPts.last) == k) {
        chain.insertAll(0, prevPts.take(prevPts.length - 1));
        startElev = prevSeg.startElevM;
      } else {
        chain.insertAll(0, prevPts.reversed.take(prevPts.length - 1));
        startElev = prevSeg.endElevM;
      }
      if (prevSeg.freerideSamples.isNotEmpty) {
        samples.insertAll(0, prevSeg.freerideSamples);
      }
    }

    final lenM = SkiPiste.computeLengthMeters(chain);
    final candidate = SkiPiste(
      id: seed.id,
      name: seed.name,
      difficulty: seed.difficulty,
      points: chain,
      ref: seed.ref,
      lengthMeters: lenM,
      startElevM: startElev,
      endElevM: endElev,
      freerideSamples: samples,
    );
    if (candidate.meetsMinLength(_minPisteLengthMeters)) {
      result.add(candidate);
    }
  }

  return result;
}

List<LatLng> _decodeDeltaCoords(List<Object?> entry, int startIdx) {
  final pairCount = (entry.length - startIdx) ~/ 2;
  if (pairCount < 2) return const <LatLng>[];
  final points = <LatLng>[];
  var latE6 = 0;
  var lonE6 = 0;
  for (var i = 0; i < pairCount; i++) {
    final dLat = entry[startIdx + i * 2];
    final dLon = entry[startIdx + i * 2 + 1];
    if (dLat is! int || dLon is! int) continue;
    latE6 = i == 0 ? dLat : latE6 + dLat;
    lonE6 = i == 0 ? dLon : lonE6 + dLon;
    points.add(LatLng(latE6 * 1e-6, lonE6 * 1e-6));
  }
  return points;
}

Set<int> _touchedCells(List<LatLng> points) {
  final cells = <int>{};
  for (final pt in points) {
    final latI = (pt.latitude / SkiResortIndex.cellSizeDeg).floor();
    final lonI = (pt.longitude / SkiResortIndex.cellSizeDeg).floor();
    cells.add(SkiResortIndex.cellKey(latI, lonI));
  }
  return cells;
}
