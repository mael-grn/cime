import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/folder_picker_dialog.dart';
import 'package:cime/dialogs/import_gpx_dialog.dart';
import 'package:cime/dialogs/layer_selector_sheet.dart';
import 'package:cime/dialogs/save_point_dialog.dart';
import 'package:cime/dialogs/tracks_add_dialog.dart';
import 'package:cime/models/carnet_folder.dart';
import 'package:cime/views/map/map_view.dart';
import 'package:cime/views/settings/settings_view.dart';
import 'package:cime/views/tracks/tracks_view.dart';
import 'package:cime/widgets/activity_recording_pill.dart';
import 'package:cime/widgets/avalanche_alert_banner.dart';
import 'package:cime/widgets/cime_dock_swap_transition.dart';
import 'package:cime/widgets/pill_nav_bar.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Shell principal avec glissé directionnel cohérent et pilule d'activité morphante.
final class AppShellView extends StatefulWidget {
  const AppShellView({super.key});

  @override
  State<AppShellView> createState() => _AppShellViewState();
}

final class _AppShellViewState extends State<AppShellView> {
  static const Duration _transitionDuration = Duration(milliseconds: 360);
  static const Curve _transitionCurve = AppAnimations.appleCurve;

  final PageStorageBucket _bucket = PageStorageBucket();
  bool _isActivityExpanded = false;

  static const List<Widget> _pages = <Widget>[
    MapView(key: ValueKey<AppTab>(AppTab.map)),
    TracksView(key: ValueKey<AppTab>(AppTab.tracks)),
    SettingsView(key: ValueKey<AppTab>(AppTab.settings)),
  ];

