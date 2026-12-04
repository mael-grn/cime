import 'package:flutter/foundation.dart';

/// Onglets principaux de la barre de navigation pilule (Carte en premier).
enum AppTab {
  map(label: 'Carte'),
  tracks(label: 'Traces'),
  offline(label: 'Offline'),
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

  AppTab get currentTab => _currentTab;
  int get currentIndex => _currentTab.index;
  int get direction => _direction;
  bool get isMapInteracting => _isMapInteracting;
  bool get isSearchActive => _isSearchActive;

  void selectTab(AppTab tab) {
    if (_currentTab == tab) return;
    _direction = tab.index > _currentTab.index ? 1 : -1;
    _currentTab = tab;
    if (tab != AppTab.map) {
      _isMapInteracting = false;
      _isSearchActive = false;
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
}
