// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:cime/core/theme/app_animations.dart';

/// Anime de façon fluide (fly-to) le déplacement et le zoom de la caméra FlutterMap.
final class MapCameraAnimator {
  MapCameraAnimator({
    required TickerProvider vsync,
    required MapController mapController,
  })  : _vsync = vsync,
        _mapController = mapController;

  static const Curve _curve = AppAnimations.appleCurve;

  final TickerProvider _vsync;
  final MapController _mapController;
  AnimationController? _controller;
  AnimationController? _rotationController;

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

  /// Anime la rotation de la carte vers [targetDegrees] par le chemin le plus court.
  void animateRotationTo(
    double targetDegrees, {
    Duration duration = const Duration(milliseconds: 350),
  }) {
    _rotationController?.stop();
    _rotationController?.dispose();

    final start = _mapController.camera.rotation;
    final shortestDelta = ((targetDegrees - start + 540.0) % 360.0) - 180.0;
    if (shortestDelta.abs() < 0.2) {
      _mapController.rotate(targetDegrees);
      return;
    }

    final rotTween = Tween<double>(begin: start, end: start + shortestDelta);
    final controller = AnimationController(vsync: _vsync, duration: duration);
    final animation = CurvedAnimation(parent: controller, curve: _curve);

    controller.addListener(() {
      _mapController.rotate(rotTween.evaluate(animation));
    });

    controller.addStatusListener((status) {
      if (status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed) {
        if (_rotationController == controller) {
          _rotationController = null;
        }
        controller.dispose();
      }
    });

    _rotationController = controller;
    controller.forward();
  }

  void dispose() {
    _controller?.stop();
    _controller?.dispose();
    _controller = null;
    _rotationController?.stop();
    _rotationController?.dispose();
    _rotationController = null;
  }
}
