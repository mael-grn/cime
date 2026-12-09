import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';

/// RenderBox ultra-fluide pour le morphisme d'un bouton rond vers une `CimeBottomSheet` :
/// - L'enfant (contenu de la popup) est mis en page UNE seule fois à sa taille finale
/// - Pendant l'animation, seul `paint()` est rappelé (zéro relayout par frame, 120 fps)
/// - Interpole `Rect`, rayons concentriques, couleur de surface, icône d'origine et contenu.
final class MorphSheetRenderWidget extends SingleChildRenderObjectWidget {
  const MorphSheetRenderWidget({
    super.key,
    required this.progress,
    required this.sourceRect,
    required this.destWidth,
    required this.bottomMargin,
    required this.topCornerRadius,
    required this.bottomCornerRadius,
    required this.surfaceColor,
    required this.originIcon,
    required this.originIconColor,
    required super.child,
  });

  final double progress;
  final Rect sourceRect;
  final double destWidth;
  final double bottomMargin;
  final double topCornerRadius;
  final double bottomCornerRadius;
  final Color surfaceColor;
  final IconData? originIcon;
  final Color originIconColor;

  @override
  RenderMorphSheet createRenderObject(BuildContext context) {
    return RenderMorphSheet(
      progress: progress,
      sourceRect: sourceRect,
      destWidth: destWidth,
      bottomMargin: bottomMargin,
      topCornerRadius: topCornerRadius,
      bottomCornerRadius: bottomCornerRadius,
      surfaceColor: surfaceColor,
      originIcon: originIcon,
      originIconColor: originIconColor,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderMorphSheet renderObject,
  ) {
    renderObject
      ..progress = progress
      ..sourceRect = sourceRect
      ..destWidth = destWidth
      ..bottomMargin = bottomMargin
      ..topCornerRadius = topCornerRadius
      ..bottomCornerRadius = bottomCornerRadius
      ..surfaceColor = surfaceColor
      ..originIcon = originIcon
      ..originIconColor = originIconColor;
  }
}

final class RenderMorphSheet extends RenderShiftedBox {
  RenderMorphSheet({
    required double progress,
    required Rect sourceRect,
    required double destWidth,
    required double bottomMargin,
    required double topCornerRadius,
    required double bottomCornerRadius,
    required Color surfaceColor,
    required IconData? originIcon,
    required Color originIconColor,
  })  : _progress = progress,
        _sourceRect = sourceRect,
        _destWidth = destWidth,
        _bottomMargin = bottomMargin,
        _topCornerRadius = topCornerRadius,
        _bottomCornerRadius = bottomCornerRadius,
        _surfaceColor = surfaceColor,
        _originIcon = originIcon,
        _originIconColor = originIconColor,
        super(null);

  double _progress;
  Rect _sourceRect;
  double _destWidth;
  double _bottomMargin;
  double _topCornerRadius;
  double _bottomCornerRadius;
  Color _surfaceColor;
  IconData? _originIcon;
  Color _originIconColor;

  Rect _destRect = Rect.zero;
  final LayerHandle<ClipRRectLayer> _clipHandle = LayerHandle<ClipRRectLayer>();
  final LayerHandle<TransformLayer> _transformHandle =
      LayerHandle<TransformLayer>();
  final LayerHandle<OpacityLayer> _opacityHandle = LayerHandle<OpacityLayer>();

  set progress(double value) {
    if (_progress == value) return;
    _progress = value;
    markNeedsPaint();
  }

  set sourceRect(Rect value) {
    if (_sourceRect == value) return;
    _sourceRect = value;
    markNeedsPaint();
  }

  set destWidth(double value) {
    if (_destWidth == value) return;
    _destWidth = value;
    markNeedsLayout();
  }

  set bottomMargin(double value) {
    if (_bottomMargin == value) return;
    _bottomMargin = value;
    markNeedsLayout();
  }

  set topCornerRadius(double value) {
    if (_topCornerRadius == value) return;
    _topCornerRadius = value;
    markNeedsPaint();
  }

  set bottomCornerRadius(double value) {
    if (_bottomCornerRadius == value) return;
    _bottomCornerRadius = value;
    markNeedsPaint();
  }

  set surfaceColor(Color value) {
    if (_surfaceColor == value) return;
    _surfaceColor = value;
    markNeedsPaint();
  }

  set originIcon(IconData? value) {
    if (_originIcon == value) return;
    _originIcon = value;
    markNeedsPaint();
  }

  set originIconColor(Color value) {
    if (_originIconColor == value) return;
    _originIconColor = value;
    markNeedsPaint();
  }

