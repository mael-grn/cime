import 'package:material_ui/material_ui.dart';
import 'package:cime/views/shell/app_shell_view.dart';

/// Routeur centralisé : l'application démarre sur AppShellView (Carte en 1er onglet).
abstract final class AppRouter {
  static Route<void> onGenerateRoute(RouteSettings settings) {
    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => const AppShellView(),
    );
  }
}
