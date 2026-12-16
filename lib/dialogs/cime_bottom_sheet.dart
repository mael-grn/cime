import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_sheet_morph_frame.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Composant unique pour toutes les popups ancrées en bas de Cîme :
/// - Voile d'arrière-plan léger sans flou GPU
/// - Surface opaque avec reflet bruité bleu venant du bas, léger volume bombé,
///   coins inférieurs concentriques et animation Apple ease-out.
/// - Optionnellement, peut se transformer en morphisme depuis un [sourceRect].
abstract final class CimeBottomSheet {
  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool barrierDismissible = true,
    Rect? sourceRect,
    double sourceRadius = 28.0,
    Widget? morphOverlayChild,
  }) {
    NoiseTextureCache.load();
    return Navigator.of(context, rootNavigator: true).push<T>(
      PageRouteBuilder<T>(
        opaque: false,
        barrierDismissible: barrierDismissible,
        barrierLabel: 'Fermer',
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 520),
        reverseTransitionDuration: const Duration(milliseconds: 380),
        pageBuilder: (dialogContext, _, _) => builder(dialogContext),
        transitionsBuilder: (dialogContext, animation, _, child) {
          return _AnimatedBottomPopup(
            animation: animation,
            barrierDismissible: barrierDismissible,
            sourceRect: sourceRect,
            sourceRadius: sourceRadius,
            morphOverlayChild: morphOverlayChild,
            child: child,
          );
        },
      ),
    );
  }
}

final class _AnimatedBottomPopup extends StatefulWidget {
  const _AnimatedBottomPopup({
    required this.animation,
    required this.barrierDismissible,
    required this.child,
    this.sourceRect,
    this.sourceRadius = 28.0,
    this.morphOverlayChild,
  });

  final Animation<double> animation;
  final bool barrierDismissible;
  final Widget child;
  final Rect? sourceRect;
  final double sourceRadius;
  final Widget? morphOverlayChild;

  @override
  State<_AnimatedBottomPopup> createState() => _AnimatedBottomPopupState();
}

