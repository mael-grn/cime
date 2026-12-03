/// Zone cartographique pré-téléchargée pour usage hors-ligne.
final class OfflineRegion {
  const OfflineRegion({
    required this.id,
    required this.name,
    required this.minLat,
    required this.maxLat,
    required this.minLng,
    required this.maxLng,
    required this.minZoom,
    required this.maxZoom,
    required this.tileCount,
    required this.sizeBytes,
    required this.createdAt,
  });

  final String id;
  final String name;
  final double minLat;
  final double maxLat;
  final double minLng;
  final double maxLng;
  final int minZoom;
  final int maxZoom;
  final int tileCount;
  final int sizeBytes;
  final DateTime createdAt;

  factory OfflineRegion.fromMap(Map<String, Object?> map) {
    return OfflineRegion(
      id: map['id'] as String,
      name: map['name'] as String,
      minLat: (map['min_lat'] as num).toDouble(),
      maxLat: (map['max_lat'] as num).toDouble(),
      minLng: (map['min_lng'] as num).toDouble(),
      maxLng: (map['max_lng'] as num).toDouble(),
      minZoom: (map['min_zoom'] as num).toInt(),
      maxZoom: (map['max_zoom'] as num).toInt(),
      tileCount: (map['tile_count'] as num).toInt(),
      sizeBytes: (map['size_bytes'] as num).toInt(),
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'name': name,
        'min_lat': minLat,
        'max_lat': maxLat,
        'min_lng': minLng,
        'max_lng': maxLng,
        'min_zoom': minZoom,
        'max_zoom': maxZoom,
        'tile_count': tileCount,
        'size_bytes': sizeBytes,
        'created_at': createdAt.toIso8601String(),
      };
}
