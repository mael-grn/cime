// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart';

/// Onglets principaux de la barre de navigation pilule (Carte en premier).
enum AppTab {
  map(label: 'Carte'),
  tracks(label: 'Bibliothèque'),
  settings(label: 'Réglages');

  const AppTab({required this.label});

  final String label;
}

/// Contrôleur de l'onglet actif, de la direction de transition et des états UI carte.
final class NavigationController extends ChangeNotifier {
  AppTab _currentTab = AppTab.map;
  int _direction = 1;
  bool _isMapInteracting = false;
  bool _isSearchActive = false;
  bool _isSelectionMode = false;
  bool _instantTabSwitch = false;

  AppTab get currentTab => _currentTab;
  int get currentIndex => _currentTab.index;
  int get direction => _direction;
  bool get isMapInteracting => _isMapInteracting;
  bool get isSearchActive => _isSearchActive;
  bool get isSelectionMode => _isSelectionMode;
  bool get instantTabSwitch => _instantTabSwitch;

  void selectTab(AppTab tab, {bool instant = false}) {
    if (_currentTab == tab) return;
    _direction = tab.index > _currentTab.index ? 1 : -1;
    _currentTab = tab;
    _instantTabSwitch = instant;
    if (tab != AppTab.map) {
      _isMapInteracting = false;
      _isSearchActive = false;
    }
    if (tab != AppTab.tracks) {
      _isSelectionMode = false;
    }
    notifyListeners();
  }

  void setMapInteracting(bool interacting) {
    if (_isMapInteracting == interacting) return;
    _isMapInteracting = interacting;
    notifyListeners();
  }

  void setSearchActive(bool active) {
    if (_isSearchActive == active) return;
    _isSearchActive = active;
    notifyListeners();
  }

  void setSelectionMode(bool active) {
    if (_isSelectionMode == active) return;
    _isSelectionMode = active;
    notifyListeners();
  }
}
