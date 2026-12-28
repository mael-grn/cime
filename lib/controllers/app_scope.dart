// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/widgets.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/controllers/offline_controller.dart';
import 'package:cime/controllers/settings_controller.dart';
import 'package:cime/controllers/snow_controller.dart';
import 'package:cime/controllers/theme_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/services/compass_service.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/gps_service.dart';
import 'package:cime/services/storage_manager_service.dart';
import 'package:cime/services/tile_cache_service.dart';

/// Conteneur léger d'injection de dépendances (zéro package tiers).
final class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.navigationController,
    required this.mapController,
    required this.trackController,
    required this.offlineController,
    required this.snowController,
    required this.themeController,
    required this.settingsController,
    required this.tileCacheService,
    required this.storageManagerService,
    required this.demTileService,
    required this.httpTileClient,
    required this.gpsService,
    required this.compassService,
    required super.child,
  });

  final NavigationController navigationController;
  final MapStateController mapController;
  final TrackController trackController;
  final OfflineController offlineController;
  final SnowController snowController;
  final ThemeController themeController;
  final SettingsController settingsController;
  final TileCacheService tileCacheService;
  final StorageManagerService storageManagerService;
  final DemTileService demTileService;
  final HttpTileClient httpTileClient;
  final GpsService gpsService;
  final CompassService compassService;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    if (scope == null) {
      throw StateError('AppScope introuvable dans le BuildContext.');
    }
    return scope;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => false;
}
