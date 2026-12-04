import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/views/map/map_view.dart';
import 'package:cime/views/offline/offline_view.dart';
import 'package:cime/views/settings/settings_view.dart';
import 'package:cime/views/tracks/tracks_view.dart';
import 'package:cime/widgets/pill_nav_bar.dart';

/// Shell principal avec glissé directionnel cohérent selon la position de chaque onglet.
/// Garde toutes les vues montées en mémoire pour préserver 100 % du contexte.
final class AppShellView extends StatefulWidget {
  const AppShellView({super.key});

  @override
  State<AppShellView> createState() => _AppShellViewState();
}

final class _AppShellViewState extends State<AppShellView> {
  static const Duration _transitionDuration = Duration(milliseconds: 360);
  static const Curve _transitionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  final PageStorageBucket _bucket = PageStorageBucket();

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
      backgroundColor: AppColors.snowWhite,
      body: PageStorage(
        bucket: _bucket,
        child: ListenableBuilder(
          listenable: nav,
          builder: (context, _) {
            final activeIndex = nav.currentIndex;
            final isLightPage = nav.currentTab != AppTab.map;

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness:
                    isLightPage ? Brightness.dark : Brightness.dark,
              ),
              child: Stack(
                children: <Widget>[
                  for (var i = 0; i < _pages.length; i++)
                    _DirectionalSlideSlot(
                      pageIndex: i,
                      activeIndex: activeIndex,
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
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

final class _DirectionalSlideSlot extends StatelessWidget {
  const _DirectionalSlideSlot({
    required this.pageIndex,
    required this.activeIndex,
    required this.duration,
    required this.curve,
    required this.child,
  });

  final int pageIndex;
  final int activeIndex;
  final Duration duration;
  final Curve curve;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isActive = pageIndex == activeIndex;
    final Offset targetOffset;
    if (pageIndex < activeIndex) {
      targetOffset = const Offset(-1.0, 0);
    } else if (pageIndex > activeIndex) {
      targetOffset = const Offset(1.0, 0);
    } else {
      targetOffset = Offset.zero;
    }

    return IgnorePointer(
      ignoring: !isActive,
      child: AnimatedSlide(
        offset: targetOffset,
        duration: duration,
        curve: curve,
        child: child,
      ),
    );
  }
}
