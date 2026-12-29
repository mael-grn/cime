// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/models/snow_analysis_report.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/snow_route_sample.dart';
import 'package:cime/models/snow_timeline_event.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/cime_loader.dart';
import 'package:cime/widgets/form/cime_segmented_control.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';
import 'package:cime/widgets/specific/snow/snow_hour_wheel_picker.dart';
import 'package:cime/widgets/specific/snow/snow_morphing_shape.dart';
import 'package:cime/widgets/specific/snow/snow_timeline_scrubber.dart';

/// Sous-page d'analyse neige : grande forme M3 Expressive ancrée en haut qui
/// morphose + tourne en continu, tuiles Bento glissantes en dessous, et points
/// de navigation en bas (historique limité aux 7 derniers jours).
final class SnowAnalysisPage extends StatefulWidget {
  const SnowAnalysisPage({
    super.key,
    this.estimate,
    this.routeSamples,
  });

  final SnowPointEstimate? estimate;
  final List<SnowRouteSample>? routeSamples;

  static Future<void> push(
    BuildContext context, {
    required SnowPointEstimate estimate,
  }) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => SnowAnalysisPage(estimate: estimate),
    );
  }

  static Future<void> pushForRoute(
    BuildContext context, {
    required List<SnowRouteSample> samples,
  }) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => SnowAnalysisPage(routeSamples: samples),
    );
  }

  @override
  State<SnowAnalysisPage> createState() => _SnowAnalysisPageState();
}

