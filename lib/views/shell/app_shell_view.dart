import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/views/map/map_view.dart';
import 'package:cime/views/offline/offline_view.dart';
import 'package:cime/views/settings/settings_view.dart';
import 'package:cime/views/tracks/tracks_view.dart';
import 'package:cime/widgets/pill_nav_bar.dart';

/// Shell principal regroupant toutes les pages sous la barre pilule flottante.
/// Garde MapView monté en permanence pour éviter tout rechargement de tuiles.
final class AppShellView extends StatelessWidget {
  const AppShellView({super.key});

  static const Duration _transitionDuration = Duration(milliseconds: 340);
  static const Curve _transitionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  @override
  Widget build(BuildContext context) {
    final nav = AppScope.of(context).navigationController;

    return Scaffold(
      backgroundColor: AppColors.obsidianBlack,
      body: ListenableBuilder(
        listenable: nav,
        builder: (context, _) {
          final activeIndex = nav.currentIndex;
          final dir = nav.direction;

          return Stack(
            children: <Widget>[
              _AnimatedTabSlot(
                isActive: activeIndex == AppTab.map.index,
                direction: dir,
                keepTickersAlive: true,
                duration: _transitionDuration,
                curve: _transitionCurve,
                child: const MapView(),
              ),
              _AnimatedTabSlot(
                isActive: activeIndex == AppTab.tracks.index,
                direction: dir,
                keepTickersAlive: false,
                duration: _transitionDuration,
                curve: _transitionCurve,
                child: const TracksView(),
              ),
              _AnimatedTabSlot(
                isActive: activeIndex == AppTab.offline.index,
                direction: dir,
                keepTickersAlive: false,
                duration: _transitionDuration,
                curve: _transitionCurve,
                child: const OfflineView(),
              ),
              _AnimatedTabSlot(
                isActive: activeIndex == AppTab.settings.index,
                direction: dir,
                keepTickersAlive: false,
                duration: _transitionDuration,
                curve: _transitionCurve,
                child: const SettingsView(),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: PillNavBar(
                  currentTab: nav.currentTab,
                  onSelect: nav.selectTab,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

final class _AnimatedTabSlot extends StatelessWidget {
  const _AnimatedTabSlot({
    required this.isActive,
    required this.direction,
    required this.keepTickersAlive,
    required this.duration,
    required this.curve,
    required this.child,
  });

  final bool isActive;
  final int direction;
  final bool keepTickersAlive;
  final Duration duration;
  final Curve curve;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final inactiveOffset = Offset(-0.03 * direction, 0);

    return IgnorePointer(
      ignoring: !isActive,
      child: TickerMode(
        enabled: isActive || keepTickersAlive,
        child: AnimatedOpacity(
          opacity: isActive ? 1.0 : 0.0,
          duration: duration,
          curve: curve,
          child: AnimatedScale(
            scale: isActive ? 1.0 : 0.975,
            duration: duration,
            curve: curve,
            child: AnimatedSlide(
              offset: isActive ? Offset.zero : inactiveOffset,
              duration: duration,
              curve: curve,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
