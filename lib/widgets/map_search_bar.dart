import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/models/search_place.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/geocoding_service.dart';
import 'package:cime/widgets/animated_typing_text_field.dart';
import 'package:cime/widgets/cime_loader.dart';
import 'package:cime/widgets/deep_blue_relief.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Barre de recherche Material 3 Expressive :
/// - Au repos (vide) : seul le gros bouton recherche est affiché en haut à droite.
/// - Au tap : l'input apparaît et glisse au-dessus du clavier avec morphing spring,
///   gros bouton recherche à droite dont la forme de fond change à chaque lettre.
/// - Après saisie / validation : se replace en haut à droite en largeur fit avec
///   le texte visible et le bouton à droite, avec `AnimatedSize` fluide.
final class MapSearchBar extends StatefulWidget {
  const MapSearchBar({
    super.key,
    required this.localTracks,
    required this.isActive,
    required this.onActiveChanged,
    required this.onPlaceSelected,
    this.onPlaceSave,
  });

  final List<Track> localTracks;
  final bool isActive;
  final ValueChanged<bool> onActiveChanged;
  final ValueChanged<SearchPlace> onPlaceSelected;
  final ValueChanged<SearchPlace>? onPlaceSave;

  @override
  State<MapSearchBar> createState() => _MapSearchBarState();
}

final class _MapSearchBarState extends State<MapSearchBar> {
  static const double _barHeight = 56.0;
  static const double _idleBtnSize = 56.0;
  static const double _btnSize = 48.0;

  final GlobalKey _barKey = GlobalKey();
  final GlobalKey<_SearchKeyboardOverlayState> _overlayKey =
      GlobalKey<_SearchKeyboardOverlayState>();
  final TextEditingController _textController = TextEditingController();
  final GeocodingService _geocodingService = GeocodingService();

  OverlayEntry? _overlayEntry;
  FocusNode? _overlayFocusNode;
  Timer? _debounce;
  List<SearchPlace> _results = const <SearchPlace>[];
  bool _isLoading = false;
  bool _isFocused = false;
  bool _isClosing = false;
  int _shapeIndex = 0;

