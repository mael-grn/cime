import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/views/map/map_view.dart';
import 'package:cime/views/offline/offline_view.dart';
import 'package:cime/views/settings/settings_view.dart';
import 'package:cime/views/splash/cime_splash_overlay.dart';
import 'package:cime/views/tracks/tracks_view.dart';
import 'package:cime/widgets/pill_nav_bar.dart';

/// Shell principal regroupant toutes les pages sous la barre pilule flottante.
/// Garde toutes les vues montées en mémoire pour préserver 100 % du contexte
/// (carte, recherche, scroll, formulaires) entre chaque changement d'onglet.
final class AppShellView extends StatefulWidget {
  const AppShellView({super.key});

  @override
  State<AppShellView> createState() => _AppShellViewState();
}

final class _AppShellViewState extends State<AppShellView> {
  static const Duration _transitionDuration = Duration(milliseconds: 300);
  static const Curve _transitionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  final PageStorageBucket _bucket = PageStorageBucket();
  bool _showSplash = true;

  // Instances conservées à l'identique pour garantir la persistance du State.
  static const List<Widget> _pages = <Widget>[
    MapView(key: ValueKey<AppTab>(AppTab.map)),
    TracksView(key: ValueKey<AppTab>(AppTab.tracks)),
    OfflineView(key: ValueKey<AppTab>(AppTab.offline)),
    SettingsView(key: ValueKey<AppTab>(AppTab.settings)),
  ];

  @override
  Widget build(BuildContext context) {
    final nav = AppScope.of(context).navigationController;

    return Scaffold(
      backgroundColor: AppColors.obsidianBlack,
      body: PageStorage(
        bucket: _bucket,
        child: ListenableBuilder(
          listenable: nav,
          builder: (context, _) {
            final activeIndex = nav.currentIndex;
            final dir = nav.direction;

            return Stack(
              children: <Widget>[
                for (var i = 0; i < _pages.length; i++)
                  _AnimatedTabSlot(
                    isActive: activeIndex == i,
                    direction: dir,
                    duration: _transitionDuration,
                    curve: _transitionCurve,
                    child: _pages[i],
                  ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: IgnorePointer(
                    ignoring: nav.isSearchActive,
                    child: AnimatedOpacity(
                      opacity: nav.isSearchActive ? 0.0 : 1.0,
                      duration: _transitionDuration,
                      curve: _transitionCurve,
                      child: AnimatedSlide(
                        offset: nav.isSearchActive
                            ? const Offset(0, 0.35)
                            : Offset.zero,
                        duration: _transitionDuration,
                        curve: _transitionCurve,
                        child: PillNavBar(
                          currentTab: nav.currentTab,
                          isCompact: nav.currentTab == AppTab.map &&
                              nav.isMapInteracting,
                          onSelect: nav.selectTab,
                        ),
                      ),
                    ),
                  ),
                ),
                if (_showSplash)
                  Positioned.fill(
                    child: CimeSplashOverlay(
                      onFinished: () {
                        if (mounted) {
                          setState(() => _showSplash = false);
                        }
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

final class _AnimatedTabSlot extends StatelessWidget {
  const _AnimatedTabSlot({
    required this.isActive,
    required this.direction,
    required this.duration,
    required this.curve,
    required this.child,
  });

  final bool isActive;
  final int direction;
  final Duration duration;
  final Curve curve;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final inactiveOffset = Offset(-0.025 * direction, 0);

    return IgnorePointer(
      ignoring: !isActive,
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
    );
  }
}
