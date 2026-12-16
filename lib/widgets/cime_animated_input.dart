import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/animated_typing_text_field.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/deep_blue_relief.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Champ de saisie global Cîme (full rounded) :
/// - Reste à sa place dans le formulaire au repos
/// - Au tap, l'input se déplace directement au-dessus du clavier en version agrandie
///   avec un ease-out exponentiel GPU pur (`Curves.easeOutExpo`), puis revient à sa place.
final class CimeAnimatedInput extends StatefulWidget {
  const CimeAnimatedInput({
    super.key,
    required this.controller,
    required this.hint,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.hasError = false,
  });

  final TextEditingController controller;
  final String hint;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool hasError;

  @override
  State<CimeAnimatedInput> createState() => _CimeAnimatedInputState();
}

final class _CimeAnimatedInputState extends State<CimeAnimatedInput> {
  final GlobalKey _fieldKey = GlobalKey();
  final GlobalKey<_DirectKeyboardTransitionState> _transitionKey =
      GlobalKey<_DirectKeyboardTransitionState>();
  OverlayEntry? _overlayEntry;
  FocusNode? _overlayFocusNode;
  ScrollController? _overlayScrollController;
  ui.ImageShader? _noiseShader;
  bool _isFocused = false;
  bool _isClosing = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
    final cached = NoiseTextureCache.shader;
    if (cached != null) {
      _noiseShader = cached;
    } else {
      NoiseTextureCache.load().then((_) {
        if (mounted) {
          setState(() => _noiseShader = NoiseTextureCache.shader);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant CimeAnimatedInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
    if (_overlayEntry != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _overlayEntry?.markNeedsBuild();
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    _removeOverlayImmediately();
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  Rect? _measureSourceRect() {
    final renderBox =
        _fieldKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return null;
    final topLeft = renderBox.localToGlobal(Offset.zero);
    return topLeft & renderBox.size;
  }

  void _openOverlay() {
    if (_overlayEntry != null) {
      _overlayFocusNode?.requestFocus();
      return;
    }
    CimeHaptics.selection();
    _isClosing = false;
    final sourceRect = _measureSourceRect();
    final focusNode = FocusNode();
    focusNode.addListener(() {
      if (!focusNode.hasFocus && mounted && !_isClosing) {
        _closeOverlay(unfocus: false);
      }
    });
    _overlayFocusNode = focusNode;
    final scrollController = ScrollController();
    _overlayScrollController = scrollController;

    final entry = OverlayEntry(
      builder: (_) {
        return _FloatingKeyboardInput(
          transitionKey: _transitionKey,
          sourceRect: sourceRect,
          noiseShader: _noiseShader,
          controller: widget.controller,
          focusNode: focusNode,
          scrollController: scrollController,
          hint: widget.hint,
          keyboardType: widget.keyboardType,
          textInputAction: widget.textInputAction,
          hasError: widget.hasError,
          onChanged: widget.onChanged,
          onDismissKeyboard: () => _closeOverlay(unfocus: true),
        );
      },
    );
    _overlayEntry = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
    setState(() => _isFocused = true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _overlayFocusNode == focusNode) {
        focusNode.requestFocus();
        // Repart du début puis glisse en douceur vers la fin du texte pendant la montée.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              _overlayScrollController != scrollController ||
              !scrollController.hasClients) {
            return;
          }
          final maxExtent = scrollController.position.maxScrollExtent;
          if (maxExtent > 0) {
            scrollController.jumpTo(0.0);
            scrollController.animateTo(
              maxExtent,
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutExpo,
            );
          }
        });
      }
    });
  }

  Future<void> _closeOverlay({required bool unfocus}) async {
    if (_isClosing || _overlayEntry == null) return;
    _isClosing = true;
    if (unfocus) {
      _overlayFocusNode?.unfocus();
      FocusManager.instance.primaryFocus?.unfocus();
    }
    final scroll = _overlayScrollController;
    if (scroll != null && scroll.hasClients && scroll.offset > 0) {
      scroll.animateTo(
        0.0,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutExpo,
      );
    }
    final transition = _transitionKey.currentState;
    if (transition != null) {
      await transition.animateBack();
    }
    if (!mounted) return;
    _removeOverlayImmediately();
    setState(() => _isFocused = false);
  }

  void _removeOverlayImmediately() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _overlayFocusNode?.dispose();
    _overlayFocusNode = null;
    _overlayScrollController?.dispose();
    _overlayScrollController = null;
    _isClosing = false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    final isNumeric = widget.keyboardType ==
        const TextInputType.numberWithOptions(decimal: true, signed: true);
    final text = widget.controller.text;
    final hasText = text.isNotEmpty;