final class _SnowAnalysisPageState extends State<SnowAnalysisPage>
    with SingleTickerProviderStateMixin {
  static const List<String> _bandLabels = <String>['Bas', 'Milieu', 'Sommet'];

  late final AnimationController _entryCtrl;
  late final Animation<double> _entryFade;
  late final Animation<double> _entrySpring;
  bool _loaderFadingOut = false;
  bool _contentVisible = false;

  List<SnowAnalysisReport> _bandReports = const <SnowAnalysisReport>[];
  int _selectedBand = 0;
  SnowAnalysisReport? _report;
  String? _error;
  String _statusMessage = 'Préparation de l\'analyse…';
  bool _started = false;

  List<SnowTimelineEvent> _events = const <SnowTimelineEvent>[];
  List<double> _barHeights = const <double>[];
  int _todayIdx = 0;
  int _selectedHour = 12;
  PageController? _pageCtrl;
  double _page = 0.0;
  int _lastHapticIdx = 0;

  @override
  void initState() {
    super.initState();
    _entryCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    );
    _entryFade = CurvedAnimation(
      parent: _entryCtrl,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOutCubic),
    );
    _entrySpring = CurvedAnimation(
      parent: _entryCtrl,
      curve: AppAnimations.expressiveSpringCurve,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _loadAnalysis();
    }
  }

  @override
  void dispose() {
    _entryCtrl.dispose();
    _pageCtrl?.dispose();
    super.dispose();
  }

  void _updateStatus(String message) {
    if (!mounted || _statusMessage == message) return;
    setState(() => _statusMessage = message);
  }

  Future<void> _loadAnalysis() async {
    final snowController = AppScope.of(context).snowController;
    try {
      final samples = widget.routeSamples;
      if (samples != null && samples.isNotEmpty) {
        _updateStatus('Analyse des 3 altitudes…');
        final estimates = await Future.wait<SnowPointEstimate?>(
          samples.map(
            (s) => snowController.estimatePoint(
              lat: s.lat,
              lng: s.lng,
              onStatus: _updateStatus,
            ),
          ),
        );
        final validEstimates = estimates.whereType<SnowPointEstimate>().toList();
        if (validEstimates.isEmpty) {
          throw StateError('No valid route estimates');
        }
        final reports = await Future.wait<SnowAnalysisReport>(
          validEstimates.map(
            (e) => snowController.analyzePointDetailed(
              e,
              onStatus: _updateStatus,
            ),
          ),
        );
        reports.sort((a, b) => a.elevationM.compareTo(b.elevationM));
        if (!mounted) return;
        final defaultBand = reports.length - 1; // Sommet par défaut
        _applyReport(reports[defaultBand], allBands: reports, bandIdx: defaultBand);
        return;
      }

      final est = widget.estimate;
      if (est == null) throw StateError('Missing estimate');
      final report = await snowController.analyzePointDetailed(
        est,
        onStatus: _updateStatus,
      );
      if (!mounted) return;
      _applyReport(report);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Impossible de calculer l\'analyse détaillée.';
      });
    }
  }

  void _applyReport(
    SnowAnalysisReport report, {
    List<SnowAnalysisReport>? allBands,
    int? bandIdx,
  }) {
    final nowUtc = DateTime.now().toUtc();
    final events = _buildChronologicalEvents(report, nowUtc);
    final todayIdx = _findTodayIndex(events, nowUtc);
    final existingCtrl = _pageCtrl;
    final int targetIdx;
    if (existingCtrl == null) {
      targetIdx = todayIdx;
      final ctrl = PageController(initialPage: targetIdx);
      ctrl.addListener(_onPageScroll);
      _pageCtrl = ctrl;
    } else {
      final currentOffset = _page.round() - _todayIdx;
      targetIdx = (todayIdx + currentOffset).clamp(0, events.length - 1);
      if (existingCtrl.hasClients && existingCtrl.page?.round() != targetIdx) {
        existingCtrl.jumpToPage(targetIdx);
      }
    }
    final isFirstReveal = !_contentVisible;
    setState(() {
      if (allBands != null) _bandReports = allBands;
      if (bandIdx != null) _selectedBand = bandIdx;
      _report = report;
      _error = null;
      _events = events;
      _todayIdx = todayIdx;
      _barHeights = _computeNormalizedDepths(events);
      _page = targetIdx.toDouble();
      _lastHapticIdx = targetIdx;
      if (isFirstReveal) _loaderFadingOut = true;
    });
  }

  void _onLoaderFadeOutEnd() {
    if (!mounted || !_loaderFadingOut || _contentVisible) return;
    setState(() => _contentVisible = true);
    _entryCtrl.forward(from: 0.0);
  }

  void _selectBand(int index) {
    if (index == _selectedBand || index < 0 || index >= _bandReports.length) {
      return;
    }
    CimeHaptics.selection();
    _applyReport(_bandReports[index], bandIdx: index);
  }

  List<SnowTimelineEvent> _buildChronologicalEvents(
    SnowAnalysisReport r,
    DateTime nowUtc,
  ) {
    final todayLocal = nowUtc.toLocal();
    final todayDate = DateTime(todayLocal.year, todayLocal.month, todayLocal.day);
    // Fenêtre calendaire stricte [J-7 .. J+7] dédupliquée par jour local et
    // triée par ordre chronologique croissant (passé -> aujourd'hui -> futur).
    final seenDays = <String>{};
    final uniqueWindow = <SnowTimelineEvent>[];
    for (final e in r.timelineEvents) {
      final local = e.dateUtc.toLocal();
      final eventDate = DateTime(local.year, local.month, local.day);
      final dayDiff = eventDate.difference(todayDate).inDays;
      if (dayDiff < -7 || dayDiff > 7) continue;
      final dayKey = '${local.year}-${local.month}-${local.day}';
      if (seenDays.add(dayKey)) {
        uniqueWindow.add(e);
      }
    }
    if (uniqueWindow.isNotEmpty) {
      uniqueWindow.sort((a, b) => a.dateUtc.compareTo(b.dateUtc));
      return uniqueWindow;
    }
    if (r.timelineEvents.isNotEmpty) {
      return <SnowTimelineEvent>[r.timelineEvents.first];
    }
    return <SnowTimelineEvent>[
      SnowTimelineEvent(
        dateUtc: r.computedAtUtc,
        type: SnowTimelineEventType.currentState,
        title: 'État actuel',
        reason: '',
        depthBeforeCm: r.finalProfile.depthCm,
        depthAfterCm: r.finalProfile.depthCm,
        qualityAfter: r.finalProfile.quality,
        tempC: r.lastAirTempC,
        windKmh: 0.0,
      ),
    ];
  }

  int _findTodayIndex(List<SnowTimelineEvent> events, DateTime nowUtc) {
    final today = nowUtc.toLocal();
    for (var i = 0; i < events.length; i++) {
      final d = events[i].dateUtc.toLocal();
      if (d.year == today.year &&
          d.month == today.month &&
          d.day == today.day) {
        return i;
      }
    }
    // Repli : dernier événement non-prévisionnel
    for (var i = events.length - 1; i >= 0; i--) {
      if (!events[i].isForecast) return i;
    }
    return events.length - 1;
  }

  List<double> _computeNormalizedDepths(List<SnowTimelineEvent> events) {
    final maxDepth = events.fold<double>(
      30.0,
      (m, e) => math.max(m, e.depthAfterCm),
    );
    return events
        .map((e) => (e.depthAfterCm / maxDepth).clamp(0.08, 1.0))
        .toList(growable: false);
  }

  void _onPageScroll() {
    final ctrl = _pageCtrl;
    if (ctrl == null || !ctrl.hasClients) return;
    final p = ctrl.page;
    if (p == null) return;
    final idx = p.round().clamp(0, _events.length - 1);
    if (idx != _lastHapticIdx) {
      _lastHapticIdx = idx;
      CimeHaptics.selection();
    }
    setState(() => _page = p);
  }

  void _scrubTo(double targetPage) {
    final ctrl = _pageCtrl;
    if (ctrl == null || !ctrl.hasClients || _events.length <= 1) return;
    final maxExtent = ctrl.position.maxScrollExtent;
    final norm = (targetPage / (_events.length - 1)).clamp(0.0, 1.0);
    ctrl.jumpTo(norm * maxExtent);
  }

  void _animateTo(int idx) {
    final ctrl = _pageCtrl;
    if (ctrl == null || !ctrl.hasClients) return;
    ctrl.animateToPage(
      idx,
      duration: const Duration(milliseconds: 440),
      curve: AppAnimations.expressiveSpringCurve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final report = _report;
    final error = _error;

    final topInset = MediaQuery.paddingOf(context).top;
    final surface = isDark ? AppColors.darkSurface : AppColors.pureWhite;

    final Widget bodyContent;
    if (error != null) {
      bodyContent = Center(
        key: const ValueKey<String>('error'),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Text(
            error,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: secondaryText),
          ),
        ),
      );
    } else if (!_contentVisible ||
        report == null ||
        _events.isEmpty ||
        _pageCtrl == null) {
      bodyContent = Center(
        key: const ValueKey<String>('loading'),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          opacity: _loaderFadingOut ? 0.0 : 1.0,
          onEnd: _onLoaderFadeOutEnd,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            scale: _loaderFadingOut ? 0.82 : 1.0,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CimeLoader(size: 36, color: primaryText),
                  const SizedBox(height: 18),
                  _StatusTicker(
                    message: _statusMessage,
                    color: primaryText,
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    } else {
      bodyContent = Column(
        key: const ValueKey<String>('content'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          SizedBox(height: topInset + 66),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const dateBlockH = 56.0;
                const dateToHourGap = 6.0;
                const hourWheelH = 36.0;
                const hourToShapeGap = 16.0;
                const shapeH = 312.0;
                const shapeToBentoGap = 14.0;
                const bentoH = 118.0;
                const totalH = dateBlockH +
                    dateToHourGap +
                    hourWheelH +
                    hourToShapeGap +
                    shapeH +
                    shapeToBentoGap +
                    bentoH;
                final deficit = math.max(0.0, totalH + 8.0 - constraints.maxHeight);
                final effHourToShape =
                    (hourToShapeGap - deficit * 0.5).clamp(4.0, hourToShapeGap);
                final effShapeToBento =
                    (shapeToBentoGap - deficit * 0.5).clamp(4.0, shapeToBentoGap);
                final effTotalH = dateBlockH +
                    dateToHourGap +
                    hourWheelH +
                    effHourToShape +
                    shapeH +
                    effShapeToBento +
                    bentoH;
                final topPad =
                    math.max(0.0, (constraints.maxHeight - effTotalH) * 0.5);
                final hourTop = topPad + dateBlockH + dateToHourGap;
                final shapeTop = hourTop + hourWheelH + effHourToShape;

                return Stack(
                  children: <Widget>[
                    // Grande forme M3 Expressive primaire fixe au centre
                    Positioned(
                      top: shapeTop,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: SnowMorphingShape(
                          events: _events,
                          page: _page,
                          bareThresholdCm: report.config.bareSnowThresholdCm,
                          selectedHour: _selectedHour,
                        ),
                      ),
                    ),
                    // Date en haut + Bento en bas glissant ensemble horizontalement
                    Positioned.fill(
                      child: PageView.builder(
                        controller: _pageCtrl,
                        physics: const BouncingScrollPhysics(),
                        itemCount: _events.length,
                        itemBuilder: (context, index) {
                          return _SnowDaySlide(
                            event: _events[index],
                            dayOffsetFromToday: index - _todayIdx,
                            selectedHour: _selectedHour,
                            topPad: topPad,
                            middleSpacerH: dateToHourGap +
                                hourWheelH +
                                effHourToShape +
                                shapeH +
                                effShapeToBento,
                            surface: surface,
                            primaryText: primaryText,
                            secondaryText: secondaryText,
                          );
                        },
                      ),
                    ),
                    // Roue d'heures flottante sans fond, pleine largeur avec fondu aux bords
                    Positioned(
                      top: hourTop,
                      left: 0,
                      right: 0,
                      child: SnowHourWheelPicker(
                        selectedHour: _selectedHour,
                        onHourChanged: (h) => setState(() => _selectedHour = h),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Sélecteur Bas / Milieu / Sommet pour un tracé, une piste ou une station
          if (_bandReports.length == 3)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppDimensions.screenMargin,
                0,
                AppDimensions.screenMargin,
                6,
              ),
              child: CimeSegmentedControl<int>(
                height: 48.0,
                fontSize: 13.5,
                options: <CimeSegmentOption<int>>[
                  for (var i = 0; i < _bandLabels.length; i++)
                    CimeSegmentOption<int>(
                      value: i,
                      label: _bandLabels[i],
                      subtitle: '${_bandReports[i].elevationM.round()} m',
                    ),
                ],
                selected: _selectedBand,
                onSelected: _selectBand,
              ),
            ),

          // Points de navigation en bas
          SnowTimelineScrubber(
            itemCount: _events.length,
            page: _page,
            barHeights: _barHeights,
            onScrubPage: _scrubTo,
            onJumpToIndex: _animateTo,
          ),
        ],
      );
    }

    return CimeSubPage(
      title: 'Analyse neige',
      pinnedTitle: true,
      trailing: (report != null && report.isOfflinePack)
          ? Icon(
              Icons.offline_pin_rounded,
              size: 24,
              color: primaryText,
            )
          : null,
      body: _contentVisible
          ? FadeTransition(
              opacity: _entryFade,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.045),
                  end: Offset.zero,
                ).animate(_entrySpring),
                child: ScaleTransition(
                  scale: Tween<double>(
                    begin: 0.92,
                    end: 1.0,
                  ).animate(_entrySpring),
                  child: bodyContent,
                ),
              ),
            )
          : bodyContent,
    );
  }
}

