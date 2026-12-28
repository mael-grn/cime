// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';

/// Champ `TextField` sans bordure dont chaque lettre tapée tombe d'en haut
/// avec fondu (masquée dans le `TextSpan` natif pendant la chute).
final class AnimatedTypingTextField extends StatefulWidget {
  const AnimatedTypingTextField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.style,
    required this.cursorColor,
    required this.hintText,
    required this.hintStyle,
    this.showCursor,
    this.autofocus = false,
    this.keyboardType,
    this.textInputAction,
    this.onTap,
    this.onChanged,
    this.onSubmitted,
    this.onKeystroke,
    this.scrollController,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final TextStyle style;
  final Color cursorColor;
  final String hintText;
  final TextStyle hintStyle;
  final bool? showCursor;
  final bool autofocus;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final VoidCallback? onTap;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<bool>? onKeystroke;
  final ScrollController? scrollController;

  @override
  State<AnimatedTypingTextField> createState() =>
      _AnimatedTypingTextFieldState();
}

final class _FallingChar {
  _FallingChar({
    required this.char,
    required this.index,
    required this.dx,
    required this.controller,
    required this.anim,
  });

  final String char;
  final int index;
  final double dx;
  final AnimationController controller;
  final Animation<double> anim;
}

final class _MaskingTextController extends TextEditingController {
  _MaskingTextController({super.text});

  final Set<int> hiddenIndices = <int>{};

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (hiddenIndices.isEmpty || text.isEmpty) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }

    final spans = <InlineSpan>[];
    final transparentStyle = style?.copyWith(color: Colors.transparent);
    var runStart = 0;
    var runHidden = hiddenIndices.contains(0);

    for (var i = 1; i <= text.length; i++) {
      final nextHidden = i < text.length && hiddenIndices.contains(i);
      if (i == text.length || nextHidden != runHidden) {
        spans.add(
          TextSpan(
            text: text.substring(runStart, i),
            style: runHidden ? transparentStyle : style,
          ),
        );
        runStart = i;
        runHidden = nextHidden;
      }
    }
    return TextSpan(style: style, children: spans);
  }
}

