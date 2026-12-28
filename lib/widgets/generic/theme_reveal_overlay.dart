// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/theme_controller.dart';
import 'package:cime/enums/app_color_palette.dart';

/// Enveloppe l'application (via `MaterialApp.builder`) afin d'animer chaque
/// changement de thème ou de palette par un simple fondu propre (`260 ms`).
final class ThemeRevealOverlay extends StatefulWidget {
  const ThemeRevealOverlay({
    super.key,
    required this.themeController,
    required this.child,
  });

  final ThemeController themeController;
  final Widget child;

  /// Change le thème avec un simple fondu.
  static Future<void> changeTheme(
    BuildContext context,
    ThemeMode mode,
  ) async {
    final state = context.findAncestorStateOfType<_ThemeRevealOverlayState>();
    if (state != null) {
      await state._changeTheme(mode);
    }
  }

  /// Change la palette de couleurs avec un simple fondu.
  static Future<void> changeColorPalette(
    BuildContext context,
    AppColorPalette palette,
  ) async {
    final state = context.findAncestorStateOfType<_ThemeRevealOverlayState>();
    if (state != null) {
      await state._changeColorPalette(palette);
    }
  }

  @override
  State<ThemeRevealOverlay> createState() => _ThemeRevealOverlayState();
}

final class _ThemeRevealOverlayState extends State<ThemeRevealOverlay>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boundaryKey = GlobalKey();
  late final AnimationController _controller;
  ui.Image? _snapshot;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _clearSnapshot();
        }
      });
  }

  void _clearSnapshot() {
    final old = _snapshot;
    if (old == null) return;
    _snapshot = null;
    if (mounted) {
      setState(() {});
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  Future<void> _changeTheme(ThemeMode mode) async {
    if (widget.themeController.themeMode == mode) return;
    await _runFade(() => widget.themeController.setThemeMode(mode));
  }

  Future<void> _changeColorPalette(AppColorPalette palette) async {
    if (widget.themeController.colorPalette == palette) return;
    await _runFade(() => widget.themeController.setColorPalette(palette));
  }

  Future<void> _runFade(VoidCallback applyChange) async {
    ui.Image? captured;
    try {
      final renderObj = _boundaryKey.currentContext?.findRenderObject();
      if (renderObj is RenderRepaintBoundary) {
        final dpr = MediaQuery.devicePixelRatioOf(context).clamp(1.0, 1.25);
        captured = await renderObj.toImage(pixelRatio: dpr);
      }
    } catch (_) {
      captured = null;
    }

    if (!mounted) {
      captured?.dispose();
      return;
    }

    if (captured == null) {
      applyChange();
      return;
    }

    final previous = _snapshot;
    _controller.stop();
    setState(() => _snapshot = captured);
    if (previous != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
    }

    applyChange();
    _controller.forward(from: 0.0);
  }

  @override
  void dispose() {
    _controller.dispose();
    _snapshot?.dispose();
    _snapshot = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        RepaintBoundary(
          key: _boundaryKey,
          child: widget.child,
        ),
        if (_snapshot != null)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final img = _snapshot;
                  if (img == null) return const SizedBox.shrink();
                  final opacity = (1.0 -
                          Curves.easeOutCubic.transform(
                            _controller.value.clamp(0.0, 1.0),
                          ))
                      .clamp(0.0, 1.0);
                  if (opacity <= 0.005) return const SizedBox.shrink();
                  return Opacity(
                    opacity: opacity,
                    child: RawImage(
                      image: img,
                      fit: BoxFit.fill,
                      filterQuality: FilterQuality.low,
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}
