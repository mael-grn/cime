// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/models/tutorial_step.dart';

/// Bloc texte animé d'une étape de tutoriel : titre facultatif + explication
/// avec support d'icônes intégrées via des jetons `{clé}`.
final class TutorialStepContent extends StatelessWidget {
  const TutorialStepContent({
    super.key,
    required this.step,
    required this.stepIndex,
    required this.textColor,
  });

  final TutorialStep step;
  final int stepIndex;
  final Color textColor;

  static final RegExp _tokenRegex = RegExp(r'\{([a-zA-Z0-9_]+)\}');

  List<InlineSpan> _buildSpans() {
    final text = step.text;
    if (step.icons.isEmpty || !text.contains('{')) {
      return <InlineSpan>[TextSpan(text: text)];
    }

    final spans = <InlineSpan>[];
    var cursor = 0;
    for (final match in _tokenRegex.allMatches(text)) {
      if (match.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, match.start)));
      }
      final key = match.group(1);
      final icon = key != null ? step.icons[key] : null;
      if (icon != null) {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: textColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, size: 15, color: textColor),
              ),
            ),
          ),
        );
      } else {
        spans.add(TextSpan(text: match.group(0)));
      }
      cursor = match.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final title = step.title?.trim();
    final hasTitle = title != null && title.isNotEmpty;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      reverseDuration: const Duration(milliseconds: 180),
      switchInCurve: AppAnimations.appleCurve,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final isIncoming = child.key == ValueKey<int>(stepIndex);
        final slide = Tween<Offset>(
          begin: isIncoming ? const Offset(0.08, 0) : const Offset(-0.08, 0),
          end: Offset.zero,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(position: slide, child: child),
        );
      },
      child: Column(
        key: ValueKey<int>(stepIndex),
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (hasTitle) ...<Widget>[
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.3,
                height: 1.2,
                color: textColor,
              ),
            ),
            const SizedBox(height: 6),
          ],
          Text.rich(
            TextSpan(children: _buildSpans()),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              height: 1.45,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}
