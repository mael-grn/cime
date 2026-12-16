import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/models/search_place.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/geocoding_service.dart';
import 'package:cime/widgets/animated_typing_text_field.dart';
import 'package:cime/widgets/cime_loader.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Barre de recherche agrandie (56px) avec panneau Frosted Glass bruité qui se
/// déploie derrière et en dessous, et gestion propre du focus clavier (zéro curseur fantôme).
final class MapSearchBar extends StatefulWidget {
  const MapSearchBar({
    super.key,
    required this.localTracks,
    required this.isActive,
    required this.onActiveChanged,
    required this.onPlaceSelected,
  });

  final List<Track> localTracks;
  final bool isActive;
  final ValueChanged<bool> onActiveChanged;
  final ValueChanged<SearchPlace> onPlaceSelected;

  @override
  State<MapSearchBar> createState() => _MapSearchBarState();
}

final class _MapSearchBarState extends State<MapSearchBar>
    with WidgetsBindingObserver {
  static const Duration _duration = Duration(milliseconds: 280);
  static const Curve _curve = AppAnimations.appleCurve;
  static const double _barHeight = 56.0;

  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final GeocodingService _geocodingService = GeocodingService();

  Timer? _debounce;
  List<SearchPlace> _results = const <SearchPlace>[];
  bool _isLoading = false;
  bool _keyboardVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(covariant MapSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isActive && oldWidget.isActive && _focusNode.hasFocus) {
      _focusNode.unfocus();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _focusNode.removeListener(_onFocusChange);
    _debounce?.cancel();
    _textController.dispose();
    _focusNode.dispose();
    _geocodingService.dispose();
    super.dispose();
  }

  /// Retire automatiquement le focus quand le clavier système se ferme
  /// (empêche la barre clignotante de rester bloquée sans clavier).
  @override
  void didChangeMetrics() {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return;
    final bottomInset = views.first.viewInsets.bottom;
    final isNowVisible = bottomInset > 0;
    if (_keyboardVisible && !isNowVisible && _focusNode.hasFocus) {
      _focusNode.unfocus();
    }
    _keyboardVisible = isNowVisible;
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus && !widget.isActive) {
      widget.onActiveChanged(true);
    }
    if (mounted) setState(() {});
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      setState(() {
        _isLoading = false;
        _results = const <SearchPlace>[];
      });
      return;
    }
    setState(() => _isLoading = true);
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
    });
  }

  void _selectPlace(SearchPlace place) {
    CimeHaptics.selection();
    _focusNode.unfocus();
    _textController.text = place.name;
    setState(() {
      _isLoading = false;
      _results = const <SearchPlace>[];
    });
    widget.onActiveChanged(false);
    widget.onPlaceSelected(place);
  }

  void _closeOrClear() {
    CimeHaptics.selection();
    if (_textController.text.isNotEmpty) {
      _textController.clear();
      setState(() {
        _isLoading = false;
        _results = const <SearchPlace>[];
      });
      return;
    }
    _focusNode.unfocus();
    widget.onActiveChanged(false);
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
    final isActive = widget.isActive;
    final query = _textController.text.trim();

    return Stack(
      alignment: Alignment.topCenter,
      children: <Widget>[
        // Panneau Frosted Glass bruité qui se déploie derrière et en dessous de la barre
        AnimatedOpacity(
          opacity: isActive ? 1.0 : 0.0,
          duration: _duration,
          curve: _curve,
          child: IgnorePointer(
            ignoring: !isActive,
            child: FrostedGlassSurface(
              borderRadius: BorderRadius.circular(28),
              child: AnimatedSize(
                duration: _duration,
                curve: _curve,
                alignment: Alignment.topCenter,
                child: isActive
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(
                          18,
                          _barHeight + 12,
                          18,
                          18,
                        ),
                        child: SizedBox(
                          width: double.infinity,
                          child: _buildPanelContent(query),
                        ),
                      )
                    : const SizedBox(
                        width: double.infinity,
                        height: _barHeight,
                      ),
              ),
            ),
          ),
        ),
        // Barre de recherche pilule agrandie au premier plan
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            if (!isActive) widget.onActiveChanged(true);
            if (!_focusNode.hasFocus) _focusNode.requestFocus();
          },
          child: FrostedGlassSurface(
            borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            blueSheen: true,
            child: SizedBox(
              height: _barHeight,
              child: Row(
                children: <Widget>[
                  GestureDetector(
                    onTap: () {
                      if (isActive) {
                        _focusNode.unfocus();
                        widget.onActiveChanged(false);
                      } else {
                        widget.onActiveChanged(true);
                        _focusNode.requestFocus();
                      }
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Icon(
                      isActive
                          ? Icons.arrow_back_rounded
                          : Icons.search_rounded,
                      size: 22,
                      color: fgColor,
                    ),
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: AnimatedTypingTextField(
                    controller: _textController,
                    focusNode: _focusNode,
                    showCursor: _focusNode.hasFocus,
                    onTap: () {
                      if (!isActive) widget.onActiveChanged(true);
                    },
                    onChanged: _onQueryChanged,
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
                ),
                if (isActive || _textController.text.isNotEmpty)
                  GestureDetector(
                    onTap: _closeOrClear,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: fgColor,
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
  }

  Widget _buildPanelContent(String query) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor = isDark
        ? AppColors.snowWhite.withAlpha(0xB3)
        : AppColors.inkBlack.withAlpha(0xB3);

    if (query.length < 2) {
      return Text(
        'Tapez pour rechercher un sommet, un col ou une station',
        style: TextStyle(
          fontSize: 14,
          color: mutedColor,
        ),
      );
    }

    if (_isLoading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: CimeLoader(
            size: 24,
            color: isDark ? AppColors.snowWhite : AppColors.deepMidnightBlue,
          ),
        ),
      );
    }

    if (_results.isEmpty) {
      return Text(
        'Aucun résultat pour « $query »',
        style: TextStyle(
          fontSize: 14,
          color: mutedColor,
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (var i = 0; i < _results.length; i++) ...<Widget>[
          _ResultRow(
            place: _results[i],
            onTap: () => _selectPlace(_results[i]),
          ),
          if (i < _results.length - 1) const SizedBox(height: 14),
        ],
      ],
    );
  }
}

final class _ResultRow extends StatelessWidget {
  const _ResultRow({required this.place, required this.onTap});

  final SearchPlace place;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: <Widget>[
          Icon(
            place.isLocalTrack ? Icons.route_rounded : Icons.place_rounded,
            size: 19,
            color: isDark
                ? AppColors.darkAccentHighlight
                : AppColors.deepMidnightBlue,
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
                    color: isDark ? AppColors.snowWhite : AppColors.inkBlack,
                  ),
                ),
                if (place.subtitle.isNotEmpty)
                  Text(
                    place.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.snowWhite.withAlpha(0xA6)
                          : AppColors.inkBlack.withAlpha(0xA6),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