    final fillColors = isDark
        ? <Color>[
            AppColors.pureWhite.withAlpha(0x1B),
            AppColors.pureWhite.withAlpha(0x15),
            AppColors.pureWhite.withAlpha(0x0F),
          ]
        : <Color>[
            AppColors.inkBlack.withAlpha(0x0E),
            AppColors.inkBlack.withAlpha(0x13),
            AppColors.inkBlack.withAlpha(0x19),
          ];

    return GestureDetector(
      onTap: _openOverlay,
      behavior: HitTestBehavior.opaque,
      child: Opacity(
        opacity: _isFocused ? 0.0 : 1.0,
        child: Container(
          key: _fieldKey,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const <double>[0.0, 0.5, 1.0],
              colors: fillColors,
            ),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            hasText ? text : widget.hint,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: hasText
                ? TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    fontFeatures: isNumeric
                        ? const <FontFeature>[FontFeature.tabularFigures()]
                        : null,
                    color: textColor,
                  )
                : TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    color: isDark
                        ? AppColors.pureWhite.withAlpha(0x80)
                        : AppColors.neutralGray,
                  ),
          ),
        ),
      ),
    );
  }
}

final class _FloatingKeyboardInput extends StatelessWidget {
  const _FloatingKeyboardInput({
    required this.transitionKey,
    required this.sourceRect,
    required this.noiseShader,
    required this.controller,
    required this.focusNode,
    required this.scrollController,
    required this.hint,
    required this.keyboardType,
    required this.textInputAction,
    required this.hasError,
    required this.onChanged,
    required this.onDismissKeyboard,
  });

  final GlobalKey<_DirectKeyboardTransitionState> transitionKey;
  final Rect? sourceRect;
  final ui.ImageShader? noiseShader;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ScrollController scrollController;
  final String hint;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final bool hasError;
  final ValueChanged<String>? onChanged;
  final VoidCallback onDismissKeyboard;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    final accent =
        isDark ? AppColors.darkAccentHighlight : AppColors.deepMidnightBlue;
    final isNumeric = keyboardType ==
        const TextInputType.numberWithOptions(decimal: true, signed: true);
    final fillColors = isDark
        ? <Color>[
            AppColors.darkSurfaceElevatedTop,
            AppColors.darkSurfaceElevatedMid,
            AppColors.darkSurfaceElevatedBottom,
          ]
        : <Color>[
            AppColors.surfaceElevatedLightTop,
            AppColors.surfaceElevatedLightMid,
            AppColors.surfaceElevatedLightBottom,
          ];
    final noiseColor = isDark
        ? AppColors.pureWhite.withAlpha(0x1C)
        : AppColors.deepMidnightBlue.withAlpha(0x14);

    final textField = AnimatedTypingTextField(
      controller: controller,
      focusNode: focusNode,
      scrollController: scrollController,
      keyboardType: keyboardType,
      textInputAction: textInputAction ?? TextInputAction.done,
      onSubmitted: (_) => onDismissKeyboard(),
      onChanged: onChanged,
      cursorColor: accent,
      hintText: hint,
      style: TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w500,
        fontFeatures: isNumeric
            ? const <FontFeature>[FontFeature.tabularFigures()]
            : null,
        color: textColor,
      ),
      hintStyle: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        color: isDark
            ? AppColors.pureWhite.withAlpha(0x80)
            : AppColors.neutralGray,
      ),
    );

    final checkButton = CimePressable(
      onTap: () {
        CimeHaptics.selection();
        onDismissKeyboard();
      },
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: DeepBlueRelief.decoration(
          shape: BoxShape.circle,
          withShadow: false,
          isDark: isDark,
        ),
        child: const Icon(
          Icons.check_rounded,
          size: 20,
          color: AppColors.pureWhite,
        ),
      ),
    );

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: onDismissKeyboard,
          ),
        ),
        _DirectKeyboardTransition(
          key: transitionKey,
          sourceRect: sourceRect,
          fillColors: fillColors,
          noiseShader: noiseShader,
          noiseColor: noiseColor,
          isDark: isDark,
          textField: textField,
          checkButton: checkButton,
          onKeyboardClosed: onDismissKeyboard,
        ),
      ],
    );
  }
}

/// Déplace et redimensionne la pilule sans jamais étirer le texte ni relayout `EditableText`,
/// avec un vrai ease-out exponentiel (`Curves.easeOutExpo`) et une transition fluide du bouton valider.
final class _DirectKeyboardTransition extends StatefulWidget {
  const _DirectKeyboardTransition({
    super.key,
    required this.sourceRect,
    required this.fillColors,
    required this.noiseShader,
    required this.noiseColor,
    required this.isDark,
    required this.textField,
    required this.checkButton,
    required this.onKeyboardClosed,
  });

