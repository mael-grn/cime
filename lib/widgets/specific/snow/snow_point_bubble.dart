// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_loader.dart';
import 'package:cime/widgets/generic/cime_press_darken.dart';
import 'package:cime/widgets/generic/deep_blue_relief.dart';
import 'package:cime/widgets/generic/frosted_glass_surface.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Bulle callout verre dépoli bruité ancrée sur le point exact d'appui long,
/// avec animation d'ouverture/fermeture déployée depuis la pointe arrondie.
final class SnowPointBubble extends StatefulWidget {
  const SnowPointBubble({
    super.key,
    required this.estimate,
    required this.loadingLocation,
    required this.onDismiss,
    this.isDepthLoading = false,
    this.showAnchorDot = true,
    this.pointTitle,
    this.onOpenAnalysis,
    this.onOpenRiskEvaluation,
    this.onOpenInCarnet,
    this.onSavePoint,
  });

  final SnowPointEstimate? estimate;
  final ({double lat, double lng})? loadingLocation;
  final VoidCallback onDismiss;
  final bool isDepthLoading;
  final bool showAnchorDot;
  final String? pointTitle;
  final VoidCallback? onOpenAnalysis;
  final VoidCallback? onOpenRiskEvaluation;
  final VoidCallback? onOpenInCarnet;
  final VoidCallback? onSavePoint;

  static const double markerWidth = 248.0;
  static const double markerHeight = 660.0;

  @override
  State<SnowPointBubble> createState() => _SnowPointBubbleState();
}

