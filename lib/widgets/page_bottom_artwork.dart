import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';

/// Bandeau visuel PNG de bas de page (collé bord à bord entre les pages pendant le glissé).
/// Applique un léger décalage vertical décalé + flou progressif sans aucun voile sur la transparence.
final class PageBottomArtwork extends StatefulWidget {
  const PageBottomArtwork({
    super.key,
    required this.tab,
    required this.assetPath,
    this.height = 190,
  });

  final AppTab tab;
  final String assetPath;
  final double height;

  @override
  State<PageBottomArtwork> createState() => _PageBottomArtworkState();
}

final class _PageBottomArtworkState extends State<PageBottomArtwork>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  NavigationController? _nav;
  bool _wasActive = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: 1.0,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nav = AppScope.of(context).navigationController;
    if (_nav != nav) {
      _nav?.removeListener(_onNavChanged);
      _nav = nav;
      _wasActive = nav.currentTab == widget.tab;
      nav.addListener(_onNavChanged);
    }
  }

  void _onNavChanged() {
    final nav = _nav;
    if (nav == null || !mounted) return;
    final isNowActive = nav.currentTab == widget.tab;
    if (isNowActive && !_wasActive) {
      _controller.forward(from: 0.0);
    }
    _wasActive = isNowActive;
  }

  @override
  void dispose() {
    _nav?.removeListener(_onNavChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: widget.height,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final delayedT = const Interval(
            0.08,
            1.0,
            curve: Cubic(0.22, 1.0, 0.36, 1.0),
          ).transform(_controller.value);

          // Décalage vertical décalé (dx = 0 pour garder les images collées bord à bord)
          final dy = (1.0 - delayedT) * 14.0;
          final blurSigma = math.sin(delayedT * math.pi) * 8.0;

          Widget artwork = Image.asset(
            widget.assetPath,
            fit: BoxFit.cover,
            alignment: Alignment.bottomCenter,
            width: double.infinity,
            height: double.infinity,
            filterQuality: FilterQuality.high,
          );

          if (blurSigma > 0.25) {
            artwork = ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: blurSigma,
                sigmaY: blurSigma,
                tileMode: ui.TileMode.decal,
              ),
              child: artwork,
            );
          }

          return Transform.translate(
            offset: Offset(0, dy),
            child: artwork,
          );
        },
      ),
    );
  }
}