final class _SnowDaySlide extends StatelessWidget {
  const _SnowDaySlide({
    required this.event,
    required this.dayOffsetFromToday,
    required this.selectedHour,
    required this.topPad,
    required this.middleSpacerH,
    required this.surface,
    required this.primaryText,
    required this.secondaryText,
  });

  final SnowTimelineEvent event;
  final int dayOffsetFromToday;
  final int selectedHour;
  final double topPad;
  final double middleSpacerH;
  final Color surface;
  final Color primaryText;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    final snap = event.snapshotForHour(selectedHour);
    final tempValue = '${(snap?.tempC ?? event.tempC).round()}°C';
    final windKmh = (snap?.windKmh ?? event.windKmh).round();
    final gustKmh = (snap?.windGustsKmh ?? event.windGustsKmh)?.round();
    final windValue = '$windKmh km/h';
    final windSubValue =
        (gustKmh != null && gustKmh > windKmh) ? 'Raf. $gustKmh km/h' : null;
    final weatherValue = snap?.weather.label ?? _weatherLabel(event);
    final heading = switch (dayOffsetFromToday) {
      0 => 'Aujourd’hui',
      1 => 'Demain',
      -1 => 'Hier',
      _ => event.weekdayFull,
    };

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimensions.screenMargin,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.start,
        children: <Widget>[
          SizedBox(height: topPad),
          // Date tout en haut : jour en gros gras, date réelle plus petite en dessous
          Text(
            heading,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 30,
              height: 1.1,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
              color: primaryText,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            event.formattedDate,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: secondaryText,
            ),
          ),
          // Espace réservé pour la roue d'heures + la grande forme fixe
          SizedBox(height: middleSpacerH),

