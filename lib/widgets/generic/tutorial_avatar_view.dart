// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/enums/tutorial_avatar.dart';

/// Avatar animé du tutoriel : flottement subtil au repos et transition
/// expressive (rebond + fondu + glissement) entre deux expressions.
final class TutorialAvatarView extends StatefulWidget {
  const TutorialAvatarView({
    super.key,
    required this.avatar,
    required this.size,
  });

  final TutorialAvatar avatar;
  final double size;

  @override
  State<TutorialAvatarView> createState() => _TutorialAvatarViewState();
}

final class _TutorialAvatarViewState extends State<TutorialAvatarView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _floatController;
  late final Animation<double> _floatOffset;

  @override
  void initState() {
    super.initState();
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat(reverse: true);
    _floatOffset = Tween<double>(begin: 2.5, end: -3.5).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOutSine),
    );
  }

  @override
  void dispose() {
    _floatController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _floatOffset,
      builder: (context, child) {
        return Transform.translate(
          offset: Offset(0, _floatOffset.value),
          child: child,
        );
      },
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          reverseDuration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            final isIncoming = child.key == ValueKey<TutorialAvatar>(widget.avatar);
            final slide = Tween<Offset>(
              begin: isIncoming
                  ? const Offset(0, 0.08)
                  : const Offset(0, -0.05),
              end: Offset.zero,
            ).animate(animation);
            final scale = Tween<double>(
              begin: isIncoming ? 0.84 : 0.92,
              end: 1.0,
            ).animate(animation);
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: const Interval(0.0, 0.75, curve: Curves.easeOut),
              ),
              child: SlideTransition(
                position: slide,
                child: ScaleTransition(scale: scale, child: child),
              ),
            );
          },
          child: Image.asset(
            widget.avatar.assetPath,
            key: ValueKey<TutorialAvatar>(widget.avatar),
            width: widget.size,
            height: widget.size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
          ),
        ),
      ),
    );
  }
}
