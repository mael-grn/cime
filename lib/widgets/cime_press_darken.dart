import 'dart:async';
import 'package:material_ui/material_ui.dart';

/// Assombrissement instantané (sans transition) appliqué à n'importe quelle forme
/// de bouton via `BlendMode.srcATop`.
final class CimePressDarken extends StatelessWidget {
  const CimePressDarken({
    super.key,
    required this.isPressed,
    required this.child,
  });

  final bool isPressed;
  final Widget child;

  static const ColorFilter _darkenFilter = ColorFilter.mode(
    Color(0x33000000),
    BlendMode.srcATop,
  );

  @override
  Widget build(BuildContext context) {
    if (!isPressed) return child;
    return ColorFiltered(
      colorFilter: _darkenFilter,
      child: child,
    );
  }
}

/// Enveloppe tactile générique qui assombrit instantanément son enfant dès l'appui
/// (même très bref, grâce à un maintien minimal de 70 ms) sans aucune transition.
final class CimePressable extends StatefulWidget {
  const CimePressable({
    super.key,
    required this.onTap,
    required this.child,
    this.behavior = HitTestBehavior.opaque,
  });

  final VoidCallback? onTap;
  final Widget child;
  final HitTestBehavior behavior;

  @override
  State<CimePressable> createState() => _CimePressableState();
}

final class _CimePressableState extends State<CimePressable> {
  static const Duration _minVisiblePress = Duration(milliseconds: 70);

  bool _pressed = false;
  DateTime? _pressedAt;
  Timer? _releaseTimer;

  void _handleDown() {
    _releaseTimer?.cancel();
    _pressedAt = DateTime.now();
    if (!_pressed) {
      setState(() => _pressed = true);
    }
  }

  void _handleRelease({required bool invokeTap}) {
    final pressedAt = _pressedAt;
    final elapsed = pressedAt != null
        ? DateTime.now().difference(pressedAt)
        : _minVisiblePress;
    final remaining = _minVisiblePress - elapsed;

    if (invokeTap) {
      widget.onTap?.call();
    }

    if (remaining > Duration.zero) {
      _releaseTimer?.cancel();
      _releaseTimer = Timer(remaining, () {
        if (mounted && _pressed) {
          setState(() => _pressed = false);
        }
      });
    } else if (_pressed) {
      setState(() => _pressed = false);
    }
  }

  @override
  void dispose() {
    _releaseTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: widget.behavior,
      onTapDown: enabled ? (_) => _handleDown() : null,
      onTapCancel: enabled ? () => _handleRelease(invokeTap: false) : null,
      onTapUp: enabled ? (_) => _handleRelease(invokeTap: true) : null,
      child: CimePressDarken(
        isPressed: _pressed && enabled,
        child: widget.child,
      ),
    );
  }
}