  @override
  void dispose() {
    _clipHandle.layer = null;
    _transformHandle.layer = null;
    _opacityHandle.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final c = child;
    if (c == null) {
      _destRect = Rect.zero;
      return;
    }

    final maxChildHeight = (size.height - _bottomMargin - 48.0).clamp(
      0.0,
      size.height,
    );
    c.layout(
      BoxConstraints(
        minWidth: _destWidth,
        maxWidth: _destWidth,
        minHeight: 0,
        maxHeight: maxChildHeight,
      ),
      parentUsesSize: true,
    );

    final left = (size.width - _destWidth) / 2.0;
    final top = size.height - _bottomMargin - c.size.height;
    _destRect = Rect.fromLTWH(left, top, _destWidth, c.size.height);
    final parentData = c.parentData;
    if (parentData is BoxParentData) {
      parentData.offset = _destRect.topLeft;
    }
  }

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    if (_progress < 0.75) return false;
    return super.hitTest(result, position: position);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (_progress < 0.75) return false;
    return super.hitTestChildren(result, position: position);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null) return;
    final t = _progress.clamp(0.0, 1.0);
    if (t <= 0.001) return;

    final currentRect = Rect.lerp(_sourceRect, _destRect, t) ?? _destRect;
    final sourceRadius = _sourceRect.shortestSide / 2.0;
    final topR = ui.lerpDouble(sourceRadius, _topCornerRadius, t) ??
        _topCornerRadius;
    final bottomR = ui.lerpDouble(sourceRadius, _bottomCornerRadius, t) ??
        _bottomCornerRadius;

    final currentRRect = RRect.fromRectAndCorners(
      currentRect.shift(offset),
      topLeft: Radius.circular(topR),
      topRight: Radius.circular(topR),
      bottomLeft: Radius.circular(bottomR),
      bottomRight: Radius.circular(bottomR),
    );

    // L'enveloppe s'efface en douceur près de t=0 pour laisser apparaître le VRAI
    // bouton rond juste dessous (zéro bouton simulé, zéro décalage).
    final shellAlpha = (t / 0.28).clamp(0.0, 1.0);
    final topColor = (Color.lerp(
              const Color(0x76FFFFFF),
              _surfaceColor,
              t,
            ) ??
            _surfaceColor)
        .withValues(alpha: shellAlpha);
    final bottomColor = (Color.lerp(
              const Color(0x4EFFFFFF),
              _surfaceColor,
              t,
            ) ??
            _surfaceColor)
        .withValues(alpha: shellAlpha);

    final canvas = context.canvas;
    final surfacePaint = Paint()
      ..shader = ui.Gradient.linear(
        currentRRect.outerRect.topCenter,
        currentRRect.outerRect.bottomCenter,
        <Color>[topColor, bottomColor],
      );
    canvas.drawRRect(currentRRect, surfacePaint);

    // Contenu de la popup : se déplace et se transforme avec `currentRect`
    // et s'efface proprement avant d'atteindre le vrai bouton rond.
    final contentAlpha =
        (((t - 0.18) / 0.62).clamp(0.0, 1.0) * 255).round();

    final targetScaleX = _destRect.width > 0
        ? (currentRect.width / _destRect.width).clamp(0.22, 1.0)
        : 1.0;
    final targetScaleY = _destRect.height > 0
        ? (currentRect.height / _destRect.height).clamp(0.22, 1.0)
        : 1.0;
    final baseScale = targetScaleX > targetScaleY ? targetScaleX : targetScaleY;
    final contentScale = ui.lerpDouble(baseScale, 1.0, t * t) ?? 1.0;
    final currentCenter = currentRect.center + offset;
    final destHalfW = _destRect.width / 2.0;
    final destHalfH = _destRect.height / 2.0;

    final Matrix4 contentMatrix = Matrix4.identity()
      ..translateByDouble(currentCenter.dx, currentCenter.dy, 0.0, 1.0)
      ..scaleByDouble(contentScale, contentScale, 1.0, 1.0)
      ..translateByDouble(-destHalfW, -destHalfH, 0.0, 1.0);

    _clipHandle.layer = context.pushClipRRect(
      needsCompositing,
      Offset.zero,
      currentRRect.outerRect,
      currentRRect,
      (PaintingContext clipContext, Offset clipOffset) {
        if (contentAlpha > 0) {
          if (t >= 0.999) {
            _transformHandle.layer = null;
            _opacityHandle.layer = null;
            clipContext.paintChild(c, offset + _destRect.topLeft);
          } else {
            _transformHandle.layer = clipContext.pushTransform(
              needsCompositing,
              Offset.zero,
              contentMatrix,
              (PaintingContext txContext, Offset txOffset) {
                if (contentAlpha >= 255) {
                  _opacityHandle.layer = null;
                  txContext.paintChild(c, txOffset);
                } else {
                  _opacityHandle.layer = txContext.pushOpacity(
                    txOffset,
                    contentAlpha,
                    (PaintingContext opContext, Offset opOffset) {
                      opContext.paintChild(c, opOffset);
                    },
                    oldLayer: _opacityHandle.layer,
                  );
                }
              },
              oldLayer: _transformHandle.layer,
            );
          }
        } else {
          _transformHandle.layer = null;
          _opacityHandle.layer = null;
        }
      },
      oldLayer: _clipHandle.layer,
    );
  }

  @override
  bool get isRepaintBoundary => false;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties.add(DoubleProperty('progress', _progress));
    properties.add(ColorProperty('surfaceColor', AppColors.snowWhite));
  }
}
