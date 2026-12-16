import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Route globale pour toutes les sous-pages de l'application :
/// déplacement complet depuis la droite (`Cubic(0.25, 0.80, 0.32, 1.0)`) avec
/// coins arrondis à gauche, assombrissement continu de la page précédente
/// (sans flash ni saut lors de la fermeture ou du Predictive Back).
final class CimeSubPageRoute<T> extends PageRouteBuilder<T> {
  static const Curve easeOutProgressive = Cubic(0.25, 0.80, 0.32, 1.0);

  CimeSubPageRoute({required WidgetBuilder builder})
      : super(
          opaque: false,
          transitionDuration: const Duration(milliseconds: 560),
          reverseTransitionDuration: const Duration(milliseconds: 460),
          pageBuilder: (context, animation, secondaryAnimation) =>
              RepaintBoundary(child: builder(context)),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final route = ModalRoute.of(context);
            if (route is CimeSubPageRoute<T>) {
              return _PredictiveBackSubPageWrapper(
                route: route,
                animation: animation,
                child: child,
              );
            }
            return child;
          },
        );
}

/// Pilote à la fois l'assombrissement continu de l'arrière-plan, le glissement
/// latéral à coins arrondis à gauche et le Predictive Back Gesture Android 14+.
final class _PredictiveBackSubPageWrapper extends StatefulWidget {
  const _PredictiveBackSubPageWrapper({
    required this.route,
    required this.animation,
    required this.child,
  });

  final PageRoute<Object?> route;
  final Animation<double> animation;
  final Widget child;

  @override
  State<_PredictiveBackSubPageWrapper> createState() =>
      _PredictiveBackSubPageWrapperState();
}

