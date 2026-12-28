// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Dossier immuable du SGF du Carnet (descendance simple via [parentId]).
final class CarnetFolder {
  const CarnetFolder({
    required this.id,
    required this.name,
    this.parentId,
  });

  final String id;
  final String name;
  final String? parentId;

  CarnetFolder copyWith({
    String? name,
    String? parentId,
    bool clearParent = false,
  }) {
    return CarnetFolder(
      id: id,
      name: name ?? this.name,
      parentId: clearParent ? null : (parentId ?? this.parentId),
    );
  }
}
