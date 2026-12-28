// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

enum CimeSheetMorphSlot { background, content, loader }

/// Cadre de morphisme plein écran pour [CimeBottomSheet] :
/// interpole géométriquement la surface (`background`) depuis [sourceRect]
/// jusqu'à la position finale ancrée en bas, sans jamais relayout le contenu
/// ni remonter l'arbre des widgets pendant l'ouverture ou la fermeture.
final class CimeSheetMorphFrame
    extends SlottedMultiChildRenderObjectWidget<CimeSheetMorphSlot, RenderBox> {
  const CimeSheetMorphFrame({
    super.key,
    required this.sourceRect,
    required this.sourceRadius,
    required this.targetRadius,
    required this.horizontalMargin,
    required this.bottomMargin,
    required this.morphT,
    required this.background,
    required this.content,
    this.loader,
  });

  final Rect sourceRect;
  final double sourceRadius;
  final BorderRadius targetRadius;
  final double horizontalMargin;
  final double bottomMargin;
  final double morphT;
  final Widget background;
  final Widget content;
  final Widget? loader;

  @override
  Iterable<CimeSheetMorphSlot> get slots => CimeSheetMorphSlot.values;

  @override
  Widget? childForSlot(CimeSheetMorphSlot slot) {
    return switch (slot) {
      CimeSheetMorphSlot.background => background,
      CimeSheetMorphSlot.content => content,
      CimeSheetMorphSlot.loader => loader,
    };
  }

  @override
  RenderCimeSheetMorphFrame createRenderObject(BuildContext context) {
    return RenderCimeSheetMorphFrame(
      sourceRect: sourceRect,
      sourceRadius: sourceRadius,
      targetRadius: targetRadius,
      horizontalMargin: horizontalMargin,
      bottomMargin: bottomMargin,
      morphT: morphT,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCimeSheetMorphFrame renderObject,
  ) {
    renderObject
      ..sourceRect = sourceRect
      ..sourceRadius = sourceRadius
      ..targetRadius = targetRadius
      ..horizontalMargin = horizontalMargin
      ..bottomMargin = bottomMargin
      ..morphT = morphT;
  }
}

final class RenderCimeSheetMorphFrame extends RenderBox
    with SlottedContainerRenderObjectMixin<CimeSheetMorphSlot, RenderBox> {
  RenderCimeSheetMorphFrame({
    required Rect sourceRect,
    required double sourceRadius,
    required BorderRadius targetRadius,
    required double horizontalMargin,
    required double bottomMargin,
    required double morphT,
  })  : _sourceRect = sourceRect,
        _sourceRadius = sourceRadius,
        _targetRadius = targetRadius,
        _horizontalMargin = horizontalMargin,
        _bottomMargin = bottomMargin,
        _morphT = morphT;

  Rect _sourceRect;
  set sourceRect(Rect value) {
    if (_sourceRect == value) return;
    _sourceRect = value;
    markNeedsLayout();
  }

  double _sourceRadius;
  set sourceRadius(double value) {
    if (_sourceRadius == value) return;
    _sourceRadius = value;
    markNeedsPaint();
  }

  BorderRadius _targetRadius;
  set targetRadius(BorderRadius value) {
    if (_targetRadius == value) return;
    _targetRadius = value;
    markNeedsPaint();
  }

  double _horizontalMargin;
  set horizontalMargin(double value) {
    if (_horizontalMargin == value) return;
    _horizontalMargin = value;
    markNeedsLayout();
  }

  double _bottomMargin;
  set bottomMargin(double value) {
    if (_bottomMargin == value) return;
    _bottomMargin = value;
    markNeedsLayout();
  }

  double _morphT;
  set morphT(double value) {
    if (_morphT == value) return;
    _morphT = value;
    markNeedsLayout();
  }

  Rect _currentRect = Rect.zero;
  Offset _contentOffset = Offset.zero;
  final LayerHandle<ClipRRectLayer> _clipHandle = LayerHandle<ClipRRectLayer>();

  @override
  void dispose() {
    _clipHandle.layer = null;
    super.dispose();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final background = childForSlot(CimeSheetMorphSlot.background);
    final content = childForSlot(CimeSheetMorphSlot.content);
    final loader = childForSlot(CimeSheetMorphSlot.loader);

    final targetWidth = (size.width - _horizontalMargin * 2).clamp(0.0, size.width);
    final maxContentHeight = (size.height - _bottomMargin).clamp(0.0, size.height);

    var targetHeight = _sourceRect.height;
    if (content != null) {
      content.layout(
        BoxConstraints(
          minWidth: targetWidth,
          maxWidth: targetWidth,
          maxHeight: maxContentHeight,
        ),
        parentUsesSize: true,
      );
      targetHeight = content.size.height;
    }

    final targetRect = Rect.fromLTWH(
      _horizontalMargin,
      size.height - _bottomMargin - targetHeight,
      targetWidth,
      targetHeight,
    );
    final t = _morphT.clamp(0.0, 1.0);
    _currentRect = Rect.lerp(_sourceRect, targetRect, t) ?? targetRect;

    background?.layout(BoxConstraints.tight(_currentRect.size));
    loader?.layout(BoxConstraints.tight(_currentRect.size));

    final contentWidth = content?.size.width ?? targetWidth;
    _contentOffset = Offset(
      _currentRect.left + (_currentRect.width - contentWidth) * 0.5,
      _currentRect.top,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final background = childForSlot(CimeSheetMorphSlot.background);
    final content = childForSlot(CimeSheetMorphSlot.content);
    final loader = childForSlot(CimeSheetMorphSlot.loader);

    final rectOrigin = offset + _currentRect.topLeft;
    if (background != null) {
      context.paintChild(background, rectOrigin);
    }

    final t = _morphT.clamp(0.0, 1.0);
    final radius = BorderRadius.lerp(
          BorderRadius.circular(_sourceRadius),
          _targetRadius,
          t,
        ) ??
        _targetRadius;
    final clipRRect = radius.toRRect(Offset.zero & _currentRect.size);

    _clipHandle.layer = context.pushClipRRect(
      needsCompositing,
      rectOrigin,
      Offset.zero & _currentRect.size,
      clipRRect,
      (innerContext, innerOffset) {
        if (content != null) {
          final dx = (_currentRect.width - content.size.width) * 0.5;
          innerContext.paintChild(content, innerOffset + Offset(dx, 0));
        }
        if (loader != null) {
          innerContext.paintChild(loader, innerOffset);
        }
      },
      oldLayer: _clipHandle.layer,
    );
  }

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (!_currentRect.contains(position)) return false;
    final content = childForSlot(CimeSheetMorphSlot.content);
    if (content != null) {
      final hit = result.addWithPaintOffset(
        offset: _contentOffset,
        position: position,
        hitTest: (res, transformed) => content.hitTest(res, position: transformed),
      );
      if (hit) return true;
    }
    final background = childForSlot(CimeSheetMorphSlot.background);
    if (background != null) {
      return result.addWithPaintOffset(
        offset: _currentRect.topLeft,
        position: position,
        hitTest: (res, transformed) =>
            background.hitTest(res, position: transformed),
      );
    }
    return false;
  }

  @override
  bool get alwaysNeedsCompositing => true;
}

/// Interpole un [BorderRadius] depuis un rayon uniforme source vers [target].
BorderRadius lerpMorphSheetRadius({
  required double sourceRadius,
  required BorderRadius target,
  required double t,
}) {
  return BorderRadius.lerp(
        BorderRadius.circular(sourceRadius),
        target,
        ui.clampDouble(t, 0.0, 1.0),
      ) ??
      target;
}
