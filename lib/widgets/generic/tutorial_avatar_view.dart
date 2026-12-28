// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/enums/tutorial_avatar.dart';

/// Avatar du tutoriel avec fondu court vers la transparence tout en bas
/// et transition expressive (jaillissement depuis le bas) entre deux expressions.
final class TutorialAvatarView extends StatelessWidget {
  const TutorialAvatarView({
    super.key,
    required this.avatar,
    required this.size,
  });

  final TutorialAvatar avatar;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: ShaderMask(
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            Colors.white,
            Colors.white,
            Colors.transparent,
          ],
          stops: <double>[0.0, 0.84, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          reverseDuration: const Duration(milliseconds: 190),
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) {
            final isIncoming = child.key == ValueKey<TutorialAvatar>(avatar);
            final slide = Tween<Offset>(
              begin: isIncoming
                  ? const Offset(0, 0.14)
                  : const Offset(0, 0.06),
              end: Offset.zero,
            ).animate(animation);
            final scale = Tween<double>(
              begin: isIncoming ? 0.88 : 0.92,
              end: 1.0,
            ).animate(animation);
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: const Interval(0.0, 0.7, curve: Curves.easeOut),
              ),
              child: SlideTransition(
                position: slide,
                child: ScaleTransition(scale: scale, child: child),
              ),
            );
          },
          child: Image.asset(
            avatar.assetPath,
            key: ValueKey<TutorialAvatar>(avatar),
            width: size,
            height: size,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            gaplessPlayback: true,
          ),
        ),
      ),
    );
  }
}
