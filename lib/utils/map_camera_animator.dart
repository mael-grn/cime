import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Anime de façon fluide (fly-to) le déplacement et le zoom de la caméra FlutterMap.
final class MapCameraAnimator {
  MapCameraAnimator({
    required TickerProvider vsync,
    required MapController mapController,
  })  : _vsync = vsync,
        _mapController = mapController;

  static const Curve _curve = Cubic(0.22, 1.0, 0.36, 1.0);

  final TickerProvider _vsync;
  final MapController _mapController;
  AnimationController? _controller;

  void animateTo(
    LatLng target, {
    double? zoom,
    Duration duration = const Duration(milliseconds: 650),
  }) {
    _controller?.stop();
    _controller?.dispose();

    final camera = _mapController.camera;
    final latTween = Tween<double>(
      begin: camera.center.latitude,
      end: target.latitude,
    );
    final lngTween = Tween<double>(
      begin: camera.center.longitude,
      end: target.longitude,
    );
    final zoomTween = Tween<double>(
      begin: camera.zoom,
      end: zoom ?? camera.zoom,
    );

    final controller = AnimationController(vsync: _vsync, duration: duration);
    final animation = CurvedAnimation(parent: controller, curve: _curve);

    controller.addListener(() {
      _mapController.move(
        LatLng(latTween.evaluate(animation), lngTween.evaluate(animation)),
        zoomTween.evaluate(animation),
      );
    });

    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        if (_controller == controller) {
          _controller = null;
        }
        controller.dispose();
      }
    });

    _controller = controller;
    controller.forward();
  }

  void dispose() {
    _controller?.stop();
    _controller?.dispose();
    _controller = null;
  }
}