final class _AnimatedBottomPopupState extends State<_AnimatedBottomPopup>
    with SingleTickerProviderStateMixin {
  static const double _dragZoneHeight = 110.0;
  static const double _dismissThreshold = 80.0;
  static const double _flingVelocity = 650.0;
  static const Curve _openCurve = Cubic(0.16, 1.0, 0.30, 1.0);
  static const Curve _closeCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  late final AnimationController _snapBackController;
  double _dragOffset = 0.0;
  double _snapStartOffset = 0.0;
  bool _isDragging = false;
  bool _thresholdReached = false;
  bool _dismissing = false;
  double? _frozenKeyboardLift;

  @override
  void initState() {
    super.initState();
    _snapBackController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        final t = AppAnimations.appleCurve.transform(_snapBackController.value);
        setState(() {
          _dragOffset = ui.lerpDouble(_snapStartOffset, 0.0, t) ?? 0.0;
        });
      });
  }

  @override
  void dispose() {
    _snapBackController.dispose();
    super.dispose();
  }

  void _onVerticalDragStart(DragStartDetails details) {
    if (!widget.barrierDismissible || _dismissing) return;
    if (details.localPosition.dy > _dragZoneHeight) return;
    _snapBackController.stop();
    _isDragging = true;
    _thresholdReached = _dragOffset >= _dismissThreshold;
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (!_isDragging || _dismissing) return;
    final dy = details.delta.dy;
    final next = _dragOffset + (dy < 0 && _dragOffset <= 0 ? dy * 0.14 : dy);
    final clamped = next.clamp(-10.0, 500.0);

    if (!_thresholdReached && clamped >= _dismissThreshold) {
      _thresholdReached = true;
      CimeHaptics.light();
    } else if (_thresholdReached && clamped < _dismissThreshold * 0.85) {
      _thresholdReached = false;
      CimeHaptics.selection();
    }

    setState(() => _dragOffset = clamped);
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (!_isDragging || _dismissing) return;
    _isDragging = false;

    final velocity = details.primaryVelocity ?? 0.0;
    final shouldDismiss = _dragOffset >= _dismissThreshold ||
        (velocity > _flingVelocity && _dragOffset > 20.0);

    if (shouldDismiss) {
      if (!_thresholdReached) {
        CimeHaptics.light();
      }
      _dismissing = true;
      Navigator.of(context).maybePop();
      return;
    }

    _snapBack();
  }

  void _onVerticalDragCancel() {
    if (!_isDragging || _dismissing) return;
    _isDragging = false;
    _snapBack();
  }

  void _snapBack() {
    _thresholdReached = false;
    _snapStartOffset = _dragOffset;
    _snapBackController.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final bottomMargin = bottomInset + 12.0;
    // Rayon concentrique adapté aux coins arrondis d'un écran de smartphone moderne
    final bottomCornerRadius = bottomInset > 0 ? 36.0 : 28.0;
    final sheetRadius = BorderRadius.vertical(
      top: const Radius.circular(AppDimensions.sheetTopRadius),
      bottom: Radius.circular(bottomCornerRadius),
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceTopColor =
        isDark ? AppColors.darkSurfaceTop : AppColors.pureWhite;
    final surfaceBottomColor =
        isDark ? AppColors.darkSurfaceBottom : AppColors.surfaceSoftBottom;

    Widget buildSurfaceDecoration({
      required BorderRadius radius,
      Widget? innerChild,
    }) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: isDark
              ? <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withAlpha(0x40),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                    spreadRadius: -3,
                  ),
                ]
              : <BoxShadow>[
                  BoxShadow(
                    color: AppColors.deepMidnightBlue.withAlpha(0x18),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                    spreadRadius: -3,
                  ),
                  BoxShadow(
                    color: AppColors.deepMidnightBlue.withAlpha(0x0D),
                    blurRadius: 3,
                    offset: const Offset(0, 1.5),
                  ),
                ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  surfaceTopColor,
                  surfaceBottomColor,
                ],
              ),
            ),
            child: CustomPaint(
              painter: _PopupVolumePainter(
                shader: NoiseTextureCache.shader,
                borderRadius: radius,
                isDark: isDark,
              ),
              child: innerChild,
            ),
          ),
        ),
      );
    }

    final sourceRect = widget.sourceRect;
    final Widget dragContent = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragStart: _onVerticalDragStart,
      onVerticalDragUpdate: _onVerticalDragUpdate,
      onVerticalDragEnd: _onVerticalDragEnd,
      onVerticalDragCancel: _onVerticalDragCancel,
      child: Material(
        color: Colors.transparent,
        child: widget.child,
      ),
    );

    final Widget sheetSurface = RepaintBoundary(
      child: sourceRect != null
          ? dragContent
          : buildSurfaceDecoration(
              radius: sheetRadius,
              innerChild: dragContent,
            ),
    );

    return AnimatedBuilder(
      animation: widget.animation,
      builder: (context, sheetContent) {
        final rawT = widget.animation.value.clamp(0.0, 1.0);
        final isReversing =
            widget.animation.status == AnimationStatus.reverse ||
                widget.animation.status == AnimationStatus.dismissed;
        // Vrai ease-out progressif à l'ouverture ET à la fermeture
        final t = (isReversing
                ? 1.0 - _closeCurve.transform(1.0 - rawT)
                : _openCurve.transform(rawT))
            .clamp(0.0, 1.0);
        // Opacité quasi pleine sur tout le trajet pour bien voir la popup glisser
        final sheetOpacity = (t / 0.22).clamp(0.0, 1.0);
        final dragFade = (1.0 - (_dragOffset / 320.0).clamp(0.0, 0.65));
        final scrimAlpha = (t * dragFade * 48).round();

        final Widget popupBody;
        if (sourceRect != null) {
          final morphT = isReversing ? 1.0 : t;
          final currentRadius = lerpMorphSheetRadius(
            sourceRadius: widget.sourceRadius,
            target: sheetRadius,
            t: morphT,
          );
          final contentOpacity =
              isReversing ? 1.0 : ((t - 0.14) / 0.52).clamp(0.0, 1.0);
          final overlayOpacity =
              isReversing ? 0.0 : (1.0 - t * 3.8).clamp(0.0, 1.0);

          // Garde exactement la même structure d'arbre à l'ouverture et à la
          // fermeture pour éviter tout démontage/remontage du contenu (ex. carte).
          final Widget morphed = FractionalTranslation(
            translation:
                isReversing ? Offset(0, (1.0 - t) * 0.72) : Offset.zero,
            child: Transform.scale(
              scale: isReversing ? (ui.lerpDouble(0.95, 1.0, t) ?? 1.0) : 1.0,
              alignment: Alignment.bottomCenter,
              child: Opacity(
                opacity: isReversing ? sheetOpacity : 1.0,
                child: CimeSheetMorphFrame(
                  sourceRect: sourceRect,
                  sourceRadius: widget.sourceRadius,
                  targetRadius: sheetRadius,
                  horizontalMargin: 12.0,
                  bottomMargin: bottomMargin,
                  morphT: morphT,
                  background: buildSurfaceDecoration(radius: currentRadius),
                  content: Opacity(
                    opacity: contentOpacity,
                    child: sheetContent ?? const SizedBox.shrink(),
                  ),
                  loader: widget.morphOverlayChild != null &&
                          overlayOpacity > 0.005
                      ? IgnorePointer(
                          child: Opacity(
                            opacity: overlayOpacity,
                            child: Center(child: widget.morphOverlayChild),
                          ),
                        )
                      : null,
                ),
              ),
            ),
          );

          popupBody = Positioned.fill(
            child: _KeyboardLift(
              bottomSafeInset: bottomInset,
              isReversing: isReversing || _dismissing,
              frozenLift: _frozenKeyboardLift,
              onLiftChanged: (lift) => _frozenKeyboardLift = lift,
              child: Transform.translate(
                offset: Offset(0, _dragOffset),
                child: morphed,
              ),
            ),
          );
        } else {
          popupBody = Align(
            alignment: Alignment.bottomCenter,
            child: _KeyboardLift(
              bottomSafeInset: bottomInset,
              isReversing: isReversing || _dismissing,
              frozenLift: _frozenKeyboardLift,
              onLiftChanged: (lift) => _frozenKeyboardLift = lift,
              child: Transform.translate(
                offset: Offset(0, _dragOffset),
                child: FractionalTranslation(
                  translation: Offset(0, (1.0 - t) * 1.15),
                  child: Transform.scale(
                    scale: ui.lerpDouble(0.96, 1.0, t) ?? 1.0,
                    alignment: Alignment.bottomCenter,
                    child: Opacity(
                      opacity: sheetOpacity,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(12, 0, 12, bottomMargin),
                        child: SizedBox(
                          width: double.infinity,
                          child: sheetContent,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Stack(
          children: <Widget>[
            Positioned.fill(
              child: GestureDetector(
                onTap: widget.barrierDismissible
                    ? () => Navigator.of(context).maybePop()
                    : null,
                behavior: HitTestBehavior.opaque,
                child: scrimAlpha > 0
                    ? ColoredBox(
                        color: AppColors.obsidianBlack.withAlpha(scrimAlpha),
                      )
                    : const SizedBox.expand(),
              ),
            ),
            popupBody,
          ],
        );
      },
      child: sheetSurface,
    );
  }
}

/// Déplace uniquement la texture déjà rasterisée de la popup au-dessus du clavier
/// via `Transform.translate` (zéro re-layout et zéro repeint pendant l'animation IME).
final class _KeyboardLift extends StatelessWidget {
  const _KeyboardLift({
    required this.bottomSafeInset,
    required this.isReversing,
    required this.frozenLift,
    required this.onLiftChanged,
    required this.child,
  });

  final double bottomSafeInset;
  final bool isReversing;
  final double? frozenLift;
  final ValueChanged<double> onLiftChanged;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return child;
  }
}

final class _PopupVolumePainter extends CustomPainter {
  _PopupVolumePainter({
    required this.shader,
    required this.borderRadius,
    required this.isDark,
  }) : paletteVersion = AppColors.paletteVersion;

  final ui.ImageShader? shader;
  final BorderRadius borderRadius;
  final bool isDark;
  final int paletteVersion;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;

    // 1. Reflet bleu glacier officiel venant du bas (electricCobalt -> glacierBlue)
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        stops: const <double>[0.0, 0.36, 0.78, 1.0],
        colors: isDark
            ? <Color>[
                AppColors.darkAccentBlue.withAlpha(0x44),
                AppColors.darkAccentHighlight.withAlpha(0x1A),
                AppColors.darkAccentHighlight.withAlpha(0x00),
                AppColors.darkAccentHighlight.withAlpha(0x00),
              ]
            : <Color>[
                AppColors.electricCobalt.withAlpha(0x22),
                AppColors.glacierBlue.withAlpha(0x18),
                AppColors.glacierBlue.withAlpha(0x00),
                AppColors.glacierBlue.withAlpha(0x00),
              ],
      ).createShader(rect);
    canvas.drawRect(rect, sheenPaint);

    // 2. Effet de volume bombé (éclat doux en haut + léger ombrage en bas)
    final volumePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const <double>[0.0, 0.32, 0.76, 1.0],
        colors: isDark
            ? <Color>[
                AppColors.pureWhite.withAlpha(0x1A),
                AppColors.pureWhite.withAlpha(0x00),
                Colors.black.withAlpha(0x00),
                Colors.black.withAlpha(0x26),
              ]
            : <Color>[
                AppColors.pureWhite.withAlpha(0x66),
                AppColors.pureWhite.withAlpha(0x00),
                AppColors.deepMidnightBlue.withAlpha(0x00),
                AppColors.deepMidnightBlue.withAlpha(0x12),
              ],
      ).createShader(rect);
    canvas.drawRect(rect, volumePaint);

    // 3. Grain bruité fin teinté bleu officiel (shader GPU partagé)
    final activeShader = shader;
    if (activeShader != null) {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = activeShader
          ..color = isDark
              ? AppColors.darkAccentMist.withAlpha(0x0E)
              : AppColors.electricCobalt.withAlpha(0x0C)
          ..blendMode = BlendMode.srcOver,
      );
    }

    // 4. Biseau lumineux intérieur (sans bordure bleue)
    final rrect = borderRadius.toRRect(rect).deflate(0.6);
    final bevelPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const <double>[0.0, 0.42, 1.0],
        colors: isDark
            ? <Color>[
                AppColors.pureWhite.withAlpha(0x28),
                AppColors.pureWhite.withAlpha(0x00),
                Colors.black.withAlpha(0x33),
              ]
            : <Color>[
                AppColors.pureWhite.withAlpha(0xEB),
                AppColors.pureWhite.withAlpha(0x00),
                AppColors.deepMidnightBlue.withAlpha(0x18),
              ],
      ).createShader(rect);
    canvas.drawRRect(rrect, bevelPaint);
  }

  @override
  bool shouldRepaint(covariant _PopupVolumePainter oldDelegate) {
    return oldDelegate.shader != shader ||
        oldDelegate.borderRadius != borderRadius ||
        oldDelegate.isDark != isDark ||
        oldDelegate.paletteVersion != paletteVersion;
  }
}
