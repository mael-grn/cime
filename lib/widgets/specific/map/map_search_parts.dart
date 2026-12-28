// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/models/search_place.dart';
import 'package:cime/widgets/generic/cime_loader.dart';

/// Bouton circulaire de recherche qui se transforme fluidement en [CimeLoader]
/// pendant les recherches (sans changement de forme à chaque touche).
final class MapSearchActionButton extends StatelessWidget {
  const MapSearchActionButton({
    super.key,
    required this.size,
    required this.backgroundColor,
    required this.iconColor,
    this.isLoading = false,
  });

  final double size;
  final Color backgroundColor;
  final Color iconColor;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.72, end: 1.0).animate(animation),
              child: child,
            ),
          );
        },
        child: isLoading
            ? Center(
                key: const ValueKey<String>('search_btn_loader'),
                child: CimeLoader(
                  size: size * 0.84,
                  color: backgroundColor,
                ),
              )
            : DecoratedBox(
                key: const ValueKey<String>('search_btn_icon'),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: CustomPaint(
                    size: const Size.square(22),
                    painter: _SleekSearchIconPainter(color: iconColor),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Loupe minimaliste dessinée au trait arrondi.
final class _SleekSearchIconPainter extends CustomPainter {
  const _SleekSearchIconPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..isAntiAlias = true;

    final w = size.width;
    final h = size.height;
    final center = Offset(w * 0.44, h * 0.44);
    final radius = w * 0.30;
    canvas.drawCircle(center, radius, paint);

    final handleStart = Offset(
      center.dx + radius * 0.72,
      center.dy + radius * 0.72,
    );
    final handleEnd = Offset(w * 0.86, h * 0.86);
    canvas.drawLine(handleStart, handleEnd, paint);
  }

  @override
  bool shouldRepaint(_SleekSearchIconPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Ligne de résultat de recherche intégrée à la barre.
final class MapSearchResultRow extends StatelessWidget {
  const MapSearchResultRow({
    super.key,
    required this.place,
    required this.isSaved,
    required this.onTap,
    this.onToggleSave,
  });

  final SearchPlace place;
  final bool isSaved;
  final VoidCallback onTap;
  final VoidCallback? onToggleSave;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fgColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    final toggleSave = onToggleSave;

    return Row(
      children: <Widget>[
        Expanded(
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.place_rounded,
                  size: 19,
                  color: fgColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.listTitle.copyWith(
                          color: fgColor,
                        ),
                      ),
                      if (place.subtitle.isNotEmpty)
                        Text(
                          place.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: fgColor.withAlpha(0xA6),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        if (!place.isLocalTrack && toggleSave != null) ...<Widget>[
          const SizedBox(width: 6),
          _AnimatedBookmarkButton(
            isSaved: isSaved,
            color: fgColor,
            onTap: toggleSave,
          ),
        ],
      ],
    );
  }
}

/// Bouton bookmark agrandi avec animation spring à la sélection / désélection.
final class _AnimatedBookmarkButton extends StatefulWidget {
  const _AnimatedBookmarkButton({
    required this.isSaved,
    required this.color,
    required this.onTap,
  });

  final bool isSaved;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_AnimatedBookmarkButton> createState() =>
      _AnimatedBookmarkButtonState();
}

final class _AnimatedBookmarkButtonState extends State<_AnimatedBookmarkButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounceCtrl;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _bounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
    _scaleAnim = const AlwaysStoppedAnimation<double>(1.0);
  }

  @override
  void didUpdateWidget(covariant _AnimatedBookmarkButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isSaved != widget.isSaved) {
      _scaleAnim = widget.isSaved
          ? TweenSequence<double>(<TweenSequenceItem<double>>[
              TweenSequenceItem<double>(
                tween: Tween<double>(begin: 1.0, end: 1.28)
                    .chain(CurveTween(curve: Curves.easeOutCubic)),
                weight: 42,
              ),
              TweenSequenceItem<double>(
                tween: Tween<double>(begin: 1.28, end: 0.93)
                    .chain(CurveTween(curve: Curves.easeInOut)),
                weight: 30,
              ),
              TweenSequenceItem<double>(
                tween: Tween<double>(begin: 0.93, end: 1.0)
                    .chain(CurveTween(curve: Curves.easeOut)),
                weight: 28,
              ),
            ]).animate(_bounceCtrl)
          : TweenSequence<double>(<TweenSequenceItem<double>>[
              TweenSequenceItem<double>(
                tween: Tween<double>(begin: 1.0, end: 0.78)
                    .chain(CurveTween(curve: Curves.easeOutCubic)),
                weight: 45,
              ),
              TweenSequenceItem<double>(
                tween: Tween<double>(begin: 0.78, end: 1.0)
                    .chain(CurveTween(curve: Curves.easeOutBack)),
                weight: 55,
              ),
            ]).animate(_bounceCtrl);
      _bounceCtrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _bounceCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: ScaleTransition(
          scale: _scaleAnim,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.75, end: 1.0).animate(animation),
                  child: child,
                ),
              );
            },
            child: Icon(
              widget.isSaved
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
              key: ValueKey<bool>(widget.isSaved),
              size: 27,
              color: widget.isSaved
                  ? widget.color
                  : widget.color.withAlpha(0xB3),
            ),
          ),
        ),
      ),
    );
  }
}
