import 'package:material_ui/material_ui.dart';
import 'package:cime/core/router/app_routes.dart';
import 'package:cime/views/home/home_view.dart';
import 'package:cime/views/map/map_view.dart';
import 'package:cime/views/offline/offline_view.dart';
import 'package:cime/views/settings/settings_view.dart';
import 'package:cime/views/tracks/tracks_view.dart';

/// Routeur centralisé par routes nommées.
abstract final class AppRouter {
  static Route<void> onGenerateRoute(RouteSettings settings) {
    final Widget page = switch (settings.name) {
      AppRoutes.map => const MapView(),
      AppRoutes.tracks => const TracksView(),
      AppRoutes.offline => const OfflineView(),
      AppRoutes.settings => const SettingsView(),
      _ => const HomeView(),
    };

    return MaterialPageRoute<void>(
      settings: settings,
      builder: (_) => page,
    );
  }
}
