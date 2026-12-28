// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';

/// Pilule de notification Material 3 Expressive ancrée en bas d'écran,
/// colorée avec la teinte active de l'application (`DeepBlueRelief`),
/// sans ombre portée et animée en jaillissement/repli depuis le bas.
final class CimeToast {
  const CimeToast._();

  static OverlayEntry? _activeEntry;
  static VoidCallback? _dismissActive;

  static void show(
    BuildContext context,
    String message, {
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(milliseconds: 2600),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _removeImmediately();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _CimeToastView(
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
        duration: duration,
        onRegisterDismiss: (fn) => _dismissActive = fn,
        onDismissed: () {
          if (_activeEntry == entry) {
            _activeEntry = null;
            _dismissActive = null;
          }
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _activeEntry = entry;
    overlay.insert(entry);
  }

  static void dismiss() => _dismissActive?.call();

  static void _removeImmediately() {
    _dismissActive = null;
    final previous = _activeEntry;
    _activeEntry = null;
    if (previous != null && previous.mounted) {
      previous.remove();
    }
  }
}

final class _CimeToastView extends StatefulWidget {
  const _CimeToastView({
    required this.message,
    required this.duration,
    required this.onRegisterDismiss,
    required this.onDismissed,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Duration duration;
  final ValueChanged<VoidCallback> onRegisterDismiss;
  final VoidCallback onDismissed;

  @override
  State<_CimeToastView> createState() => _CimeToastViewState();
}

final class _CimeToastViewState extends State<_CimeToastView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _autoDismissTimer;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      reverseDuration: const Duration(milliseconds: 240),
    );
    widget.onRegisterDismiss(_dismiss);
    _controller.forward();
    _autoDismissTimer = Timer(widget.duration, _dismiss);
  }

  @override
  void dispose() {
    _autoDismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _dismiss() async {
    if (_isDismissing || !mounted) return;
    _isDismissing = true;
    _autoDismissTimer?.cancel();
    await _controller.reverse();
    if (mounted) widget.onDismissed();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = DeepBlueRelief.colorFor(isDark);
    final actionLabel = widget.actionLabel;
    final onAction = widget.onAction;

    return Positioned(
      left: AppDimensions.screenMargin,
      right: AppDimensions.screenMargin,
      bottom: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final v = _controller.value;
                final rev = _controller.status == AnimationStatus.reverse;
                final motionT = rev
                    ? Curves.easeInCubic.transform(v)
                    : Curves.easeOutBack.transform(v);
                final fadeT = rev
                    ? Curves.easeInCubic.transform(v)
                    : const Interval(0.0, 0.45, curve: Curves.easeOut)
                        .transform(v);
                return Opacity(
                  opacity: fadeT.clamp(0.0, 1.0),
                  child: Transform.translate(
                    offset: Offset(0, (1.0 - motionT) * 44.0),
                    child: Transform.scale(
                      scale: (rev ? 0.92 + 0.08 * motionT : 0.86 + 0.14 * motionT),
                      child: child,
                    ),
                  ),
                );
              },
              child: GestureDetector(
                onTap: _dismiss,
                onVerticalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) > 120) _dismiss();
                },
                child: Material(
                  type: MaterialType.transparency,
                  child: Container(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      actionLabel != null && onAction != null ? 10 : 20,
                      12,
                    ),
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: BorderRadius.circular(
                        AppDimensions.pillRadius,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            widget.message,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                              color: AppColors.pureWhite,
                            ),
                          ),
                        ),
                        if (actionLabel != null && onAction != null) ...<Widget>[
                          const SizedBox(width: 10),
                          GestureDetector(
                            onTap: () {
                              CimeHaptics.light();
                              _dismiss();
                              onAction();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.pureWhite.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(
                                  AppDimensions.pillRadius,
                                ),
                              ),
                              child: Text(
                                actionLabel,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.3,
                                  color: AppColors.pureWhite,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
