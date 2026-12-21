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