final class _PredictiveBackSubPageWrapperState
    extends State<_PredictiveBackSubPageWrapper> with WidgetsBindingObserver {
  static const int _maxDimAlpha = 0x5C;

  bool _inPredictiveBack = false;
  bool _isCommittingBack = false;
  bool _isCancelingBack = false;
  double _backProgress = 0.0;
  double _releaseProgress = 0.0;
  double _cancelStartAnim = 1.0;
  SwipeEdge _swipeEdge = SwipeEdge.left;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.animation.addStatusListener(_onAnimStatus);
  }

  void _onAnimStatus(AnimationStatus status) {
    if (_isCancelingBack &&
        (status == AnimationStatus.completed ||
            status == AnimationStatus.reverse)) {
      _inPredictiveBack = false;
      _isCancelingBack = false;
      _backProgress = 0.0;
      if (mounted) setState(() {});
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onAnimStatus);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  bool handleStartBackGesture(PredictiveBackEvent backEvent) {
    final route = widget.route;
    final nav = route.navigator;
    if (!route.isCurrent ||
        !route.canPop ||
        nav == null ||
        nav.userGestureInProgress ||
        route.popDisposition == RoutePopDisposition.doNotPop) {
      return false;
    }
    _inPredictiveBack = true;
    _isCommittingBack = false;
    _isCancelingBack = false;
    _swipeEdge = backEvent.swipeEdge;
    _backProgress = backEvent.progress.clamp(0.0, 1.0);
    route.handleStartBackGesture(progress: 1.0 - (_backProgress * 0.45));
    setState(() {});
    return true;
  }

  @override
  void handleUpdateBackGestureProgress(PredictiveBackEvent backEvent) {
    if (!_inPredictiveBack || _isCommittingBack || _isCancelingBack) return;
    _backProgress = backEvent.progress.clamp(0.0, 1.0);
    widget.route.handleUpdateBackGestureProgress(
      progress: 1.0 - (_backProgress * 0.45),
    );
    setState(() {});
  }

  @override
  void handleCommitBackGesture() {
    if (!_inPredictiveBack || _isCommittingBack) return;
    _releaseProgress = _backProgress;
    _isCommittingBack = true;
    _isCancelingBack = false;
    widget.route.handleCommitBackGesture();
    if (mounted) setState(() {});
  }

  @override
  void handleCancelBackGesture() {
    if (!_inPredictiveBack || _isCancelingBack) return;
    _releaseProgress = _backProgress;
    _cancelStartAnim = widget.animation.value.clamp(0.0, 0.999);
    _isCancelingBack = true;
    _isCommittingBack = false;
    widget.route.handleCancelBackGesture();
    if (widget.animation.isCompleted) {
      _inPredictiveBack = false;
      _isCancelingBack = false;
      _backProgress = 0.0;
    }
    if (mounted) setState(() {});
  }

  Widget _withScrim({required int dimAlpha, required Widget page}) {
    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        IgnorePointer(
          child: ColoredBox(
            color: dimAlpha > 0
                ? Colors.black.withAlpha(dimAlpha)
                : Colors.transparent,
          ),
        ),
        page,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_inPredictiveBack) {
      if (_isCommittingBack) {
        final exitCurve = CurvedAnimation(
          parent: widget.animation,
          curve: CimeSubPageRoute.easeOutProgressive,
          reverseCurve: CimeSubPageRoute.easeOutProgressive.flipped,
        );
        final screenWidth = MediaQuery.sizeOf(context).width;
        final startP = Curves.easeOutCubic.transform(_releaseProgress);
        final startScale = 1.0 - (0.10 * startP);
        final startRadius = 28.0 * startP;
        final dir = _swipeEdge == SwipeEdge.left ? 1.0 : -1.0;
        final startDx = dir * 28.0 * startP;
        final startDim = _maxDimAlpha * (1.0 - (_releaseProgress * 0.45));

        return AnimatedBuilder(
          animation: exitCurve,
          child: widget.child,
          builder: (context, cachedChild) {
            final exitT = (1.0 - exitCurve.value).clamp(0.0, 1.0);
            final dx = startDx + (screenWidth - startDx) * exitT;
            final scale = startScale - (0.04 * exitT);
            final radius = startRadius + (28.0 - startRadius) * exitT;
            final dimAlpha = (startDim * (1.0 - exitT)).round().clamp(0, 255);
            return _withScrim(
              dimAlpha: dimAlpha,
              page: Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.center,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    child: cachedChild,
                  ),
                ),
              ),
            );
          },
        );
      }

      if (_isCancelingBack) {
        return AnimatedBuilder(
          animation: widget.animation,
          child: widget.child,
          builder: (context, cachedChild) {
            final denom = (1.0 - _cancelStartAnim).clamp(0.001, 1.0);
            final frac =
                ((widget.animation.value - _cancelStartAnim) / denom)
                    .clamp(0.0, 1.0);
            final currentProgress = _releaseProgress * (1.0 - frac);
            final p = Curves.easeOutCubic.transform(currentProgress);
            final scale = 1.0 - (0.10 * p);
            final radius = 28.0 * p;
            final dx = (_swipeEdge == SwipeEdge.left ? 1.0 : -1.0) * 28.0 * p;
            final dimAlpha =
                (_maxDimAlpha * (1.0 - currentProgress * 0.45)).round();
            return _withScrim(
              dimAlpha: dimAlpha,
              page: Transform.translate(
                offset: Offset(dx, 0),
                child: Transform.scale(
                  scale: scale,
                  alignment: Alignment.center,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(radius),
                    clipBehavior: radius > 0.3 ? Clip.antiAlias : Clip.none,
                    child: cachedChild,
                  ),
                ),
              ),
            );
          },
        );
      }

      final p = Curves.easeOutCubic.transform(_backProgress);
      final scale = 1.0 - (0.10 * p);
      final radius = 28.0 * p;
      final dx = (_swipeEdge == SwipeEdge.left ? 1.0 : -1.0) * 28.0 * p;
      final dimAlpha = (_maxDimAlpha * (1.0 - _backProgress * 0.45)).round();

      return _withScrim(
        dimAlpha: dimAlpha,
        page: Transform.translate(
          offset: Offset(dx, 0),
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.center,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(radius),
              child: widget.child,
            ),
          ),
        ),
      );
    }

    final curved = CurvedAnimation(
      parent: widget.animation,
      curve: CimeSubPageRoute.easeOutProgressive,
      reverseCurve: CimeSubPageRoute.easeOutProgressive.flipped,
    );
    return AnimatedBuilder(
      animation: curved,
      child: widget.child,
      builder: (context, cachedChild) {
        final t = curved.value.clamp(0.0, 1.0);
        final leftRadius = 28.0 * (1.0 - t * t * t);
        final dimAlpha = (_maxDimAlpha * t).round().clamp(0, 255);
        return _withScrim(
          dimAlpha: dimAlpha,
          page: FractionalTranslation(
            translation: Offset(1.0 - t, 0.0),
            child: ClipRRect(
              borderRadius: BorderRadius.horizontal(
                left: Radius.circular(leftRadius),
              ),
              clipBehavior: leftRadius > 0.3 ? Clip.antiAlias : Clip.none,
              child: cachedChild,
            ),
          ),
        );
      },
    );
  }
}

