// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:material_ui/material_ui.dart';

/// Transition séquentielle de barre inférieure (scale 0 ↔ 1 vers le bas) :
/// - Disparaît immédiatement vers le bas jusqu'à `scale = 0.0`
/// - Apparaît après un léger délai (`appearDelay`) pour que les deux barres
///   s'enchaînent l'une après l'autre sans se chevaucher.
final class CimeDockSwapTransition extends StatefulWidget {
  const CimeDockSwapTransition({
    super.key,
    required this.visible,
    required this.child,
    this.appearDelay = const Duration(milliseconds: 170),
  });

  final bool visible;
  final Widget child;
  final Duration appearDelay;

  @override
  State<CimeDockSwapTransition> createState() => _CimeDockSwapTransitionState();
}

final class _CimeDockSwapTransitionState extends State<CimeDockSwapTransition>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _anim;
  Timer? _delayTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      reverseDuration: const Duration(milliseconds: 210),
      value: widget.visible ? 1.0 : 0.0,
    );
    _anim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutExpo,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didUpdateWidget(covariant CimeDockSwapTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible == widget.visible) return;
    _delayTimer?.cancel();
    if (widget.visible) {
      _delayTimer = Timer(widget.appearDelay, () {
        if (mounted && widget.visible) {
          _controller.forward();
        }
      });
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !widget.visible,
      child: AnimatedBuilder(
        animation: _anim,
        child: widget.child,
        builder: (context, child) {
          final t = _anim.value.clamp(0.0, 1.0);
          if (t <= 0.001) return const SizedBox.shrink();
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, 44.0 * (1.0 - t)),
              child: Transform.scale(
                scale: t,
                alignment: Alignment.bottomCenter,
                child: child,
              ),
            ),
          );
        },
      ),
    );
  }
}
