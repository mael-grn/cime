import 'package:flutter/foundation.dart';
import 'package:cime/models/offline_region.dart';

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
  bool _isDownloadMode = false;
  bool _downloadIncludeTomorrow = false;
  OfflineRegion? _activeOfflineRegion;
  bool _isSelectionMode = false;
  VoidCallback? _exitSelectionHandler;
  bool _instantTabSwitch = false;

  AppTab get currentTab => _currentTab;
  int get currentIndex => _currentTab.index;
  int get direction => _direction;
  bool get isMapInteracting => _isMapInteracting;
  bool get isSearchActive => _isSearchActive;
  bool get isDownloadMode => _isDownloadMode;
  bool get downloadIncludeTomorrow => _downloadIncludeTomorrow;
  OfflineRegion? get activeOfflineRegion => _activeOfflineRegion;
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

  void setDownloadMode(bool active, {bool includeTomorrow = false}) {
    if (_isDownloadMode == active &&
        (!active || _downloadIncludeTomorrow == includeTomorrow)) {
      return;
    }
    _isDownloadMode = active;
    if (active) {
      _downloadIncludeTomorrow = includeTomorrow;
    }
    notifyListeners();
  }

  void enterOfflineRegion(OfflineRegion region) {
    _activeOfflineRegion = region;
    _isDownloadMode = false;
    selectTab(AppTab.map);
    notifyListeners();
  }

  void exitOfflineRegion() {
    if (_activeOfflineRegion == null) return;
    _activeOfflineRegion = null;
    notifyListeners();
  }

  void setSelectionMode(bool active) {
    if (_isSelectionMode == active) return;
    _isSelectionMode = active;
    notifyListeners();
  }

  void setExitSelectionHandler(VoidCallback? handler) {
    _exitSelectionHandler = handler;
  }

  void requestExitSelectionMode() {
    _exitSelectionHandler?.call();
  }
}