final class _SnowPointBubbleState extends State<SnowPointBubble>
    with SingleTickerProviderStateMixin {
  static const Duration _openDuration = Duration(milliseconds: 420);
  static const Duration _closeDuration = Duration(milliseconds: 280);
  static const Curve _springCurve = AppAnimations.appleCurve;
  static const Curve _collapseCurve = AppAnimations.appleReverseCurve;

  late final AnimationController _anim;
  late final Animation<double> _dotScale;
  late final Animation<double> _bubbleScale;
  late final Animation<double> _bubbleOpacity;
  late final Animation<double> _bubbleOffsetY;
  late final Animation<double> _contentOpacity;

  SnowPointEstimate? _rendered;
  ({double lat, double lng})? _activeAnchor;
  ui.Image? _noiseImage;

  ({double lat, double lng})? get _widgetAnchor {
    final est = widget.estimate;
    if (est != null) return (lat: est.lat, lng: est.lng);
    return widget.loadingLocation;
  }

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: _openDuration,
      reverseDuration: _closeDuration,
    );

    _dotScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _anim,
        curve: const Interval(0.0, 0.42, curve: _springCurve),
        reverseCurve: const Interval(0.45, 1.0, curve: Curves.easeIn),
      ),
    );

    _bubbleScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _anim,
        curve: const Interval(0.12, 0.92, curve: _springCurve),
        reverseCurve: const Interval(0.0, 0.95, curve: _collapseCurve),
      ),
    );
    _bubbleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _anim,
        curve: const Interval(0.12, 0.52, curve: Curves.easeOut),
        reverseCurve: const Interval(0.0, 0.85, curve: Curves.easeIn),
      ),
    );
    _bubbleOffsetY = Tween<double>(begin: 18.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _anim,
        curve: const Interval(0.12, 0.92, curve: _springCurve),
        reverseCurve: const Interval(0.0, 0.95, curve: _collapseCurve),
      ),
    );
    _contentOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _anim,
        curve: const Interval(0.38, 1.0, curve: Curves.easeOut),
        reverseCurve: const Interval(0.35, 1.0, curve: Curves.easeIn),
      ),
    );

    final cachedNoise = NoiseTextureCache.cached;
    if (cachedNoise != null) {
      _noiseImage = cachedNoise;
    } else {
      NoiseTextureCache.load().then((img) {
        if (mounted) setState(() => _noiseImage = img);
      });
    }

    final initialAnchor = _widgetAnchor;
    if (initialAnchor != null) {
      _activeAnchor = initialAnchor;
      _rendered = widget.estimate;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _widgetAnchor != null) {
          _anim.forward(from: 0.0);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant SnowPointBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextAnchor = _widgetAnchor;
    if (nextAnchor != null) {
      final isNewPoint = _activeAnchor == null ||
          _activeAnchor?.lat != nextAnchor.lat ||
          _activeAnchor?.lng != nextAnchor.lng;
      _activeAnchor = nextAnchor;
      _rendered = widget.estimate;
      if (isNewPoint) {
        _anim.forward(from: 0.0);
      } else if (_anim.status != AnimationStatus.forward &&
          _anim.status != AnimationStatus.completed) {
        _anim.forward();
      }
    } else if (_activeAnchor != null) {
      _anim.reverse().then((_) {
        if (mounted && _widgetAnchor == null) {
          setState(() {
            _activeAnchor = null;
            _rendered = null;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  String _formatCoords(double lat, double lng) {
    final ns = lat >= 0 ? 'N' : 'S';
    final ew = lng >= 0 ? 'E' : 'O';
    return '${lat.abs().toStringAsFixed(4)}° $ns, ${lng.abs().toStringAsFixed(4)}° $ew';
  }

  @override
  Widget build(BuildContext context) {
    if (_activeAnchor == null) return const SizedBox.shrink();

    final estimate = _rendered;
    final isLoading = estimate == null;

    String depthText = '';
    String elevationText = '';
    String slopeText = '';
    String aspectText = '';
    String coordsText = '';

    if (estimate != null) {
      final profile = estimate.profile;
      final hasSnow = !widget.isDepthLoading && profile.depthCm >= 5.0;
      depthText = hasSnow ? '~${profile.depthCm.round()} cm' : '< 5 cm';

      elevationText = '${estimate.elevationM.round()} m';
      slopeText = '${estimate.slopeDeg.round()}°';
      aspectText = estimate.aspectCardinal;
      coordsText = _formatCoords(estimate.lat, estimate.lng);
    }

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final dotS = _dotScale.value.clamp(0.0, 1.5);
        final bubS = _bubbleScale.value.clamp(0.0, 1.5);
        final bubOp = _bubbleOpacity.value.clamp(0.0, 1.0);

        return SizedBox(
          width: SnowPointBubble.markerWidth,
          height: SnowPointBubble.markerHeight,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: <Widget>[
              // Point d'ancrage exact sur la carte (masqué sur la position GPS).
              if (widget.showAnchorDot)
                Transform.scale(
                  scale: dotS,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: AppColors.inkBlack,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.pureWhite, width: 2.5),
                    ),
                  ),
                ),
              // Bulle callout déployée depuis la pointe vers le haut.
              if (bubOp > 0.01 && bubS > 0.01)
                Positioned(
                  bottom: SnowPointBubble.markerHeight / 2 + 10,
                  child: Opacity(
                    opacity: bubOp,
                    child: Transform.translate(
                      offset: Offset(0, _bubbleOffsetY.value),
                      child: Transform.scale(
                        scale: bubS,
                        alignment: Alignment.bottomCenter,
                        child: _BubbleCard(
                          isLoading: isLoading,
                          isDepthLoading: widget.isDepthLoading,
                          isOfflinePack: _rendered?.isOfflinePack ?? false,
                          pointTitle: widget.pointTitle,
                          depthText: depthText,
                          elevationText: elevationText,
                          slopeText: slopeText,
                          aspectText: aspectText,
                          coordsText: coordsText,
                          noiseImage: _noiseImage,
                          contentOpacity: _contentOpacity.value.clamp(0.0, 1.0),
                          onDismiss: widget.onDismiss,
                          onOpenAnalysis: widget.onOpenAnalysis,
                          onOpenRiskEvaluation: widget.onOpenRiskEvaluation,
                          onOpenInCarnet: widget.onOpenInCarnet,
                          onSavePoint: widget.onSavePoint,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

final class _BubbleCard extends StatelessWidget {
  const _BubbleCard({
    required this.isLoading,
    required this.isDepthLoading,
    required this.isOfflinePack,
    required this.pointTitle,
    required this.depthText,
    required this.elevationText,
    required this.slopeText,
    required this.aspectText,
    required this.coordsText,
    required this.noiseImage,
    required this.contentOpacity,
    required this.onDismiss,
    required this.onOpenAnalysis,
    required this.onOpenRiskEvaluation,
    required this.onOpenInCarnet,
    required this.onSavePoint,
  });

  static const double _radius = 24.0;
  static const double _pointerWidth = 28.0;
  static const double _pointerHeight = 14.0;

  final bool isLoading;
  final bool isDepthLoading;
  final bool isOfflinePack;
  final String? pointTitle;
  final String depthText;
  final String elevationText;
  final String slopeText;
  final String aspectText;
  final String coordsText;
  final ui.Image? noiseImage;
  final double contentOpacity;
  final VoidCallback onDismiss;
  final VoidCallback? onOpenAnalysis;
  final VoidCallback? onOpenRiskEvaluation;
  final VoidCallback? onOpenInCarnet;
  final VoidCallback? onSavePoint;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    final accentText = primaryText;
    final mutedText = isDark
        ? AppColors.snowWhite.withAlpha(0x99)
        : AppColors.inkBlack.withAlpha(0x99);
    const clipper = _SpeechBubbleClipper(
      radius: _radius,
      pointerWidth: _pointerWidth,
      pointerHeight: _pointerHeight,
    );

    final Widget bubbleBody = CustomPaint(
      painter: _BubbleGlassPainter(
        noiseImage: noiseImage,
        clipper: clipper,
        isDark: isDark,
      ),
      child: AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: AppAnimations.appleCurve,
            alignment: Alignment.bottomCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: isLoading
                  ? SizedBox(
                      key: const ValueKey<String>('loading'),
                      width: 112,
                      height: 70 + _pointerHeight,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: _pointerHeight),
                        child: Center(
                          child: CimeLoader(
                            size: 28,
                            color: primaryText,
                          ),
                        ),
                      ),
                    )
                  : SizedBox(
                      key: const ValueKey<String>('content'),
                      width: 240,
                      child: Opacity(
                        opacity: contentOpacity,
                        child: Stack(
                          children: <Widget>[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                18,
                                16,
                                16,
                                15 + _pointerHeight,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                if ((pointTitle ?? '').isNotEmpty) ...<Widget>[
                  Padding(
                    padding: const EdgeInsets.only(right: 40),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.place_rounded,
                          size: 14,
                          color: accentText,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            pointTitle ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: accentText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                Padding(
                  padding: EdgeInsets.only(
                    right: (pointTitle ?? '').isNotEmpty ? 0 : 40,
                  ),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    layoutBuilder: (currentChild, previousChildren) {
                      return Stack(
                        alignment: Alignment.centerLeft,
                        children: <Widget>[
                          ...previousChildren,
                          ?currentChild,
                        ],
                      );
                    },
                    child: isDepthLoading
                        ? SizedBox(
                            key: const ValueKey<String>('depth_loading'),
                            height: 24,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: CimeLoader(
                                size: 18,
                                color: primaryText,
                              ),
                            ),
                          )
                        : Row(
                            key: ValueKey<String>(
                              '$depthText|$isOfflinePack',
                            ),
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                depthText,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.5,
                                  height: 1.1,
                                  color: primaryText,
                                ),
                              ),
                              if (isOfflinePack) ...<Widget>[
                                const SizedBox(width: 7),
                                Icon(
                                  Icons.offline_pin_rounded,
                                  size: 20,
                                  color: primaryText,
                                ),
                              ],
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    _MetricColumn(label: 'ALT', value: elevationText),
                    _MetricColumn(label: 'PENTE', value: slopeText),
                    _MetricColumn(label: 'EXPO', value: aspectText),
                  ],
                ),
                const SizedBox(height: 10),
                          Text(
                            coordsText,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: mutedText,
                            ),
                          ),
                          if (onOpenAnalysis != null ||
                              onOpenRiskEvaluation != null) ...<Widget>[
                            const SizedBox(height: 12),
                            Row(
                              children: <Widget>[
                                if (onOpenAnalysis != null)
                                  Expanded(
                                    child: CimePressable(
                                      onTap: () {
                                        CimeHaptics.selection();
                                        onOpenAnalysis?.call();
                                      },
                                      child: Container(
                                        height: 36,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          color: isDark
                                              ? AppColors.pureWhite
                                                  .withAlpha(0x14)
                                              : AppColors.iconContainerLight,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Icon(
                                              Icons.ac_unit_rounded,
                                              size: 15,
                                              color: primaryText,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Neige',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: primaryText,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                if (onOpenAnalysis != null &&
                                    onOpenRiskEvaluation != null)
                                  const SizedBox(width: 8),
                                if (onOpenRiskEvaluation != null)
                                  Expanded(
                                    child: CimePressable(
                                      onTap: () {
                                        CimeHaptics.selection();
                                        onOpenRiskEvaluation?.call();
                                      },
                                      child: Container(
                                        height: 36,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(999),
                                          color: isDark
                                              ? AppColors.pureWhite
                                                  .withAlpha(0x14)
                                              : AppColors.iconContainerLight,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Icon(
                                              Icons.shield_outlined,
                                              size: 15,
                                              color: primaryText,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              'Risque',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: primaryText,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                          if (onOpenInCarnet != null) ...<Widget>[
                            SizedBox(
                              height: (onOpenAnalysis != null ||
                                      onOpenRiskEvaluation != null)
                                  ? 8
                                  : 12,
                            ),
                            CimePressable(
                              onTap: () {
                                CimeHaptics.selection();
                                onOpenInCarnet?.call();
                              },
                              child: Container(
                                width: double.infinity,
                                height: 36,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  color: isDark
                                      ? AppColors.pureWhite.withAlpha(0x14)
                                      : AppColors.iconContainerLight,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.folder_rounded,
                                      size: 15,
                                      color: primaryText,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Voir dans la bibliothèque',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: primaryText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          if (onSavePoint != null) ...<Widget>[
                            SizedBox(
                              height: (onOpenAnalysis != null ||
                                      onOpenRiskEvaluation != null ||
                                      onOpenInCarnet != null)
                                  ? 8
                                  : 12,
                            ),
                            CimePressable(
                              onTap: () {
                                CimeHaptics.selection();
                                onSavePoint?.call();
                              },
                              child: Container(
                                width: double.infinity,
                                height: 36,
                                alignment: Alignment.center,
                                decoration: DeepBlueRelief.decoration(
                                  borderRadius: BorderRadius.circular(999),
                                  isDark: isDark,
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.bookmark_add_rounded,
                                      size: 15,
                                      color: AppColors.pureWhite,
                                    ),
                                    SizedBox(width: 6),
                                    Text(
                                      'Enregistrer',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.pureWhite,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Positioned(
                      top: 12,
                      right: 12,
                      child: CimeCloseButton(
                        size: 32,
                        onTap: onDismiss,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            ),
          ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ClipPath(
        clipper: clipper,
        child: bubbleBody,
      ),
    );
  }
}

final class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
            color: AppColors.secondaryText(isDark),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: isDark ? AppColors.snowWhite : AppColors.inkBlack,
          ),
        ),
      ],
    );
  }
}

/// Peint le dégradé opaque, le bruit GPU et le liseré subtil
/// exactement le long du contour de la bulle (clair et sombre).
final class _BubbleGlassPainter extends CustomPainter {
  _BubbleGlassPainter({
    required this.noiseImage,
    required this.clipper,
    required this.isDark,
  }) : paletteVersion = AppColors.paletteVersion;

  final ui.Image? noiseImage;
  final _SpeechBubbleClipper clipper;
  final bool isDark;
  final int paletteVersion;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final path = clipper.getClip(size);
    final fillPaint = Paint()
      ..color = isDark ? AppColors.darkSurface : AppColors.pureWhite;
    canvas.drawPath(path, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _BubbleGlassPainter oldDelegate) {
    return oldDelegate.noiseImage != noiseImage ||
        oldDelegate.isDark != isDark ||
        oldDelegate.paletteVersion != paletteVersion;
  }
}

/// Découpe continue : rectangle très arrondi + pointe plus généreuse et douce (sommet arrondi).
final class _SpeechBubbleClipper extends CustomClipper<Path> {
  const _SpeechBubbleClipper({
    required this.radius,
    required this.pointerWidth,
    required this.pointerHeight,
  });

  final double radius;
  final double pointerWidth;
  final double pointerHeight;

  @override
  Path getClip(Size size) {
    final bodyBottom = size.height - pointerHeight;
    final halfW = size.width / 2;
    final halfP = pointerWidth / 2;
    const tipRadius = 4.0;

    return Path()
      ..moveTo(radius, 0)
      ..lineTo(size.width - radius, 0)
      ..quadraticBezierTo(size.width, 0, size.width, radius)
      ..lineTo(size.width, bodyBottom - radius)
      ..quadraticBezierTo(
        size.width,
        bodyBottom,
        size.width - radius,
        bodyBottom,
      )
      // Transition douce vers la pointe arrondie.
      ..lineTo(halfW + halfP + 4, bodyBottom)
      ..quadraticBezierTo(
        halfW + halfP * 0.55,
        bodyBottom,
        halfW + tipRadius,
        size.height - tipRadius,
      )
      ..quadraticBezierTo(
        halfW,
        size.height + 1.5,
        halfW - tipRadius,
        size.height - tipRadius,
      )
      ..quadraticBezierTo(
        halfW - halfP * 0.55,
        bodyBottom,
        halfW - halfP - 4,
        bodyBottom,
      )
      ..lineTo(radius, bodyBottom)
      ..quadraticBezierTo(0, bodyBottom, 0, bodyBottom - radius)
      ..lineTo(0, radius)
      ..quadraticBezierTo(0, 0, radius, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant _SpeechBubbleClipper oldClipper) {
    return oldClipper.radius != radius ||
        oldClipper.pointerWidth != pointerWidth ||
        oldClipper.pointerHeight != pointerHeight;
  }
}