          // Tuiles Bento 2 × 2 resserrées avec rayons M3 Expressive appairés
          // (coins extérieurs 26, coins intérieurs 8) et hint au maintien.
          Row(
            children: <Widget>[
              Expanded(
                child: _BentoTile(
                  surface: surface,
                  value: weatherValue,
                  hint: 'Météo',
                  primaryText: primaryText,
                  radius: const BorderRadius.only(
                    topLeft: Radius.circular(26),
                    topRight: Radius.circular(8),
                    bottomLeft: Radius.circular(8),
                    bottomRight: Radius.circular(8),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _BentoTile(
                  surface: surface,
                  value: event.depthEvolutionLabel,
                  hint: event.title == 'Conditions stables'
                      ? 'Évolution neige · Stable'
                      : event.type.label,
                  primaryText: primaryText,
                  radius: const BorderRadius.only(
                    topLeft: Radius.circular(8),
                    topRight: Radius.circular(26),
                    bottomLeft: Radius.circular(8),
                    bottomRight: Radius.circular(8),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Expanded(
                child: _BentoTile(
                  surface: surface,
                  value: tempValue,
                  hint: 'Température',
                  primaryText: primaryText,
                  radius: const BorderRadius.only(
                    topLeft: Radius.circular(8),
                    topRight: Radius.circular(8),
                    bottomLeft: Radius.circular(26),
                    bottomRight: Radius.circular(8),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _BentoTile(
                  surface: surface,
                  value: windValue,
                  subValue: windSubValue,
                  hint: windSubValue != null ? 'Vent · Rafales' : 'Vent',
                  primaryText: primaryText,
                  secondaryText: secondaryText,
                  radius: const BorderRadius.only(
                    topLeft: Radius.circular(8),
                    topRight: Radius.circular(8),
                    bottomLeft: Radius.circular(8),
                    bottomRight: Radius.circular(26),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
  static String _weatherLabel(SnowTimelineEvent event) {
    return switch (event.type) {
      SnowTimelineEventType.snowfall => 'Neige',
      SnowTimelineEventType.rainOnSnow => 'Pluie',
      SnowTimelineEventType.windEvent => 'Vent fort',
      SnowTimelineEventType.meltCycle => 'Ensoleillé',
      SnowTimelineEventType.refreezeCrust => 'Ciel dégagé',
      SnowTimelineEventType.qualityShift ||
      SnowTimelineEventType.currentState =>
        _defaultWeatherFor(event),
    };
  }

  static String _defaultWeatherFor(SnowTimelineEvent event) {
    if (event.windKmh >= 35) return 'Venteux';
    final lo = event.minTempC;
    final hi = event.maxTempC;
    if (lo != null && hi != null && (hi - lo) >= 5.0) return 'Ensoleillé';
    return 'Nuageux';
  }
}

final class _BentoTile extends StatelessWidget {
  const _BentoTile({
    required this.surface,
    required this.value,
    required this.hint,
    required this.primaryText,
    required this.radius,
    this.subValue,
    this.secondaryText,
  });

  final Color surface;
  final String value;
  final String hint;
  final Color primaryText;
  final BorderRadius radius;
  final String? subValue;
  final Color? secondaryText;

  @override
  Widget build(BuildContext context) {
    final sub = subValue;
    return Tooltip(
      message: hint,
      triggerMode: TooltipTriggerMode.longPress,
      preferBelow: false,
      child: Container(
        height: 57,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(color: surface, borderRadius: radius),
        alignment: Alignment.center,
        child: sub == null
            ? Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                  color: primaryText,
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18.5,
                      height: 1.1,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                      color: primaryText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.1,
                      fontWeight: FontWeight.w500,
                      color: secondaryText ?? primaryText,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

/// Affiche un message d'état avec transition séquentielle (sortie puis entrée)
/// afin que deux textes ne se superposent jamais.
final class _StatusTicker extends StatefulWidget {
  const _StatusTicker({
    required this.message,
    required this.color,
  });

  final String message;
  final Color color;

  @override
  State<_StatusTicker> createState() => _StatusTickerState();
}

final class _StatusTickerState extends State<_StatusTicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late String _displayed;
  String? _pending;
  bool _exiting = false;

  @override
  void initState() {
    super.initState();
    _displayed = widget.message;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
      reverseDuration: const Duration(milliseconds: 140),
      value: 1.0,
    )..addStatusListener(_onStatus);
  }

  @override
  void didUpdateWidget(covariant _StatusTicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.message == _displayed && !_exiting) {
      _pending = null;
      return;
    }
    _pending = widget.message;
    if (!_exiting) {
      _exiting = true;
      _ctrl.reverse();
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && _exiting) {
      final next = _pending;
      _pending = null;
      _exiting = false;
      if (next != null && mounted) {
        setState(() => _displayed = next);
        _ctrl.forward();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.removeStatusListener(_onStatus);
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = _ctrl.value;
        final curved = _exiting
            ? Curves.easeInCubic.transform(t)
            : Curves.easeOutCubic.transform(t);
        final dy = _exiting ? (1.0 - curved) * -6.0 : (1.0 - curved) * 8.0;
        return Opacity(
          opacity: curved.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, dy),
            child: child,
          ),
        );
      },
      child: Text(
        _displayed,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: widget.color,
        ),
      ),
    );
  }
}
