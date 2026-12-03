import 'package:flutter_test/flutter_test.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/services/gps_service.dart';
import 'package:cime/services/gpx_service.dart';

void main() {
  test('flux complet : import GPX puis sélection sur la carte', () async {
    final trackController = TrackController(
      gpxService: const GpxService(),
      gpsService: const GpsService(),
    );
    final mapController = MapStateController();

    const gpx = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1">
  <trk>
    <name>Tour du Buet</name>
    <trkseg>
      <trkpt lat="46.0200" lon="6.8500"><ele>1500</ele></trkpt>
      <trkpt lat="46.0250" lon="6.8550"><ele>2100</ele></trkpt>
    </trkseg>
  </trk>
</gpx>
''';

    final imported = await trackController.importGpxXml(gpx);
    mapController.selectTrack(imported);

    expect(trackController.tracks.first.name, 'Tour du Buet');
    expect(mapController.activeTrack?.id, imported.id);
    expect(mapController.activeTrack?.elevationGainMeters, 600);

    trackController.dispose();
    mapController.dispose();
  });
}
