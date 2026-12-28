// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:cime/models/carnet_folder.dart';
import 'package:cime/models/track.dart';

/// Pattern Composite récursif représentant un nœud du SGF du Carnet :
/// - [CarnetTrackLeaf] (Feuille) : une trace, activité ou point individuel
/// - [CarnetFolderComposite] (Composite) : un dossier pouvant contenir d'autres dossiers et feuilles.
sealed class CarnetNode {
  const CarnetNode();

  String get id;
  String get title;
  int get itemCount;
  List<Track> get allTracks;
  Set<String> get allFolderIds;

  /// Construit récursivement l'arbre des nœuds enfants pour un [parentId] donné (`null` = racine).
  static List<CarnetNode> buildChildren({
    required List<CarnetFolder> folders,
    required List<Track> tracks,
    String? parentId,
    Set<String> visited = const <String>{},
  }) {
    final childFolders = folders
        .where((f) => f.parentId == parentId && !visited.contains(f.id))
        .map(
          (f) => CarnetFolderComposite(
            folder: f,
            children: List<CarnetNode>.unmodifiable(
              buildChildren(
                folders: folders,
                tracks: tracks,
                parentId: f.id,
                visited: <String>{...visited, f.id},
              ),
            ),
          ),
        );

    final childLeaves = tracks
        .where((t) => t.folderName == parentId)
        .map(CarnetTrackLeaf.new);

    return <CarnetNode>[...childFolders, ...childLeaves];
  }
}

/// Feuille (Leaf) du pattern Composite : encapsule un [Track].
final class CarnetTrackLeaf extends CarnetNode {
  const CarnetTrackLeaf(this.track);

  final Track track;

  @override
  String get id => track.id;

  @override
  String get title => track.massif.isNotEmpty ? track.massif : track.name;

  @override
  int get itemCount => 1;

  @override
  List<Track> get allTracks => <Track>[track];

  @override
  Set<String> get allFolderIds => const <String>{};
}

/// Composite du pattern Composite : dossier récursif contenant des [CarnetNode].
final class CarnetFolderComposite extends CarnetNode {
  const CarnetFolderComposite({
    required this.folder,
    required this.children,
  });

  final CarnetFolder folder;
  final List<CarnetNode> children;

  @override
  String get id => folder.id;

  @override
  String get title => folder.name;

  @override
  int get itemCount =>
      children.fold<int>(0, (sum, child) => sum + child.itemCount);

  @override
  List<Track> get allTracks => <Track>[
        for (final child in children) ...child.allTracks,
      ];

  @override
  Set<String> get allFolderIds => <String>{
        folder.id,
        for (final child in children) ...child.allFolderIds,
      };
}