final class _AnimatedTypingTextFieldState extends State<AnimatedTypingTextField>
    with TickerProviderStateMixin {
  static const Duration _charDuration = Duration(milliseconds: 135);
  static const int _maxFallingChars = 8;

  ScrollController? _ownedScrollController;
  ScrollController get _scrollController =>
      widget.scrollController ?? (_ownedScrollController ??= ScrollController());
  final List<_FallingChar> _falling = <_FallingChar>[];
  late final _MaskingTextController _maskController;

  bool _syncing = false;
  String _prevText = '';

  @override
  void initState() {
    super.initState();
    _prevText = widget.controller.text;
    _maskController = _MaskingTextController(text: widget.controller.text)
      ..selection = widget.controller.selection;
    widget.controller.addListener(_onExternalChange);
    _maskController.addListener(_onInternalChange);
  }

  @override
  void didUpdateWidget(covariant AnimatedTypingTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onExternalChange);
      widget.controller.addListener(_onExternalChange);
      _syncing = true;
      _maskController.value = widget.controller.value;
      _prevText = widget.controller.text;
      _clearAllFalling();
      _syncing = false;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onExternalChange);
    _maskController.removeListener(_onInternalChange);
    _clearAllFalling();
    _maskController.dispose();
    _ownedScrollController?.dispose();
    super.dispose();
  }

  void _clearAllFalling() {
    for (final f in _falling) {
      f.controller.dispose();
    }
    _falling.clear();
    _maskController.hiddenIndices.clear();
  }

  TextStyle _resolvedStyle(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyLarge ?? const TextStyle();
    return base.merge(widget.style).copyWith(
          height: widget.style.height ?? 1.25,
          letterSpacing: widget.style.letterSpacing ?? 0.0,
        );
  }

  StrutStyle _strutFor(TextStyle style) {
    return StrutStyle(
      fontSize: style.fontSize ?? 15,
      height: style.height ?? 1.25,
      forceStrutHeight: true,
    );
  }

  void _onExternalChange() {
    if (_syncing || _maskController.value == widget.controller.value) return;
    _syncing = true;
    _clearAllFalling();
    _maskController.value = widget.controller.value;
    _prevText = widget.controller.text;
    _syncing = false;
    if (mounted) setState(() {});
  }

  void _onInternalChange() {
    if (_syncing) return;
    _syncing = true;
    widget.controller.value = _maskController.value;
    _syncing = false;

    final next = _maskController.text;
    if (next == _prevText) return;

    final delta = next.length - _prevText.length;
    final isDeleting = delta < 0;

    if (delta == 1 && widget.focusNode.hasFocus && next.isNotEmpty && mounted) {
      final sel = _maskController.selection.baseOffset;
      final charIndex =
          (sel > 0 && sel <= next.length) ? sel - 1 : next.length - 1;
      if (charIndex < next.length - 1) {
        _clearAllFalling();
      }
      final char = next[charIndex];
      if (char.trim().isNotEmpty) {
        final style = _resolvedStyle(context);
        final tp = TextPainter(
          text: TextSpan(text: next, style: style),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
          strutStyle: _strutFor(style),
          maxLines: 1,
        )..layout();
        final caretOffset = tp.getOffsetForCaret(
          TextPosition(offset: charIndex),
          Rect.zero,
        );
        _spawnFallingChar(char, charIndex, caretOffset.dx);
      }
    } else {
      _clearAllFalling();
    }

    _prevText = next;
    widget.onKeystroke?.call(isDeleting);
    if (mounted) setState(() {});
  }

  void _spawnFallingChar(String char, int index, double dx) {
    if (_falling.length >= _maxFallingChars) {
      final oldest = _falling.removeAt(0);
      _maskController.hiddenIndices.remove(oldest.index);
      oldest.controller.dispose();
    }

    final ctrl = AnimationController(vsync: this, duration: _charDuration);
    final anim = CurvedAnimation(parent: ctrl, curve: AppAnimations.appleCurve);
    final item = _FallingChar(
      char: char,
      index: index,
      dx: dx,
      controller: ctrl,
      anim: anim,
    );
    _falling.add(item);
    _maskController.hiddenIndices.add(index);

    ctrl.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _falling.remove(item);
        _maskController.hiddenIndices.remove(index);
        ctrl.dispose();
        _syncing = true;
        _maskController.value = _maskController.value.copyWith();
        _syncing = false;
        setState(() {});
      }
    });
    ctrl.forward();
  }

  @override
  Widget build(BuildContext context) {
    final style = _resolvedStyle(context);
    final strutStyle = _strutFor(style);

    return LayoutBuilder(
      builder: (context, box) {
        final scrollOffset =
            _scrollController.hasClients ? _scrollController.offset : 0.0;

        return Stack(
          alignment: Alignment.centerLeft,
          clipBehavior: Clip.none,
          children: <Widget>[
            TextField(
              controller: _maskController,
              focusNode: widget.focusNode,
              scrollController: _scrollController,
              showCursor: widget.showCursor,
              autofocus: widget.autofocus,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              onTap: widget.onTap,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              cursorColor: widget.cursorColor,
              style: style,
              strutStyle: strutStyle,
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: style.merge(widget.hintStyle),
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
            for (final item in _falling)
              _FallingCharOverlay(
                item: item,
                left: item.dx - scrollOffset,
                maxWidth: box.maxWidth,
                style: style,
                strutStyle: strutStyle,
              ),
          ],
        );
      },
    );
  }
}

final class _FallingCharOverlay extends StatelessWidget {
  const _FallingCharOverlay({
    required this.item,
    required this.left,
    required this.maxWidth,
    required this.style,
    required this.strutStyle,
  });

  final _FallingChar item;
  final double left;
  final double maxWidth;
  final TextStyle style;
  final StrutStyle strutStyle;

  @override
  Widget build(BuildContext context) {
    if (left < -2 || left > maxWidth - 2) return const SizedBox.shrink();

    return Positioned(
      left: left,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: item.anim,
          builder: (context, child) {
            final t = item.anim.value.clamp(0.0, 1.0);
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, -8.0 * (1.0 - t)),
                child: child,
              ),
            );
          },
          child: Text(
            item.char,
            style: style,
            strutStyle: strutStyle,
            maxLines: 1,
          ),
        ),
      ),
    );
  }
}
