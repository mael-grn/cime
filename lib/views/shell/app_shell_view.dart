import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/import_gpx_dialog.dart';
import 'package:cime/views/map/map_view.dart';
import 'package:cime/views/settings/settings_view.dart';
import 'package:cime/views/tracks/tracks_view.dart';
import 'package:cime/widgets/activity_recording_pill.dart';
import 'package:cime/widgets/pill_nav_bar.dart';

/// Shell principal avec glissé directionnel cohérent et pilule d'activité morphante.
final class AppShellView extends StatefulWidget {
  const AppShellView({super.key});

  @override
  State<AppShellView> createState() => _AppShellViewState();
}

final class _AppShellViewState extends State<AppShellView> {
  static const Duration _transitionDuration = Duration(milliseconds: 360);
  static const Curve _transitionCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  final PageStorageBucket _bucket = PageStorageBucket();
  bool _isActivityExpanded = false;

  static const List<Widget> _pages = <Widget>[
    MapView(key: ValueKey<AppTab>(AppTab.map)),
    TracksView(key: ValueKey<AppTab>(AppTab.tracks)),
    SettingsView(key: ValueKey<AppTab>(AppTab.settings)),
  ];

  Future<void> _startActivity(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final controller = AppScope.of(context).trackController;
    try {
      await controller.startRecording();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Permission GPS requise')),
      );
    }
  }

  Future<void> _importGpx(BuildContext context) async {
    HapticFeedback.selectionClick();
    final confirmed = await ImportGpxDialog.show(context);
    if (!confirmed || !context.mounted) return;

    final controller = AppScope.of(context).trackController;
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['gpx'],
    );
    final filePath = result.firstOrNull?.path;
    if (filePath == null) return;

    try {
      final xmlContent = await File(filePath).readAsString();
      await controller.importGpxXml(xmlContent);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de lire le fichier GPX')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final nav = scope.navigationController;
    final trackController = scope.trackController;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A0F1A) : AppColors.snowWhite,
      body: PageStorage(
        bucket: _bucket,
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[nav, trackController]),
          builder: (context, _) {
            final activeIndex = nav.currentIndex;
            final isOnMap = nav.currentTab == AppTab.map;
            final activityExpanded =
                trackController.isRecording && _isActivityExpanded;
            final activityBottomPadding = isOnMap
                ? (nav.isMapInteracting ? 72.0 : 178.0)
                : 84.0;

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness:
                    isDark && !isOnMap ? Brightness.light : Brightness.dark,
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
                  // Barrière invisible pour refermer la pilule dépliée au clic en dehors
                  if (activityExpanded)
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.translucent,
                        onTap: () =>
                            setState(() => _isActivityExpanded = false),
                      ),
                    ),
                  // Dock d'activité (boutons repos <-> pilule persistante)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: SafeArea(
                      top: false,
                      child: AnimatedPadding(
                        duration: _transitionDuration,
                        curve: _transitionCurve,
                        padding: EdgeInsets.only(bottom: activityBottomPadding),
                        child: ActivityRecordingPill(
                          controller: trackController,
                          currentTab: nav.currentTab,
                          isExpanded: activityExpanded,
                          isHidden: nav.isSearchActive,
                          onExpandedChanged: (expanded) {
                            if (mounted) {
                              setState(() => _isActivityExpanded = expanded);
                            }
                          },
                          onStartActivity: () => _startActivity(context),
                          onImportGpx: () => _importGpx(context),
                        ),
                      ),
                    ),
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
                            isCompact: isOnMap && nav.isMapInteracting,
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
