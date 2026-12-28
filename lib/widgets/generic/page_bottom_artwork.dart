// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/enums/app_color_palette.dart';

/// Bandeau visuel PNG de bas de page (collé bord à bord entre les pages pendant le glissé).
/// Applique un léger décalage vertical décalé + flou progressif sans aucun voile sur la transparence.
final class PageBottomArtwork extends StatefulWidget {
  const PageBottomArtwork({
    super.key,
    required this.tab,
    required this.assetPath,
    this.darkAssetPath,
  });

  final AppTab tab;
  final String assetPath;
  final String? darkAssetPath;

  @override
  State<PageBottomArtwork> createState() => _PageBottomArtworkState();
}

final class _PageBottomArtworkState extends State<PageBottomArtwork>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  NavigationController? _nav;
  bool _wasActive = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: 1.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nav = AppScope.of(context).navigationController;
    if (_nav != nav) {
      _nav?.removeListener(_onNavChanged);
      _nav = nav;
      _wasActive = nav.currentTab == widget.tab;
      nav.addListener(_onNavChanged);
    }
  }

  void _onNavChanged() {
    final nav = _nav;
    if (nav == null || !mounted) return;
    final isNowActive = nav.currentTab == widget.tab;
    if (isNowActive && !_wasActive) {
      _controller.forward(from: 0.0);
    }
    _wasActive = isNowActive;
  }

  @override
  void dispose() {
    _nav?.removeListener(_onNavChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeController = AppScope.of(context).themeController;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) {
        if (themeController.colorPalette != AppColorPalette.glacier) {
          return const SizedBox.shrink();
        }
        return SizedBox(
          width: double.infinity,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final delayedT = const Interval(
                0.08,
                1.0,
                curve: AppAnimations.appleCurve,
              ).transform(_controller.value);

              // Décalage vertical décalé (dx = 0 pour garder les images collées bord à bord)
              final dy = (1.0 - delayedT) * 14.0;
              final blurSigma = math.sin(delayedT * math.pi) * 8.0;

              final darkPath = widget.darkAssetPath;
              final useDedicatedDark = isDark && darkPath != null;
              Widget artwork = Image.asset(
                useDedicatedDark ? darkPath : widget.assetPath,
                fit: BoxFit.fitWidth,
                alignment: Alignment.bottomCenter,
                width: double.infinity,
                filterQuality: FilterQuality.high,
              );

              if (blurSigma > 0.25) {
                artwork = ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(
                    sigmaX: blurSigma,
                    sigmaY: blurSigma,
                    tileMode: ui.TileMode.decal,
                  ),
                  child: artwork,
                );
              }

              return Transform.translate(
                offset: Offset(0, dy),
                child: artwork,
              );
            },
          ),
        );
      },
    );
  }
}
