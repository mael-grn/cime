// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/config/app_tutorials.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/avalanche_alert_dialog.dart';
import 'package:cime/dialogs/bug_report_dialog.dart';
import 'package:cime/dialogs/folder_picker_dialog.dart';
import 'package:cime/dialogs/import_gpx_dialog.dart';
import 'package:cime/dialogs/layer_selector_sheet.dart';
import 'package:cime/dialogs/tracks_add_dialog.dart';
import 'package:cime/dialogs/tutorial_overlay.dart';
import 'package:cime/models/avalanche_alert_event.dart';
import 'package:cime/models/carnet_folder.dart';
import 'package:cime/services/bug_report_service.dart';
import 'package:cime/views/map/map_view.dart';
import 'package:cime/views/settings/settings_view.dart';
import 'package:cime/views/tracks/tracks_view.dart';
import 'package:cime/widgets/specific/activity_recording_pill.dart';
import 'package:cime/widgets/generic/cime_dock_swap_transition.dart';
import 'package:cime/widgets/generic/cime_toast.dart';
import 'package:cime/widgets/specific/navigation/pill_nav_bar.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Shell principal avec glissé directionnel cohérent et pilule d'activité morphante.
final class AppShellView extends StatefulWidget {
  const AppShellView({super.key});

  @override
  State<AppShellView> createState() => _AppShellViewState();
}

final class _AppShellViewState extends State<AppShellView>
    with WidgetsBindingObserver {
  static const Duration _transitionDuration = Duration(milliseconds: 360);
  static const Curve _transitionCurve = AppAnimations.appleCurve;

  final PageStorageBucket _bucket = PageStorageBucket();
  bool _isActivityExpanded = false;
  TrackController? _boundTrackController;
  NavigationController? _boundNavController;
  AvalancheAlertEvent? _presentedAlert;
  bool _isAlertDialogOpen = false;
  bool _isBugReportDialogOpen = false;
  bool _isWelcomeTutorialOpen = false;
  Timer? _welcomeTutorialTimer;
  AppLifecycleState _lifecycleState = AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    BugReportService.instance.setOnShakeDetectedHandler(_onShakeDetected);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    final controller = scope.trackController;
    if (_boundTrackController != controller) {
      _boundTrackController?.removeListener(_onTrackControllerChanged);
      _boundTrackController = controller;
      controller.addListener(_onTrackControllerChanged);
    }
    final nav = scope.navigationController;
    if (_boundNavController != nav) {
      _boundNavController?.removeListener(_onNavChanged);
      _boundNavController = nav;
      nav.addListener(_onNavChanged);
      _scheduleWelcomeTutorialIfNeeded(delay: const Duration(milliseconds: 450));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
  }

  @override
  void dispose() {
    _welcomeTutorialTimer?.cancel();
    BugReportService.instance.setOnShakeDetectedHandler(null);
    WidgetsBinding.instance.removeObserver(this);
    _boundTrackController?.removeListener(_onTrackControllerChanged);
    _boundNavController?.removeListener(_onNavChanged);
    super.dispose();
  }

  Future<void> _onShakeDetected() async {
    if (!mounted ||
        _isBugReportDialogOpen ||
        _lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final settings = AppScope.of(context).settingsController;
    if (!settings.shakeToReportEnabled) return;

    _isBugReportDialogOpen = true;
    CimeHaptics.light();
    try {
      await BugReportDialog.show(context, settingsController: settings);
    } finally {
      _isBugReportDialogOpen = false;
    }
  }

  void _onNavChanged() {
    if (!mounted) return;
    if (_boundNavController?.currentTab == AppTab.map) {
      _scheduleWelcomeTutorialIfNeeded(delay: const Duration(milliseconds: 280));
    }
  }

  void _scheduleWelcomeTutorialIfNeeded({required Duration delay}) {
    if (_isWelcomeTutorialOpen || _welcomeTutorialTimer?.isActive == true) {
      return;
    }
    final scope = AppScope.of(context);
    if (scope.settingsController.hasSeenTutorial(AppTutorials.welcomeId)) {
      return;
    }
    _welcomeTutorialTimer = Timer(delay, () {
      if (!mounted || _isWelcomeTutorialOpen) return;
      final currentScope = AppScope.of(context);
      if (currentScope.navigationController.currentTab != AppTab.map) return;
      if (currentScope.settingsController
          .hasSeenTutorial(AppTutorials.welcomeId)) {
        return;
      }
      _isWelcomeTutorialOpen = true;
      TutorialOverlay.showIfNeeded(
        context,
        tutorialId: AppTutorials.welcomeId,
        steps: AppTutorials.welcomeSteps(currentScope.navigationController),
      ).whenComplete(() => _isWelcomeTutorialOpen = false);
    });
  }

  void _onTrackControllerChanged() {
    if (!mounted) return;
    final controller = _boundTrackController;
    if (controller == null) return;
    final alert = controller.activeAvalancheAlert;
    if (alert == null) {
      _presentedAlert = null;
      return;
    }
    if (_lifecycleState != AppLifecycleState.resumed) return;
    if (_isAlertDialogOpen || identical(alert, _presentedAlert)) return;

    _presentedAlert = alert;
    _isAlertDialogOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _isAlertDialogOpen = false;
        return;
      }
      await AvalancheAlertDialog.show(
        context,
        event: alert,
        trackController: controller,
      );
      _isAlertDialogOpen = false;
    });
  }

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
      CimeToast.show(context, 'Permission GPS requise');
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
      CimeToast.show(context, 'Impossible de lire le fichier GPX');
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