  Future<void> _startActivity(BuildContext context) async {
    CimeHaptics.medium();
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
    CimeHaptics.selection();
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

  Future<void> _openLayersPopup(BuildContext context) {
    final scope = AppScope.of(context);
    return LayerSelectorSheet.show(
      context,
      mapController: scope.mapController,
      snowController: scope.snowController,
      onToggleSnow: () {
        scope.snowController.toggleVisibility(
          lat: scope.mapController.cameraLat,
          lng: scope.mapController.cameraLng,
        );
      },
      onToggleRisk: () {
        scope.snowController.toggleRiskVisibility(
          lat: scope.mapController.cameraLat,
          lng: scope.mapController.cameraLng,
        );
      },
    );
  }

  Future<void> _openTracksAddPopup(BuildContext context) async {
    final allowFolder =
        AppScope.of(context).trackController.currentFolderId == null;
    final action = await TracksAddDialog.show(
      context,
      allowCreateFolder: allowFolder,
    );
    if (!context.mounted || action == null) return;
    switch (action) {
      case TracksAddAction.startActivity:
        await _startActivity(context);
      case TracksAddAction.addPoint:
        await _savePoint(context);
      case TracksAddAction.importGpx:
        await _importGpx(context);
      case TracksAddAction.createFolder:
        final result = await FolderPickerDialog.show(
          context,
          folders: const <CarnetFolder>[],
          isCreateOnly: true,
        );
        final name = result?.newFolderName;
        if (name != null && context.mounted) {
          AppScope.of(context).trackController.createFolder(name);
        }
    }
  }

  Future<void> _savePoint(BuildContext context) async {
    final scope = AppScope.of(context);
    final pos = scope.mapController.currentPosition;
    final initialLat = pos?.lat ?? scope.mapController.cameraLat;
    final initialLng = pos?.lng ?? scope.mapController.cameraLng;

    final existingNames = <String>{
      for (final t in scope.trackController.tracks) ...<String>[
        t.name,
        if (t.massif.isNotEmpty) t.massif,
      ],
    };
    final draft = await SavePointDialog.show(
      context,
      initialLat: initialLat,
      initialLng: initialLng,
      existingNames: existingNames,
    );
    if (draft == null || !context.mounted) return;
    scope.trackController.addPoint(
      name: draft.name,
      lat: draft.lat,
      lng: draft.lng,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final nav = scope.navigationController;
    final trackController = scope.trackController;

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: PageStorage(
        bucket: _bucket,
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[nav, trackController]),
          builder: (context, _) {
            final activeIndex = nav.currentIndex;
            final isOnMap = nav.currentTab == AppTab.map;
            final isOnTracks = nav.currentTab == AppTab.tracks;
            final PillNavAction? trailingAction;
            if (isOnMap) {
              trailingAction = PillNavAction(
                icon: Icons.layers_rounded,
                onTap: () => _openLayersPopup(context),
              );
            } else if (isOnTracks && !trackController.isRecording) {
              trailingAction = PillNavAction(
                icon: Icons.add_rounded,
                onTap: () => _openTracksAddPopup(context),
              );
            } else {
              trailingAction = null;
            }
            final hideNavBar = nav.isSelectionMode;
            final activityExpanded =
                trackController.isRecording && _isActivityExpanded;
            final activityBottomPadding = isOnMap
                ? (nav.isMapInteracting ? 72.0 : 84.0)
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
                      duration: nav.instantTabSwitch
                          ? Duration.zero
                          : _transitionDuration,
                      curve: _transitionCurve,
                      onHorizontalSwipe: i == AppTab.map.index
                          ? null
                          : (delta) {
                              final next = activeIndex + delta;
                              if (next >= 0 && next < AppTab.values.length) {
                                CimeHaptics.selection();
                                nav.selectTab(AppTab.values[next]);
                              }
                            },
                      child: _pages[i],
                    ),
                  // Alerte zone avalanche (risque 4/5 ou 5/5) pendant une activité
                  Align(
                    alignment: Alignment.topCenter,
                    child: SafeArea(
                      bottom: false,
                      child: AvalancheAlertBanner(
                        event: trackController.activeAvalancheAlert,
                        onDismiss: trackController.dismissAvalancheAlert,
                      ),
                    ),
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
                      maintainBottomViewPadding: true,
                      child: AnimatedPadding(
                        duration: _transitionDuration,
                        curve: _transitionCurve,
                        padding: EdgeInsets.only(bottom: activityBottomPadding),
                        child: ActivityRecordingPill(
                          controller: trackController,
                          isExpanded: activityExpanded,
                          isHidden: nav.isSearchActive,
                          onExpandedChanged: (expanded) {
                            if (mounted) {
                              setState(() => _isActivityExpanded = expanded);
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: CimeDockSwapTransition(
                      visible: !hideNavBar,
                      child: RepaintBoundary(
                        child: PillNavBar(
                          currentTab: nav.currentTab,
                          onSelect: nav.selectTab,
                          trailingAction: trailingAction,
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

final class _DirectionalSlideSlot extends StatefulWidget {
  const _DirectionalSlideSlot({
    required this.pageIndex,
    required this.activeIndex,
    required this.duration,
    required this.curve,
    required this.child,
    this.onHorizontalSwipe,
  });

  final int pageIndex;
  final int activeIndex;
  final Duration duration;
  final Curve curve;
  final Widget child;
  final ValueChanged<int>? onHorizontalSwipe;

  @override
  State<_DirectionalSlideSlot> createState() => _DirectionalSlideSlotState();
}

final class _DirectionalSlideSlotState extends State<_DirectionalSlideSlot> {
  double _dragDx = 0.0;
  late bool _isSettledOffscreen;

  @override
  void initState() {
    super.initState();
    _isSettledOffscreen = widget.pageIndex != widget.activeIndex;
  }

  @override
  void didUpdateWidget(covariant _DirectionalSlideSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    final isActive = widget.pageIndex == widget.activeIndex;
    final wasActive = oldWidget.pageIndex == oldWidget.activeIndex;
    if (isActive || wasActive) {
      // Garde la page visible pendant le glissement d'entrée ou de sortie.
      _isSettledOffscreen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActive = widget.pageIndex == widget.activeIndex;
    final isHidden = !isActive && _isSettledOffscreen;
    final Offset targetOffset;
    if (widget.pageIndex < widget.activeIndex) {
      targetOffset = const Offset(-1.0, 0);
    } else if (widget.pageIndex > widget.activeIndex) {
      targetOffset = const Offset(1.0, 0);
    } else {
      targetOffset = Offset.zero;
    }

    Widget content = RepaintBoundary(child: widget.child);
    final swipeHandler = widget.onHorizontalSwipe;
    if (swipeHandler != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragStart: (_) => _dragDx = 0.0,
        onHorizontalDragUpdate: (details) => _dragDx += details.delta.dx,
        onHorizontalDragEnd: (details) {
          final velocity = details.primaryVelocity ?? 0.0;
          if (_dragDx < -54.0 || velocity < -380.0) {
            swipeHandler(1);
          } else if (_dragDx > 54.0 || velocity > 380.0) {
            swipeHandler(-1);
          }
          _dragDx = 0.0;
        },
        onHorizontalDragCancel: () => _dragDx = 0.0,
        child: content,
      );
    }

    return Offstage(
      offstage: isHidden,
      child: TickerMode(
        enabled: !isHidden,
        child: IgnorePointer(
          ignoring: !isActive,
          child: AnimatedSlide(
            offset: targetOffset,
            duration: isHidden ? Duration.zero : widget.duration,
            curve: widget.curve,
            onEnd: () {
              if (!mounted) return;
              final nowActive = widget.pageIndex == widget.activeIndex;
              if (!nowActive && !_isSettledOffscreen) {
                setState(() => _isSettledOffscreen = true);
              }
            },
            child: content,
          ),
        ),
      ),
    );
  }
}