  final Rect? sourceRect;
  final List<Color> fillColors;
  final ui.ImageShader? noiseShader;
  final Color noiseColor;
  final bool isDark;
  final Widget textField;
  final Widget checkButton;
  final VoidCallback onKeyboardClosed;

  @override
  State<_DirectKeyboardTransition> createState() =>
      _DirectKeyboardTransitionState();
}

final class _DirectKeyboardTransitionState
    extends State<_DirectKeyboardTransition>
    with SingleTickerProviderStateMixin {
  static double _knownKeyboardHeight = 0.0;
  static const double _targetHeight = 58.0;

  late final AnimationController _controller;
  late final Animation<double> _progress;
  late final Animation<double> _buttonProgress;
  bool _keyboardWasVisible = false;
  bool _dismissNotified = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
      reverseDuration: const Duration(milliseconds: 360),
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutExpo,
      reverseCurve: Curves.easeInExpo,
    );
    _buttonProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.18, 0.85, curve: Curves.easeOutCubic),
      reverseCurve: const Interval(0.25, 1.0, curve: Curves.easeInCubic),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_dismissNotified) {
        _controller.forward(from: 0.0);
      }
    });
  }

  Future<void> animateBack() async {
    if (!mounted) return;
    _dismissNotified = true;
    await _controller.reverse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    if (bottomInset > 0) {
      _keyboardWasVisible = true;
      if (bottomInset > _knownKeyboardHeight) {
        _knownKeyboardHeight = bottomInset;
      }
    } else if (_keyboardWasVisible && !_dismissNotified) {
      _dismissNotified = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onKeyboardClosed();
      });
    }

    final screenSize = MediaQuery.sizeOf(context);
    final fallbackHeight = screenSize.height * 0.34;
    final targetKeyboardHeight =
        _knownKeyboardHeight > 0 ? _knownKeyboardHeight : fallbackHeight;
    final targetWidth = (screenSize.width - 32.0).clamp(1.0, double.infinity);
    final targetBottom = targetKeyboardHeight + 12.0;
    final targetRect = Rect.fromLTWH(
      16.0,
      screenSize.height - targetBottom - _targetHeight,
      targetWidth,
      _targetHeight,
    );
    final startRect = widget.sourceRect ?? targetRect;

    // Largeur fixe du champ texte pour éviter tout relayout d'EditableText et tout étirement.
    final fixedFieldWidth = (targetWidth - 20.0 - 10.0 - 38.0 - 8.0)
        .clamp(80.0, double.infinity);
    final stableField = SizedBox(
      width: fixedFieldWidth,
      child: widget.textField,
    );

    return AnimatedBuilder(
      animation: _controller,
      child: stableField,
      builder: (context, fieldChild) {
        final t = _progress.value.clamp(0.0, 1.0);
        final btnT = _buttonProgress.value.clamp(0.0, 1.0);
        final rect = Rect.lerp(startRect, targetRect, t) ?? targetRect;

        return Positioned(
          left: rect.left,
          top: rect.top,
          width: rect.width,
          height: rect.height,
          child: RepaintBoundary(
            child: Material(
              color: Colors.transparent,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const <double>[0.0, 0.5, 1.0],
                      colors: widget.fillColors,
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: CustomPaint(
                    painter: _FloatingInputNoisePainter(
                      shader: widget.noiseShader,
                      color: widget.noiseColor,
                    ),
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: <Widget>[
                        Positioned(
                          top: 0,
                          left: 20,
                          right: 20,
                          height: 1.4,
                          child: IgnorePointer(
                            child: Opacity(
                              opacity: t,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: <Color>[
                                      AppColors.pureWhite.withAlpha(0x00),
                                      AppColors.pureWhite.withAlpha(
                                        widget.isDark ? 0x48 : 0xCC,
                                      ),
                                      AppColors.pureWhite.withAlpha(0x00),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 18 + (2 * t),
                          top: 0,
                          bottom: 0,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: fieldChild,
                          ),
                        ),
                        if (btnT > 0.005)
                          Positioned(
                            right: 10,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: Opacity(
                                opacity: btnT,
                                child: Transform.scale(
                                  scale: 0.6 + (0.4 * btnT),
                                  child: widget.checkButton,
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
        );
      },
    );
  }
}

final class _FloatingInputNoisePainter extends CustomPainter {
  const _FloatingInputNoisePainter({
    required this.shader,
    required this.color,
  });

  final ui.ImageShader? shader;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final activeShader = shader;
    if (activeShader == null || size.isEmpty) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = activeShader
        ..color = color
        ..blendMode = BlendMode.srcOver,
    );
  }

  @override
  bool shouldRepaint(covariant _FloatingInputNoisePainter oldDelegate) {
    return oldDelegate.shader != shader || oldDelegate.color != color;
  }
}
