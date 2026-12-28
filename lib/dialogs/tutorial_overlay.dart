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

/// Superposition de tutoriel contextuel plein-largeur ancrée en bas d'écran :
/// - Aucun conteneur ni forme distincte : uniquement un fondu vertical
///   opaque (bas) → transparent (haut) limité à la moitié inférieure de l'écran.
/// - Avatar expressif au-dessus, texte explicatif neutre sans titre,
///   bouton pilule « Suivant » (multi-étapes) ou « Compris » (dernière étape).
final class TutorialOverlay {
  const TutorialOverlay._();

  /// Affiche le tutoriel uniquement si [tutorialId] n'a pas encore été vu,
  /// puis le marque comme vu à la fermeture.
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

  /// Affiche directement la superposition de tutoriel pour [steps].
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
        transitionDuration: const Duration(milliseconds: 520),
        reverseTransitionDuration: const Duration(milliseconds: 280),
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
  int _stepIndex = 0;
  bool _precached = false;

  bool get _isLastStep => _stepIndex >= widget.steps.length - 1;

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
    setState(() => _stepIndex++);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = AppColors.scaffoldBg(isDark);
    final textColor = AppColors.primaryText(isDark);
    final screenHeight = MediaQuery.sizeOf(context).height;
    final halfHeight = screenHeight * 0.5;
    final avatarSize = (halfHeight * 0.34).clamp(96.0, 160.0);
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
            double curve(double start, double end, Curve c) => rev
                ? Curves.easeInCubic.transform(v)
                : Interval(start, end, curve: c).transform(v);

            final backdropT = curve(0.0, 0.65, Curves.easeOutCubic);
            final avatarT = curve(0.14, 0.82, Curves.easeOutBack);
            final avatarFade = curve(0.14, 0.58, Curves.easeOut);
            final textT = curve(0.28, 0.90, AppAnimations.appleCurve);
            final buttonT = curve(0.38, 1.0, AppAnimations.appleCurve);

            return Stack(
              fit: StackFit.expand,
              children: <Widget>[
                const ModalBarrier(dismissible: false, color: Colors.transparent),
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Opacity(
                    opacity: backdropT.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, (1.0 - backdropT) * 32.0),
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
                            stops: const <double>[0.0, 0.48, 0.76, 1.0],
                          ),
                        ),
                        child: SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppDimensions.screenMargin,
                              0,
                              AppDimensions.screenMargin,
                              18,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: <Widget>[
                                Opacity(
                                  opacity: avatarFade.clamp(0.0, 1.0),
                                  child: Transform.translate(
                                    offset: Offset(0, (1.0 - avatarT) * 26.0),
                                    child: Transform.scale(
                                      scale: 0.80 + 0.20 * avatarT,
                                      child: TutorialAvatarView(
                                        avatar: step.avatar,
                                        size: avatarSize,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Flexible(
                                  child: Opacity(
                                    opacity: textT.clamp(0.0, 1.0),
                                    child: Transform.translate(
                                      offset: Offset(0, (1.0 - textT) * 18.0),
                                      child: SingleChildScrollView(
                                        physics: const BouncingScrollPhysics(),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                        ),
                                        child: AnimatedSwitcher(
                                          duration:
                                              const Duration(milliseconds: 300),
                                          reverseDuration:
                                              const Duration(milliseconds: 180),
                                          switchInCurve:
                                              AppAnimations.appleCurve,
                                          switchOutCurve: Curves.easeInCubic,
                                          transitionBuilder:
                                              (child, animation) {
                                            final isIncoming = child.key ==
                                                ValueKey<int>(_stepIndex);
                                            final slide = Tween<Offset>(
                                              begin: isIncoming
                                                  ? const Offset(0.08, 0)
                                                  : const Offset(-0.08, 0),
                                              end: Offset.zero,
                                            ).animate(animation);
                                            return FadeTransition(
                                              opacity: animation,
                                              child: SlideTransition(
                                                position: slide,
                                                child: child,
                                              ),
                                            );
                                          },
                                          child: Text(
                                            step.text,
                                            key: ValueKey<int>(_stepIndex),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w500,
                                              height: 1.45,
                                              color: textColor,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Opacity(
                                  opacity: buttonT.clamp(0.0, 1.0),
                                  child: Transform.translate(
                                    offset: Offset(0, (1.0 - buttonT) * 20.0),
                                    child: CimePillButton(
                                      variant: CimeButtonVariant.primary,
                                      onPressed: _onPrimaryPressed,
                                      child: AnimatedSwitcher(
                                        duration:
                                            const Duration(milliseconds: 220),
                                        switchInCurve: AppAnimations.appleCurve,
                                        switchOutCurve: Curves.easeInCubic,
                                        child: Text(
                                          _isLastStep ? 'Compris' : 'Suivant',
                                          key: ValueKey<bool>(_isLastStep),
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
