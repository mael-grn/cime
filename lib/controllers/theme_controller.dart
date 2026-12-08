import 'package:material_ui/material_ui.dart';

/// Contrôleur du thème clair / sombre de l'application.
final class ThemeController extends ChangeNotifier {
  bool _isDarkMode = false;

  bool get isDarkMode => _isDarkMode;
  ThemeMode get themeMode => _isDarkMode ? ThemeMode.dark : ThemeMode.light;

  void setDarkMode(bool value) {
    if (_isDarkMode == value) return;
    _isDarkMode = value;
    notifyListeners();
  }

  void toggle() => setDarkMode(!_isDarkMode);
}
