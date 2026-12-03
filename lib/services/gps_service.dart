import 'package:geolocator/geolocator.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/models/elevation_point.dart';

/// Service GPS optimisé batterie avec filtrage de distance configurable.
final class GpsService {
  const GpsService();

  Future<void> ensurePermission() async {
    final enabled = await Geolocator.isLocationServiceEnabled();
    if (!enabled) {
      throw const GpsPermissionException('Service GPS désactivé');
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const GpsPermissionException('Permission GPS refusée');
    }
  }

  Future<ElevationPoint> getCurrentPoint() async {
    await ensurePermission();
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
    return _toElevationPoint(position);
  }

  Stream<ElevationPoint> watchPosition(GpsAccuracyMode mode) {
    final accuracy = switch (mode) {
      GpsAccuracyMode.eco => LocationAccuracy.medium,
      GpsAccuracyMode.balanced => LocationAccuracy.high,
      GpsAccuracyMode.high => LocationAccuracy.best,
    };
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: accuracy,
        distanceFilter: mode.distanceFilterMeters,
      ),
    ).map(_toElevationPoint);
  }

  ElevationPoint _toElevationPoint(Position position) {
    return ElevationPoint(
      lat: position.latitude,
      lng: position.longitude,
      elevationM: position.altitude,
      timestamp: position.timestamp,
    );
  }
}