/// Gabarit global de sous-page Cîme :
/// - En-tête fixe en haut avec chevron retour sans fond à gauche et titre à droite
/// - Espace supérieur toujours réservé + dégradé vertical (fond -> transparent).
final class CimeSubPage extends StatelessWidget {
  const CimeSubPage({
    super.key,
    required this.title,
    this.children = const <Widget>[],
    this.trailing,
    this.body,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final Widget? body;

  static const double _headerHeight = 66.0;
  static const double _fadeTail = 28.0;

  /// Ouvre une sous-page globale avec l'animation standard depuis la droite.
  static Future<T?> push<T>(
    BuildContext context, {
    required WidgetBuilder builder,
  }) {
    return Navigator.of(context).push<T>(CimeSubPageRoute<T>(builder: builder));
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = AppColors.scaffoldBg(isDark);
    final titleColor = AppColors.primaryText(isDark);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final topReserved = viewPadding.top + _headerHeight + 22.0;
    final bottomPadding = viewPadding.bottom + 40.0;
    final customBody = body;
    final trailingWidget = trailing;

    return Scaffold(
      backgroundColor: bgColor,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: customBody ??
                ListView(
                  padding: EdgeInsets.fromLTRB(
                    AppDimensions.screenMargin,
                    topReserved,
                    AppDimensions.screenMargin,
                    bottomPadding,
                  ),
                  children: children,
                ),
          ),
          // En-tête fixe avec dégradé de haut en bas (couleur de fond -> transparent)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: viewPadding.top + _headerHeight + _fadeTail,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const <double>[0.0, 0.62, 0.84, 1.0],
                    colors: <Color>[
                      bgColor,
                      bgColor.withAlpha(0xF2),
                      bgColor.withAlpha(0x99),
                      bgColor.withAlpha(0x00),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: viewPadding.top,
            left: AppDimensions.screenMargin,
            right: AppDimensions.screenMargin,
            height: _headerHeight,
            child: Row(
              children: <Widget>[
                _SubPageBackIcon(
                  onTap: () => Navigator.of(context).maybePop(),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.3,
                      color: titleColor,
                    ),
                  ),
                ),
                if (trailingWidget != null) ...<Widget>[
                  const SizedBox(width: 10),
                  trailingWidget,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _SubPageBackIcon extends StatefulWidget {
  const _SubPageBackIcon({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_SubPageBackIcon> createState() => _SubPageBackIconState();
}

final class _SubPageBackIconState extends State<_SubPageBackIcon> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) {
        setState(() => _pressed = false);
        CimeHaptics.selection();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _pressed ? 0.86 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: SizedBox(
          width: 36,
          height: 44,
          child: Align(
            alignment: Alignment.centerLeft,
            child: Icon(
              Icons.chevron_left_rounded,
              size: 30,
              color: AppColors.primaryText(isDark),
            ),
          ),
        ),
      ),
    );
  }
}
