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

/// Contrôleur de l'onglet actif et de la direction de transition.
final class NavigationController extends ChangeNotifier {
  AppTab _currentTab = AppTab.map;
  int _direction = 1;

  AppTab get currentTab => _currentTab;
  int get currentIndex => _currentTab.index;
  int get direction => _direction;

  void selectTab(AppTab tab) {
    if (_currentTab == tab) return;
    _direction = tab.index > _currentTab.index ? 1 : -1;
    _currentTab = tab;
    notifyListeners();
  }
}
