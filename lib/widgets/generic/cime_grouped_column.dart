// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/generic/frosted_glass_surface.dart';

/// Conteneur groupé Cime pour les pages de réglages :
/// - Dégradé, reflet bleu glacier, volume et grain bruité appliqués en continu
///   sur l'ensemble du groupe plutôt qu'indépendamment sur chaque élément
/// - Marge réduite (`itemSpacing`) entre éléments adjacents
/// - Coins internes très légers (`innerRadius`) et coins externes prononcés
///   (`outerRadius`) en haut du premier élément et en bas du dernier.
final class CimeGroupedColumn extends StatefulWidget {
  const CimeGroupedColumn({
    super.key,
    required this.children,
    this.itemSpacing = 3.5,
    this.outerRadius = 24.0,
    this.innerRadius = 6.0,
    this.itemPadding = const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
    this.tileColor,
  });

  final List<Widget> children;
  final double itemSpacing;
  final double outerRadius;
  final double innerRadius;
  final EdgeInsetsGeometry itemPadding;
  final Color? tileColor;

  @override
  State<CimeGroupedColumn> createState() => _CimeGroupedColumnState();
}

final class _CimeGroupedColumnState extends State<CimeGroupedColumn> {
  ui.ImageShader? _noiseShader;

  @override
  void initState() {
    super.initState();
    final cached = NoiseTextureCache.shader;
    if (cached != null) {
      _noiseShader = cached;
    } else {
      NoiseTextureCache.load().then((_) {
        if (mounted) {
          setState(() => _noiseShader = NoiseTextureCache.shader);
        }
      });
    }
  }

  BorderRadius _radiusFor(int index, int count) {
    final top =
        Radius.circular(index == 0 ? widget.outerRadius : widget.innerRadius);
    final bottom = Radius.circular(
      index == count - 1 ? widget.outerRadius : widget.innerRadius,
    );
    return BorderRadius.only(
      topLeft: top,
      topRight: top,
      bottomLeft: bottom,
      bottomRight: bottom,
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.children.length;
    if (count == 0) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return _GroupedSurfaceBox(
      tileCount: count,
      outerRadius: widget.outerRadius,
      innerRadius: widget.innerRadius,
      isDark: isDark,
      tileColor: widget.tileColor,
      paletteVersion: AppColors.paletteVersion,
      noiseShader: _noiseShader,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (var i = 0; i < count; i++) ...<Widget>[
            ClipRRect(
              borderRadius: _radiusFor(i, count),
              child: Padding(
                padding: widget.children[i] is CimeGroupedTapTile
                    ? EdgeInsets.zero
                    : widget.itemPadding,
                child: widget.children[i],
              ),
            ),
            if (i < count - 1) SizedBox(height: widget.itemSpacing),
          ],
        ],
      ),
    );
  }
}

final class _GroupedSurfaceBox extends SingleChildRenderObjectWidget {
  const _GroupedSurfaceBox({
    required this.tileCount,
    required this.outerRadius,
    required this.innerRadius,
    required this.isDark,
    required this.tileColor,
    required this.paletteVersion,
    required this.noiseShader,
    required super.child,
  });

  final int tileCount;
  final double outerRadius;
  final double innerRadius;
  final bool isDark;
  final Color? tileColor;
  final int paletteVersion;
  final ui.ImageShader? noiseShader;

  @override
  _RenderGroupedSurfaceBox createRenderObject(BuildContext context) {
    return _RenderGroupedSurfaceBox(
      tileCount: tileCount,
      outerRadius: outerRadius,
      innerRadius: innerRadius,
      isDark: isDark,
      tileColor: tileColor,
      paletteVersion: paletteVersion,
      noiseShader: noiseShader,
    );
  }

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderGroupedSurfaceBox renderObject,
  ) {
    renderObject
      ..tileCount = tileCount
      ..outerRadius = outerRadius
      ..innerRadius = innerRadius
      ..isDark = isDark
      ..tileColor = tileColor
      ..paletteVersion = paletteVersion
      ..noiseShader = noiseShader;
  }
}

