import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Conteneur groupé Cîme pour les pages de réglages :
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
  });

  final List<Widget> children;
  final double itemSpacing;
  final double outerRadius;
  final double innerRadius;
  final EdgeInsetsGeometry itemPadding;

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
    required this.paletteVersion,
    required this.noiseShader,
    required super.child,
  });

  final int tileCount;
  final double outerRadius;
  final double innerRadius;
  final bool isDark;
  final int paletteVersion;
  final ui.ImageShader? noiseShader;

  @override
  _RenderGroupedSurfaceBox createRenderObject(BuildContext context) {
    return _RenderGroupedSurfaceBox(
      tileCount: tileCount,
      outerRadius: outerRadius,
      innerRadius: innerRadius,
      isDark: isDark,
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
    required int paletteVersion,
    required ui.ImageShader? noiseShader,
  })  : _tileCount = tileCount,
        _outerRadius = outerRadius,
        _innerRadius = innerRadius,
        _isDark = isDark,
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
    final groupRect = offset & size;

    // 1. Ombre ambiante douce sous l'ensemble du groupe
    final shadowPaint = Paint()
      ..color = _isDark
          ? Colors.black.withAlpha(0x3C)
          : AppColors.deepMidnightBlue.withAlpha(0x12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7);
    canvas.drawPath(combinedPath.shift(const Offset(0, 3)), shadowPaint);

    // 2. Fond continu, reflet bleu glacier, volume et grain sur tout le groupe
    canvas.save();
    canvas.clipPath(combinedPath);

    final basePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: _isDark
            ? <Color>[AppColors.darkSurfaceTop, AppColors.darkSurface]
            : <Color>[
                AppColors.pillIdleLight,
                AppColors.surfaceElevatedLightMid,
              ],
      ).createShader(groupRect);
    canvas.drawRect(groupRect, basePaint);

    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        stops: const <double>[0.0, 0.5, 1.0],
        colors: _isDark
            ? <Color>[
                AppColors.darkAccentBlue.withAlpha(0x36),
                AppColors.darkAccentHighlight.withAlpha(0x14),
                AppColors.darkAccentHighlight.withAlpha(0x03),
              ]
            : <Color>[
                AppColors.glacierBlue.withAlpha(0x22),
                AppColors.glacierBlue.withAlpha(0x10),
                AppColors.glacierBlue.withAlpha(0x04),
              ],
      ).createShader(groupRect);
    canvas.drawRect(groupRect, sheenPaint);

    final volumePaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const <double>[0.0, 0.36, 0.72, 1.0],
        colors: _isDark
            ? <Color>[
                AppColors.pureWhite.withAlpha(0x12),
                AppColors.pureWhite.withAlpha(0x00),
                Colors.black.withAlpha(0x00),
                Colors.black.withAlpha(0x1E),
              ]
            : <Color>[
                AppColors.pureWhite.withAlpha(0x28),
                AppColors.pureWhite.withAlpha(0x00),
                AppColors.deepMidnightBlue.withAlpha(0x00),
                AppColors.deepMidnightBlue.withAlpha(0x12),
              ],
      ).createShader(groupRect);
    canvas.drawRect(groupRect, volumePaint);

    final activeShader = _noiseShader;
    if (activeShader != null) {
      final noisePaint = Paint()
        ..shader = activeShader
        ..color = _isDark
            ? AppColors.darkAccentMist.withAlpha(0x08)
            : AppColors.electricCobalt.withAlpha(0x0A)
        ..blendMode = BlendMode.srcOver;
      canvas.drawRect(groupRect, noisePaint);
    }

    canvas.restore();

    // 3. Fin contour + biseau lumineux sur chaque carte
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = _isDark
          ? AppColors.pureWhite.withAlpha(0x14)
          : AppColors.deepMidnightBlue.withAlpha(0x14);
    final bevelPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: const <double>[0.0, 0.48, 1.0],
        colors: _isDark
            ? <Color>[
                AppColors.pureWhite.withAlpha(0x20),
                AppColors.pureWhite.withAlpha(0x00),
                Colors.black.withAlpha(0x28),
              ]
            : <Color>[
                AppColors.pureWhite.withAlpha(0xAA),
                AppColors.pureWhite.withAlpha(0x00),
                AppColors.deepMidnightBlue.withAlpha(0x14),
              ],
      ).createShader(groupRect);
    for (final rrect in tileRRects) {
      canvas.drawRRect(rrect.deflate(0.4), borderPaint);
      canvas.drawRRect(rrect.deflate(1.0), bevelPaint);
    }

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
