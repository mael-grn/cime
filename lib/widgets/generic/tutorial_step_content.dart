// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/models/tutorial_step.dart';

/// Bloc texte explicatif animé d'une étape de tutoriel :
/// - Support d'icônes intégrées via des jetons `{clé}`
/// - Défilement fluide avec fondu très progressif en bas jusqu'à légèrement
///   sous le bouton lorsque le texte dépasse.
final class TutorialStepContent extends StatefulWidget {
  const TutorialStepContent({
    super.key,
    required this.step,
    required this.stepIndex,
    required this.textColor,
    required this.maxHeight,
    required this.bottomOverlapPadding,
  });

  final TutorialStep step;
  final int stepIndex;
  final Color textColor;
  final double maxHeight;
  final double bottomOverlapPadding;

  @override
  State<TutorialStepContent> createState() => _TutorialStepContentState();
}

final class _TutorialStepContentState extends State<TutorialStepContent> {
  static final RegExp _tokenRegex = RegExp(r'\{([a-zA-Z0-9_]+)\}');

  final ScrollController _scrollController = ScrollController();
  bool _canScrollUp = false;
  bool _canScrollDown = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateScrollFades);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollFades());
  }

  @override
  void didUpdateWidget(covariant TutorialStepContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.stepIndex != widget.stepIndex) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateScrollFades());
    }
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_updateScrollFades)
      ..dispose();
    super.dispose();
  }

  void _updateScrollFades() {
    if (!mounted || !_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final up = pos.pixels > 2.0;
    final down = pos.maxScrollExtent > 2.0 && pos.pixels < pos.maxScrollExtent - 2.0;
    if (up != _canScrollUp || down != _canScrollDown) {
      setState(() {
        _canScrollUp = up;
        _canScrollDown = down;
      });
    }
  }

  List<InlineSpan> _buildSpans(TutorialStep step, Color textColor) {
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
              padding: const EdgeInsets.symmetric(horizontal: 2.5),
              child: Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: textColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(5.5),
                ),
                child: Icon(icon, size: 14, color: textColor),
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
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      child: ShaderMask(
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: <Color>[
            _canScrollUp ? Colors.transparent : Colors.white,
            Colors.white,
            Colors.white,
            _canScrollDown ? Colors.transparent : Colors.white,
          ],
          stops: const <double>[0.0, 0.10, 0.48, 1.0],
        ).createShader(bounds),
        blendMode: BlendMode.dstIn,
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            _updateScrollFades();
            return false;
          },
          child: SingleChildScrollView(
            controller: _scrollController,
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              6,
              0,
              6,
              widget.bottomOverlapPadding,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 340),
              reverseDuration: const Duration(milliseconds: 180),
              switchInCurve: AppAnimations.appleCurve,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final isIncoming =
                    child.key == ValueKey<int>(widget.stepIndex);
                final slide = Tween<Offset>(
                  begin: isIncoming
                      ? const Offset(0.12, 0)
                      : const Offset(-0.08, 0),
                  end: Offset.zero,
                ).animate(animation);
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(position: slide, child: child),
                );
              },
              child: Text.rich(
                TextSpan(
                  children: _buildSpans(widget.step, widget.textColor),
                ),
                key: ValueKey<int>(widget.stepIndex),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  height: 1.48,
                  color: widget.textColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
