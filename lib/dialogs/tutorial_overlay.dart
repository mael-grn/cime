// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/models/tutorial_step.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/generic/tutorial_avatar_view.dart';
import 'package:cime/widgets/generic/tutorial_step_content.dart';

/// Superposition de tutoriel contextuel plein-largeur ancrée en bas d'écran :
/// - Arrière-plan uniquement en fondu opaque (bas) → transparent (haut) sur la
///   moitié inférieure de l'écran, sans forme de conteneur.
/// - Grande illustration (pouvant dépasser la moitié de l'écran) avec fondu
///   court en bas, texte explicatif défilable avec fondu progressif jusqu'à
///   légèrement sous le bouton, et animations chorégraphiées depuis le bas.
final class TutorialOverlay {
  const TutorialOverlay._();

  static Future<void> showIfNeeded(
    BuildContext context, {
    required String tutorialId,
    required List<TutorialStep> steps,
  }) async {
    if (steps.isEmpty) return;
    final settings = AppScope.of(context).settingsController;
    if (settings.hasSeenTutorial(tutorialId)) return;
    await show(context, steps: steps);
    settings.markTutorialSeen(tutorialId);
  }

  static Future<void> show(
    BuildContext context, {
    required List<TutorialStep> steps,
  }) {
    if (steps.isEmpty) return Future<void>.value();
    return Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 580),
        reverseTransitionDuration: const Duration(milliseconds: 340),
        pageBuilder: (context, animation, _) => _TutorialOverlayBody(
          steps: steps,
          routeAnimation: animation,
        ),
      ),
    );
  }
}

final class _TutorialOverlayBody extends StatefulWidget {
  const _TutorialOverlayBody({
    required this.steps,
    required this.routeAnimation,
  });

  final List<TutorialStep> steps;
  final Animation<double> routeAnimation;

  @override
  State<_TutorialOverlayBody> createState() => _TutorialOverlayBodyState();
}

final class _TutorialOverlayBodyState extends State<_TutorialOverlayBody> {
  static const double _buttonOverlap = 18.0;

  int _stepIndex = 0;
  bool _precached = false;

  bool get _isLastStep => _stepIndex >= widget.steps.length - 1;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.steps.first.onEnter?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precached = true;
      for (final step in widget.steps) {
        precacheImage(AssetImage(step.avatar.assetPath), context);
      }
    }
  }

  void _onPrimaryPressed() {
    if (_isLastStep) {
      CimeHaptics.medium();
      Navigator.of(context).pop();
      return;
    }
    CimeHaptics.selection();
    final nextIndex = _stepIndex + 1;
    setState(() => _stepIndex = nextIndex);
    widget.steps[nextIndex].onEnter?.call();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = AppColors.scaffoldBg(isDark);
    final textColor = AppColors.primaryText(isDark);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final halfHeight = screenHeight * 0.5;
    final avatarSize = (screenHeight * 0.27).clamp(185.0, 250.0);
    final textMaxHeight = (screenHeight * 0.21).clamp(110.0, 175.0);
    final step = widget.steps[_stepIndex];

    return PopScope(
      canPop: false,
      child: Material(
        type: MaterialType.transparency,
        child: AnimatedBuilder(
          animation: widget.routeAnimation,
          builder: (context, _) {
            final v = widget.routeAnimation.value;
            final rev = widget.routeAnimation.status == AnimationStatus.reverse;

            double forward(double s, double e, Curve c) =>
                Interval(s, e, curve: c).transform(v);
            double reverse(double s, double e) =>
                Interval(s, e, curve: Curves.easeInCubic).transform(v);

            final backdropT =
                rev ? reverse(0.0, 0.72) : forward(0.0, 0.58, Curves.easeOutCubic);
            final avatarT =
                rev ? reverse(0.05, 0.82) : forward(0.05, 0.82, Curves.easeOutBack);
            final avatarFade =
                rev ? reverse(0.05, 0.72) : forward(0.05, 0.40, Curves.easeOut);
            final textT =
                rev ? reverse(0.20, 0.90) : forward(0.18, 0.88, AppAnimations.appleCurve);
            final textFade =
                rev ? reverse(0.20, 0.85) : forward(0.18, 0.55, Curves.easeOut);
            final buttonT =
                rev ? reverse(0.35, 1.0) : forward(0.28, 1.0, Curves.easeOutBack);
            final buttonFade =
                rev ? reverse(0.35, 0.95) : forward(0.28, 0.62, Curves.easeOut);

            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                const ModalBarrier(
                  dismissible: false,
                  color: Colors.transparent,
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Opacity(
                    opacity: backdropT.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, (1.0 - backdropT) * halfHeight * 0.42),
                      child: Container(
                        width: double.infinity,
                        height: halfHeight,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: <Color>[
                              bgColor,
                              bgColor.withValues(alpha: 0.96),
                              bgColor.withValues(alpha: 0.78),
                              bgColor.withValues(alpha: 0.0),
                            ],
                            stops: const <double>[0.0, 0.52, 0.80, 1.0],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppDimensions.screenMargin,
                        0,
                        AppDimensions.screenMargin,
                        18,
                      ),
                      child: Stack(
                        alignment: Alignment.bottomCenter,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppDimensions.buttonHeight - _buttonOverlap,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Opacity(
                                  opacity: avatarFade.clamp(0.0, 1.0),
                                  child: Transform.translate(
                                    offset: Offset(0, (1.0 - avatarT) * 150.0),
                                    child: Transform.scale(
                                      scale: 0.86 + 0.14 * avatarT,
                                      child: TutorialAvatarView(
                                        avatar: step.avatar,
                                        size: avatarSize,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Opacity(
                                  opacity: textFade.clamp(0.0, 1.0),
                                  child: Transform.translate(
                                    offset: Offset(0, (1.0 - textT) * 78.0),
                                    child: TutorialStepContent(
                                      step: step,
                                      stepIndex: _stepIndex,
                                      textColor: textColor,
                                      maxHeight: textMaxHeight,
                                      bottomOverlapPadding:
                                          _buttonOverlap + 16.0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Opacity(
                            opacity: buttonFade.clamp(0.0, 1.0),
                            child: Transform.translate(
                              offset: Offset(0, (1.0 - buttonT) * 60.0),
                              child: Transform.scale(
                                scale: 0.94 + 0.06 * buttonT,
                                child: CimePillButton(
                                  variant: CimeButtonVariant.primary,
                                  onPressed: _onPrimaryPressed,
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 260),
                                    switchInCurve: AppAnimations.appleCurve,
                                    switchOutCurve: Curves.easeInCubic,
                                    transitionBuilder: (child, anim) {
                                      final slide = Tween<Offset>(
                                        begin: const Offset(0, 0.35),
                                        end: Offset.zero,
                                      ).animate(anim);
                                      return FadeTransition(
                                        opacity: anim,
                                        child: SlideTransition(
                                          position: slide,
                                          child: child,
                                        ),
                                      );
                                    },
                                    child: Text(
                                      _isLastStep ? 'Compris' : 'Suivant',
                                      key: ValueKey<bool>(_isLastStep),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