  @override
  void initState() {
    super.initState();
    _textController.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant MapSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isActive && oldWidget.isActive && _overlayEntry != null) {
      _closeOverlay(unfocus: true, notifyParent: false);
    } else if (_overlayEntry != null &&
        oldWidget.localTracks != widget.localTracks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _overlayEntry?.markNeedsBuild();
      });
    }
  }

  @override
  void dispose() {
    _textController.removeListener(_onTextChanged);
    _debounce?.cancel();
    _removeOverlayImmediately();
    _textController.dispose();
    _geocodingService.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    if (mounted) {
      setState(() {});
      _overlayEntry?.markNeedsBuild();
    }
  }

  Rect? _measureSourceRect() {
    final renderBox = _barKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return null;
    return renderBox.localToGlobal(Offset.zero) & renderBox.size;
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
        _closeOverlay(unfocus: false, notifyParent: true);
      }
    });
    _overlayFocusNode = focusNode;

    final entry = OverlayEntry(
      builder: (_) {
        return _SearchKeyboardOverlay(
          key: _overlayKey,
          sourceRect: sourceRect,
          measureTargetBackRect: _measureSourceRect,
          controller: _textController,
          focusNode: focusNode,
          results: _results,
          isLoading: _isLoading,
          shapeIndex: _shapeIndex,
          onQueryChanged: _onQueryChanged,
          onPlaceSelected: _selectPlace,
          onPlaceSave: widget.onPlaceSave != null ? _savePlace : null,
          isPlaceSaved: _isPlaceSaved,
          onDismiss: () => _closeOverlay(unfocus: true, notifyParent: true),
        );
      },
    );
    _overlayEntry = entry;
    Overlay.of(context, rootOverlay: true).insert(entry);
    setState(() => _isFocused = true);
    if (!widget.isActive) widget.onActiveChanged(true);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _overlayFocusNode == focusNode) {
        focusNode.requestFocus();
      }
    });
  }

  Future<void> _closeOverlay({
    required bool unfocus,
    required bool notifyParent,
  }) async {
    if (_isClosing || _overlayEntry == null) return;
    _isClosing = true;
    if (unfocus) {
      _overlayFocusNode?.unfocus();
      FocusManager.instance.primaryFocus?.unfocus();
    }
    final state = _overlayKey.currentState;
    if (state != null) {
      await state.animateBack();
    }
    if (!mounted) return;
    // Rend visible le bouton/pill au repos AVANT de retirer l'overlay (zéro clignotement).
    setState(() {
      _isFocused = false;
      _shapeIndex = 0;
    });
    if (notifyParent && widget.isActive) {
      widget.onActiveChanged(false);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _removeOverlayImmediately();
    });
  }

  void _removeOverlayImmediately() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _overlayFocusNode?.dispose();
    _overlayFocusNode = null;
    _isClosing = false;
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    setState(() {
      _shapeIndex++;
      if (trimmed.length < 2) {
        _isLoading = false;
        _results = const <SearchPlace>[];
      } else {
        _isLoading = true;
      }
    });
    _overlayEntry?.markNeedsBuild();
    if (trimmed.length < 2) return;

    _debounce = Timer(const Duration(milliseconds: 280), () async {
      final matches = await _geocodingService.search(
        trimmed,
        localTracks: widget.localTracks,
      );
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _results = matches;
      });
      _overlayEntry?.markNeedsBuild();
    });
  }

  void _selectPlace(SearchPlace place) {
    CimeHaptics.selection();
    _textController.text = place.name;
    setState(() {
      _isLoading = false;
      _results = const <SearchPlace>[];
    });
    _closeOverlay(unfocus: true, notifyParent: true);
    widget.onPlaceSelected(place);
  }

  bool _isPlaceSaved(SearchPlace place) {
    if (place.isLocalTrack) return true;
    final normName = place.name.trim().toLowerCase();
    for (final track in widget.localTracks) {
      if (!track.isPoint || track.points.isEmpty) continue;
      final trackName = (track.massif.isNotEmpty ? track.massif : track.name)
          .trim()
          .toLowerCase();
      if (trackName == normName) {
        final pt = track.points.first;
        if ((pt.lat - place.lat).abs() < 0.01 &&
            (pt.lng - place.lng).abs() < 0.01) {
          return true;
        }
      }
    }
    return false;
  }

  void _savePlace(SearchPlace place) {
    if (_isPlaceSaved(place)) return;
    CimeHaptics.selection();
    widget.onPlaceSave?.call(place);
    _overlayEntry?.markNeedsBuild();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fgColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    final btnBg = DeepBlueRelief.colorFor(isDark);
    final text = _textController.text.trim();
    final hasText = text.isNotEmpty;
    final maxIdleWidth = (MediaQuery.sizeOf(context).width - 32.0).clamp(
      _barHeight,
      double.infinity,
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openOverlay,
      child: Opacity(
        opacity: _isFocused ? 0.0 : 1.0,
        child: AnimatedSize(
          duration: AppAnimations.expressiveDefaultDuration,
          curve: Curves.easeOutCubic,
          alignment: Alignment.centerRight,
          child: hasText
              ? ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxIdleWidth),
                  child: FrostedGlassSurface(
                    key: _barKey,
                    borderRadius: BorderRadius.circular(_barHeight * 0.5),
                    padding: const EdgeInsets.fromLTRB(20, 0, 4, 0),
                    blueSheen: true,
                    child: SizedBox(
                      height: _barHeight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w500,
                                color: fgColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          _MorphingSearchButton(
                            size: _btnSize,
                            shapeIndex: _shapeIndex,
                            backgroundColor: btnBg,
                            iconColor: AppColors.pureWhite,
                            icon: Icons.search_rounded,
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : SizedBox(
                  key: _barKey,
                  width: _idleBtnSize,
                  height: _idleBtnSize,
                  child: _MorphingSearchButton(
                    size: _idleBtnSize,
                    shapeIndex: _shapeIndex,
                    backgroundColor: btnBg,
                    iconColor: AppColors.pureWhite,
                    icon: Icons.search_rounded,
                  ),
                ),
        ),
      ),
    );
  }
}

final class _SearchKeyboardOverlay extends StatefulWidget {
  const _SearchKeyboardOverlay({
    super.key,
    required this.sourceRect,
    required this.measureTargetBackRect,
    required this.controller,
    required this.focusNode,
    required this.results,
    required this.isLoading,
    required this.shapeIndex,
    required this.onQueryChanged,
    required this.onPlaceSelected,
    required this.isPlaceSaved,
    required this.onDismiss,
    this.onPlaceSave,
  });

  final Rect? sourceRect;
  final Rect? Function() measureTargetBackRect;
  final TextEditingController controller;
  final FocusNode focusNode;
  final List<SearchPlace> results;
  final bool isLoading;
  final int shapeIndex;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<SearchPlace> onPlaceSelected;
  final ValueChanged<SearchPlace>? onPlaceSave;
  final bool Function(SearchPlace) isPlaceSaved;
  final VoidCallback onDismiss;

  @override
  State<_SearchKeyboardOverlay> createState() => _SearchKeyboardOverlayState();
}

final class _SearchKeyboardOverlayState extends State<_SearchKeyboardOverlay>
    with SingleTickerProviderStateMixin {
  static double _knownKeyboardHeight = 0.0;
  static const double _idleRadius = 28.0;
  static const double _focusedRadius = 18.0;
  static const double _targetHeight = 64.0;
  static const double _btnSize = 48.0;

  late final AnimationController _controller;
  late final Animation<double> _progress;
  late final Animation<double> _radiusProgress;
  late final Animation<double> _panelProgress;
  Rect? _returnRect;
  bool _keyboardWasVisible = false;
  bool _dismissNotified = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
      reverseDuration: const Duration(milliseconds: 340),
    );
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutExpo,
      reverseCurve: Curves.easeInExpo,
    );
    _radiusProgress = CurvedAnimation(
      parent: _controller,
      curve: AppAnimations.expressiveSpringCurve,
      reverseCurve: Curves.easeInCubic,
    );
    _panelProgress = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.28, 1.0, curve: AppAnimations.expressiveSpringCurve),
      reverseCurve: const Interval(0.60, 1.0, curve: Curves.easeInCubic),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_dismissNotified) {
        _controller.forward(from: 0.0);
        if (!widget.focusNode.hasFocus) {
          widget.focusNode.requestFocus();
        }
      }
    });
  }

  Future<void> animateBack() async {
    if (!mounted) return;
    _dismissNotified = true;
    // Remesure la taille fit en haut à droite après la saisie.
    _returnRect = widget.measureTargetBackRect() ?? widget.sourceRect;
    await _controller.reverse();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fgColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    final hintColor = isDark
        ? AppColors.snowWhite.withAlpha(0x99)
        : AppColors.inkBlack.withAlpha(0x99);
    final accentColor =
        isDark ? AppColors.darkAccentHighlight : AppColors.deepMidnightBlue;
    final btnBg = DeepBlueRelief.colorFor(isDark);

    final screenSize = MediaQuery.sizeOf(context);
    final topSafe = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final minValidKeyboard = screenSize.height * 0.22;

    if (bottomInset >= minValidKeyboard) {
      _keyboardWasVisible = true;
      if (bottomInset > _knownKeyboardHeight) {
        _knownKeyboardHeight = bottomInset;
      }
    } else if (bottomInset == 0 && _keyboardWasVisible && !_dismissNotified) {
      _dismissNotified = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onDismiss();
      });
    }

    final fallbackHeight = screenSize.height * 0.34;
    final targetKeyboardHeight = _knownKeyboardHeight >= minValidKeyboard
        ? _knownKeyboardHeight
        : fallbackHeight;
    final targetWidth = (screenSize.width - 32.0).clamp(1.0, double.infinity);
    final targetBottom = targetKeyboardHeight + 12.0;
    final targetTop = screenSize.height - targetBottom - _targetHeight;
    final targetRect = Rect.fromLTWH(16.0, targetTop, targetWidth, _targetHeight);
    final startRect = _returnRect ?? widget.sourceRect ?? targetRect;
    final maxPanelHeight =
        (targetTop - topSafe - 24.0).clamp(80.0, screenSize.height * 0.45);
    final query = widget.controller.text.trim();

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: widget.onDismiss,
          ),
        ),
        AnimatedBuilder(
          animation: _controller,
          child: AnimatedTypingTextField(
            controller: widget.controller,
            focusNode: widget.focusNode,
            autofocus: true,
            onChanged: widget.onQueryChanged,
            onSubmitted: (_) {
              if (widget.results.isNotEmpty) {
                widget.onPlaceSelected(widget.results.first);
              } else {
                widget.onDismiss();
              }
            },
            textInputAction: TextInputAction.search,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: fgColor,
            ),
            cursorColor: accentColor,
            hintText: 'Sommet, col, station…',
            hintStyle: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w400,
              color: hintColor,
            ),
          ),
          builder: (context, textFieldChild) {
            final t = _progress.value.clamp(0.0, 1.0);
            final rT = _radiusProgress.value;
            final pT = _panelProgress.value;
            final pOpacity = pT.clamp(0.0, 1.0);
            final pScale = (0.78 + 0.22 * pT).clamp(0.0, 1.06);
            final rect = Rect.lerp(startRect, targetRect, t) ?? targetRect;
            final radius = (ui.lerpDouble(_idleRadius, _focusedRadius, rT) ??
                    _focusedRadius)
                .clamp(12.0, _idleRadius);
            final startHasText = startRect.width > 64.0;
            final fieldOpacity = startHasText
                ? 1.0
                : ((rect.width - 72.0) / 40.0).clamp(0.0, 1.0);
            final startBtnSize = startHasText ? _btnSize : 56.0;
            final startBtnRight = startHasText ? 4.0 : 0.0;
            final currentBtnSize =
                ui.lerpDouble(startBtnSize, _btnSize, t) ?? _btnSize;
            final currentBtnRight =
                ui.lerpDouble(startBtnRight, 8.0, t) ?? 8.0;

            return Stack(
              children: <Widget>[
                // Panneau de résultats : jaillit depuis la barre au-dessus du clavier
                // avec ressort M3E et se rétracte dedans à la fermeture (sans jamais monter en haut).
                if (pOpacity > 0.01)
                  Positioned(
                    key: const ValueKey<String>('search_results_panel'),
                    left: 16.0,
                    right: 16.0,
                    bottom: targetBottom + _targetHeight + 10.0,
                    child: Opacity(
                      opacity: pOpacity,
                      child: Transform.translate(
                        offset: Offset(0, (1.0 - pOpacity) * 28.0),
                        child: Transform.scale(
                          scale: pScale,
                          alignment: Alignment.bottomCenter,
                          child: Material(
                            color: Colors.transparent,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight: maxPanelHeight,
                              ),
                              child: FrostedGlassSurface(
                                borderRadius: BorderRadius.circular(24),
                                padding: const EdgeInsets.all(18),
                                child: AnimatedSize(
                                  duration:
                                      AppAnimations.expressiveDefaultDuration,
                                  curve: Curves.easeOutCubic,
                                  alignment: Alignment.bottomCenter,
                                  child: SingleChildScrollView(
                                    child: SizedBox(
                                      width: double.infinity,
                                      child: _buildPanelContent(isDark, query),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                // Barre de recherche au-dessus du clavier :
                // L'input blanc surgit de sous le bouton accent (qui reste au premier plan).
                Positioned(
                  key: const ValueKey<String>('search_bar_input'),
                  left: rect.left,
                  top: rect.top,
                  width: rect.width,
                  height: rect.height,
                  child: RepaintBoundary(
                    child: Material(
                      color: Colors.transparent,
                      child: Stack(
                        alignment: Alignment.centerRight,
                        children: <Widget>[
                          // 1. Fond blanc de l'input qui émerge de sous le bouton
                          Positioned.fill(
                            child: Opacity(
                              opacity: ((rect.width - 56.0) / 48.0)
                                  .clamp(0.0, 1.0),
                              child: FrostedGlassSurface(
                                borderRadius: BorderRadius.circular(radius),
                                blueSheen: true,
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                          // 2. Champ texte toujours monté (zéro démontage, visible pendant tout le trajet)
                          Positioned(
                            left: 20,
                            right: currentBtnSize + currentBtnRight + 8,
                            top: 0,
                            bottom: 0,
                            child: ClipRect(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Opacity(
                                  opacity: fieldOpacity,
                                  child: textFieldChild ?? const SizedBox(),
                                ),
                              ),
                            ),
                          ),
                          // 3. Gros bouton recherche accent toujours au premier plan
                          Positioned(
                            right: currentBtnRight,
                            top: 0,
                            bottom: 0,
                            child: Center(
                              child: GestureDetector(
                                onTap: () {
                                  CimeHaptics.selection();
                                  if (widget.results.isNotEmpty) {
                                    widget.onPlaceSelected(
                                      widget.results.first,
                                    );
                                  } else {
                                    widget.onDismiss();
                                  }
                                },
                                behavior: HitTestBehavior.opaque,
                                child: _MorphingSearchButton(
                                  size: currentBtnSize,
                                  shapeIndex: widget.shapeIndex,
                                  backgroundColor: btnBg,
                                  iconColor: AppColors.pureWhite,
                                  icon: Icons.search_rounded,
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
      ],
    );
  }

  Widget _buildPanelContent(bool isDark, String query) {
    final mutedColor = isDark
        ? AppColors.snowWhite.withAlpha(0xB3)
        : AppColors.inkBlack.withAlpha(0xB3);

    if (query.length < 2) {
      return Text(
        'Tapez pour rechercher un sommet, un col ou une station',
        style: TextStyle(fontSize: 14, color: mutedColor),
      );
    }

    if (widget.isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: CimeLoader(
            size: 26,
            color: isDark ? AppColors.snowWhite : AppColors.deepMidnightBlue,
          ),
        ),
      );
    }

    if (widget.results.isEmpty) {
      return Text(
        'Aucun résultat pour « $query »',
        style: TextStyle(fontSize: 14, color: mutedColor),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var i = 0; i < widget.results.length; i++) ...<Widget>[
          _ResultRow(
            place: widget.results[i],
            isSaved: widget.isPlaceSaved(widget.results[i]),
            onTap: () => widget.onPlaceSelected(widget.results[i]),
            onSave: widget.onPlaceSave != null
                ? () => widget.onPlaceSave?.call(widget.results[i])
                : null,
          ),
          if (i < widget.results.length - 1) const SizedBox(height: 14),
        ],
      ],
    );
  }
}

/// Bouton recherche dont la forme organique M3 Expressive morphose à chaque lettre.
final class _MorphingSearchButton extends StatefulWidget {
  const _MorphingSearchButton({
    required this.size,
    required this.shapeIndex,
    required this.backgroundColor,
    required this.iconColor,
    required this.icon,
  });

  final double size;
  final int shapeIndex;
  final Color backgroundColor;
  final Color iconColor;
  final IconData icon;

  @override
  State<_MorphingSearchButton> createState() => _MorphingSearchButtonState();
}

final class _MorphingSearchButtonState extends State<_MorphingSearchButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _anim;
  int _fromShape = 0;
  int _toShape = 0;

  @override
  void initState() {
    super.initState();
    _fromShape = widget.shapeIndex % 5;
    _toShape = _fromShape;
    _ctrl = AnimationController(
      vsync: this,
      duration: AppAnimations.expressiveDefaultDuration,
    )..value = 1.0;
    _anim = CurvedAnimation(
      parent: _ctrl,
      curve: AppAnimations.expressiveSpringCurve,
    );
  }

  @override
  void didUpdateWidget(covariant _MorphingSearchButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shapeIndex != widget.shapeIndex) {
      _fromShape = _toShape;
      _toShape = widget.shapeIndex % 5;
      _ctrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          AnimatedBuilder(
            animation: _anim,
            builder: (context, _) {
              return CustomPaint(
                size: Size.square(widget.size),
                painter: _M3KeystrokeShapePainter(
                  fromShape: _fromShape,
                  toShape: _toShape,
                  morphT: _anim.value,
                  color: widget.backgroundColor,
                ),
              );
            },
          ),
          CustomPaint(
            size: const Size.square(22),
            painter: _SleekSearchIconPainter(color: widget.iconColor),
          ),
        ],
      ),
    );
  }
}

/// Loupe minimaliste dessinée au trait arrondi (plus moderne que `Icons.search_rounded`).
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

final class _M3KeystrokeShapePainter extends CustomPainter {
  const _M3KeystrokeShapePainter({
    required this.fromShape,
    required this.toShape,
    required this.morphT,
    required this.color,
  });

  final int fromShape;
  final int toShape;
  final double morphT;
  final Color color;

  static double _shapeRadius(int shape, double theta) {
    return switch (shape % 5) {
      0 => 1.0, // Cercle classique (défaut)
      1 => 0.96 + 0.045 * math.cos(4.0 * theta).abs(), // Squircle doux
      2 => 0.92 + 0.075 * math.cos(6.0 * theta), // Cookie 6 lobes doux
      3 => 0.91 + 0.085 * math.cos(4.0 * theta), // Trèfle 4 lobes doux
      _ => 0.94 + 0.055 * math.cos(10.0 * theta), // Nuage doux
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final baseR = (size.shortestSide * 0.5) * 0.96;
    const int samples = 72;
    final path = Path();

    for (int i = 0; i <= samples; i++) {
      final theta = (i / samples) * math.pi * 2;
      final rA = _shapeRadius(fromShape, theta);
      final rB = _shapeRadius(toShape, theta);
      final r = (rA + (rB - rA) * morphT) * baseR;
      final x = center.dx + r * math.cos(theta);
      final y = center.dy + r * math.sin(theta);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(_M3KeystrokeShapePainter oldDelegate) =>
      oldDelegate.fromShape != fromShape ||
      oldDelegate.toShape != toShape ||
      oldDelegate.morphT != morphT ||
      oldDelegate.color != color;
}

final class _ResultRow extends StatelessWidget {
  const _ResultRow({
    required this.place,
    required this.isSaved,
    required this.onTap,
    this.onSave,
  });

  final SearchPlace place;
  final bool isSaved;
  final VoidCallback onTap;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fgColor = isDark ? AppColors.snowWhite : AppColors.inkBlack;
    return Row(
      children: <Widget>[
        Expanded(
          child: GestureDetector(
            onTap: onTap,
            behavior: HitTestBehavior.opaque,
            child: Row(
              children: <Widget>[
                Icon(
                  place.isLocalTrack
                      ? Icons.route_rounded
                      : Icons.place_rounded,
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
        if (!place.isLocalTrack && onSave != null) ...<Widget>[
          const SizedBox(width: 8),
          GestureDetector(
            onTap: isSaved ? null : onSave,
            behavior: HitTestBehavior.opaque,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                size: 21,
                color: isSaved ? fgColor : fgColor.withAlpha(0xB3),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