final class _RenderGroupedSurfaceBox extends RenderProxyBox {
  _RenderGroupedSurfaceBox({
    required int tileCount,
    required double outerRadius,
    required double innerRadius,
    required bool isDark,
    required Color? tileColor,
    required int paletteVersion,
    required ui.ImageShader? noiseShader,
  })  : _tileCount = tileCount,
        _outerRadius = outerRadius,
        _innerRadius = innerRadius,
        _isDark = isDark,
        _tileColor = tileColor,
        _paletteVersion = paletteVersion,
        _noiseShader = noiseShader;

  int _tileCount;
  set tileCount(int value) {
    if (_tileCount == value) return;
    _tileCount = value;
    markNeedsPaint();
  }

  double _outerRadius;
  set outerRadius(double value) {
    if (_outerRadius == value) return;
    _outerRadius = value;
    markNeedsPaint();
  }

  double _innerRadius;
  set innerRadius(double value) {
    if (_innerRadius == value) return;
    _innerRadius = value;
    markNeedsPaint();
  }

  bool _isDark;
  set isDark(bool value) {
    if (_isDark == value) return;
    _isDark = value;
    markNeedsPaint();
  }

  Color? _tileColor;
  set tileColor(Color? value) {
    if (_tileColor == value) return;
    _tileColor = value;
    markNeedsPaint();
  }

  int _paletteVersion;
  set paletteVersion(int value) {
    if (_paletteVersion == value) return;
    _paletteVersion = value;
    markNeedsPaint();
  }

  ui.ImageShader? _noiseShader;
  set noiseShader(ui.ImageShader? value) {
    if (_noiseShader == value) return;
    _noiseShader = value;
    markNeedsPaint();
  }

  BorderRadius _radiusFor(int index) {
    final top = Radius.circular(index == 0 ? _outerRadius : _innerRadius);
    final bottom =
        Radius.circular(index == _tileCount - 1 ? _outerRadius : _innerRadius);
    return BorderRadius.only(
      topLeft: top,
      topRight: top,
      bottomLeft: bottom,
      bottomRight: bottom,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final flex = child;
    if (flex is! RenderFlex || size.isEmpty) {
      super.paint(context, offset);
      return;
    }

    final tileRRects = <RRect>[];
    final combinedPath = Path();

    var renderChild = flex.firstChild;
    var rawIndex = 0;
    var tileIndex = 0;
    while (renderChild != null) {
      if (rawIndex.isEven) {
        final parentData = renderChild.parentData;
        if (parentData is FlexParentData) {
          final tileRect = (offset + parentData.offset) & renderChild.size;
          final rrect = _radiusFor(tileIndex).toRRect(tileRect);
          tileRRects.add(rrect);
          combinedPath.addRRect(rrect);
        }
        tileIndex++;
      }
      renderChild = flex.childAfter(renderChild);
      rawIndex++;
    }

    final canvas = context.canvas;

    // Design 100 % flat : fond uni sans ombre, sans reflet, sans dégradé et sans grain.
    final basePaint = Paint()
      ..color = _tileColor ?? (_isDark ? AppColors.darkSurface : AppColors.pureWhite);
    canvas.drawPath(combinedPath, basePaint);

    super.paint(context, offset);
  }
}

/// Ligne cliquable plein bord destinée à `CimeGroupedColumn`, avec assombrissement
/// immédiat dès le poser du doigt et relâchement progressif.
final class CimeGroupedTapTile extends StatefulWidget {
  const CimeGroupedTapTile({
    super.key,
    required this.onTap,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
  });

  final VoidCallback onTap;
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  State<CimeGroupedTapTile> createState() => _CimeGroupedTapTileState();
}

final class _CimeGroupedTapTileState extends State<CimeGroupedTapTile> {
  bool _pressed = false;
  Offset? _downPosition;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pressedBg = isDark
        ? Colors.black.withAlpha(0x3A)
        : Colors.black.withAlpha(0x1A);

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        _downPosition = event.position;
        _setPressed(true);
      },
      onPointerMove: (event) {
        final start = _downPosition;
        if (start != null && (event.position - start).distance > 10.0) {
          _setPressed(false);
        }
      },
      onPointerUp: (_) {
        _downPosition = null;
        _setPressed(false);
      },
      onPointerCancel: (_) {
        _downPosition = null;
        _setPressed(false);
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration:
              _pressed ? Duration.zero : const Duration(milliseconds: 180),
          curve: AppAnimations.appleCurve,
          color: _pressed ? pressedBg : Colors.transparent,
          padding: widget.padding,
          child: widget.child,
        ),
      ),
    );
  }
}
