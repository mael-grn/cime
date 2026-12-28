// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// Anime l'apparition et la disparition d'une couche cartographique par une onde
/// radiale de propagation depuis le centre vers les bords (950 ms entrée / 550 ms sortie).
/// Utilise un `RenderProxyBox` unique afin de ne JAMAIS démonter/remonter le `TileLayer`
/// enfant à `progress == 1.0` (zéro clignotement et coût GPU nul en régime établi).
final class RadialPropagationLayer extends StatefulWidget {
  const RadialPropagationLayer({
    super.key,
    required this.visible,
    required this.targetOpacity,
    required this.child,
    this.onFullyOpaqueChanged,
  });

  final bool visible;
  final double targetOpacity;
  final Widget child;
  final ValueChanged<bool>? onFullyOpaqueChanged;

  @override
  State<RadialPropagationLayer> createState() => _RadialPropagationLayerState();
}

final class _RadialPropagationLayerState extends State<RadialPropagationLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _reportedFullyOpaque = false;

  void _syncFullyOpaque() {
    final isOpaque = widget.visible &&
        widget.targetOpacity >= 0.999 &&
        _controller.value >= 0.999;
    if (isOpaque != _reportedFullyOpaque) {
      _reportedFullyOpaque = isOpaque;
      widget.onFullyOpaqueChanged?.call(isOpaque);
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
      reverseDuration: const Duration(milliseconds: 550),
      value: widget.visible ? 1.0 : 0.0,
    )..addStatusListener((_) => _syncFullyOpaque());
    if (widget.visible && widget.targetOpacity >= 0.999) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncFullyOpaque();
      });
    }
  }

  @override
  void didUpdateWidget(covariant RadialPropagationLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) {
      _controller.forward(from: _controller.value == 1.0 ? 0.0 : null);
    } else if (!widget.visible && oldWidget.visible) {
      _controller.reverse();
    }
    _syncFullyOpaque();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final progress = _controller.value;
        if (progress <= 0.001 || child == null) {
          return const SizedBox.shrink();
        }
        return _RadialRevealBox(
          progress: progress,
          opacity: widget.targetOpacity.clamp(0.0, 1.0),
          child: child,
        );
      },
    );
  }
}

final class _RadialRevealBox extends SingleChildRenderObjectWidget {
  const _RadialRevealBox({
    required this.progress,
    required this.opacity,
    required super.child,
  });

  final double progress;
  final double opacity;

  @override
  _RenderRadialRevealBox createRenderObject(BuildContext context) =>
      _RenderRadialRevealBox(progress: progress, opacity: opacity);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderRadialRevealBox renderObject,
  ) {
    renderObject
      ..progress = progress
      ..opacity = opacity;
  }
}

final class _RenderRadialRevealBox extends RenderProxyBox {
  _RenderRadialRevealBox({
    required double progress,
    required double opacity,
  })  : _progress = progress,
        _opacity = opacity;

  double _progress;
  set progress(double value) {
    if (_progress == value) return;
    _progress = value;
    markNeedsPaint();
  }

  double _opacity;
  set opacity(double value) {
    if (_opacity == value) return;
    _opacity = value;
    markNeedsPaint();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final c = child;
    if (c == null || _progress <= 0.001 || _opacity <= 0.001) return;

    final rect = offset & size;
    final canvas = context.canvas;

    if (_progress >= 0.999) {
      if (_opacity >= 0.999) {
        context.paintChild(c, offset);
      } else {
        canvas.saveLayer(
          rect,
          Paint()..color = Color.fromRGBO(255, 255, 255, _opacity),
        );
        context.paintChild(c, offset);
        canvas.restore();
      }
      return;
    }

    final eased = Curves.easeInOutCubic.transform(_progress);
    final maxR = math.sqrt(
          size.width * size.width + size.height * size.height,
        ) *
        0.55;
    const featherRatio = 0.24;
    final outerR = math.max(1.0, maxR * (eased * (1.0 + featherRatio)));
    final innerStop =
        ((outerR - maxR * featherRatio) / outerR).clamp(0.0, 0.98);
    final radiusFrac = outerR / math.max(1.0, size.shortestSide);

    canvas.saveLayer(
      rect,
      Paint()..color = Color.fromRGBO(255, 255, 255, _opacity),
    );
    context.paintChild(c, offset);
    canvas.drawRect(
      rect,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = RadialGradient(
          center: Alignment.center,
          radius: radiusFrac,
          colors: const <Color>[
            Color(0xFFFFFFFF),
            Color(0xFFFFFFFF),
            Color(0x00FFFFFF),
          ],
          stops: <double>[0.0, innerStop, 1.0],
        ).createShader(rect),
    );
    canvas.restore();
  }
}
