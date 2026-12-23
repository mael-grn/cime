import 'package:cime/models/grid_sector.dart';

/// Sortie hors-ligne préparée pour un élément de la Bibliothèque (point, tracé,
/// activité ou station). Expire et se supprime automatiquement le sur-lendemain
/// de [outingDate].
final class OfflineOuting {
  const OfflineOuting({
    required this.id,
    required this.trackId,
    required this.trackName,
    required this.outingDate,
    required this.expiresAt,
    required this.sectors,
    this.regionId,
    this.isDownloading = false,
    this.isPaused = false,
    this.progress = 1.0,
    this.statusText = '',
  });

  final String id;
  final String trackId;
  final String trackName;

  /// Date locale de la sortie (minuit local).
  final DateTime outingDate;

  /// Date limite d'auto-suppression : sur-lendemain de [outingDate] à 00:00.
  final DateTime expiresAt;
  final List<GridSector> sectors;
  final String? regionId;
  final bool isDownloading;
  final bool isPaused;
  final double progress;
  final String statusText;

  bool get isExpired =>
      (!isDownloading || isPaused) && DateTime.now().isAfter(expiresAt);

  OfflineOuting copyWith({
    String? regionId,
    bool? isDownloading,
    bool? isPaused,
    double? progress,
    String? statusText,
  }) {
    return OfflineOuting(
      id: id,
      trackId: trackId,
      trackName: trackName,
      outingDate: outingDate,
      expiresAt: expiresAt,
      sectors: sectors,
      regionId: regionId ?? this.regionId,
      isDownloading: isDownloading ?? this.isDownloading,
      isPaused: isPaused ?? this.isPaused,
      progress: progress ?? this.progress,
      statusText: statusText ?? this.statusText,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'id': id,
        'trackId': trackId,
        'trackName': trackName,
        'outingDate': outingDate.toIso8601String(),
        'expiresAt': expiresAt.toIso8601String(),
        'regionId': regionId,
        'isPaused': isPaused,
        'progress': progress,
        'sectors': <Map<String, int>>[
          for (final s in sectors)
            <String, int>{'x': s.x, 'y': s.y, 'z': s.zoom},
        ],
      };

  static OfflineOuting? tryFromJson(Object? raw) {
    if (raw is! Map<Object?, Object?>) return null;
    final id = raw['id'] as String?;
    final trackId = raw['trackId'] as String?;
    final trackName = raw['trackName'] as String?;
    final outingStr = raw['outingDate'] as String?;
    final expiresStr = raw['expiresAt'] as String?;
    if (id == null ||
        trackId == null ||
        trackName == null ||
        outingStr == null ||
        expiresStr == null) {
      return null;
    }
    final outingDate = DateTime.tryParse(outingStr);
    final expiresAt = DateTime.tryParse(expiresStr);
    if (outingDate == null || expiresAt == null) return null;

    final rawSectors = raw['sectors'];
    final sectors = <GridSector>[];
    if (rawSectors is List<Object?>) {
      for (final item in rawSectors) {
        if (item is Map<Object?, Object?>) {
          final x = item['x'];
          final y = item['y'];
          final z = item['z'];
          if (x is int && y is int) {
            sectors.add(
              GridSector(
                x: x,
                y: y,
                zoom: z is int ? z : GridSector.defaultZoom,
              ),
            );
          }
        }
      }
    }

    final isPaused = raw['isPaused'] == true;
    final progressRaw = raw['progress'];
    final progress = progressRaw is num
        ? progressRaw.toDouble().clamp(0.0, 1.0)
        : (isPaused ? 0.0 : 1.0);

    return OfflineOuting(
      id: id,
      trackId: trackId,
      trackName: trackName,
      outingDate: outingDate,
      expiresAt: expiresAt,
      sectors: sectors,
      regionId: raw['regionId'] as String?,
      isDownloading: isPaused,
      isPaused: isPaused,
      progress: progress,
      statusText: isPaused ? 'En pause' : '',
    );
  }
}
