import 'dart:async';
import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/models/search_place.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/geocoding_service.dart';

/// Barre de recherche flottante en verre dépoli tout en haut de la carte.
final class MapSearchBar extends StatefulWidget {
  const MapSearchBar({
    super.key,
    required this.localTracks,
    required this.offlineOnly,
    required this.onPlaceSelected,
  });

  final List<Track> localTracks;
  final bool offlineOnly;
  final ValueChanged<SearchPlace> onPlaceSelected;

  @override
  State<MapSearchBar> createState() => _MapSearchBarState();
}

final class _MapSearchBarState extends State<MapSearchBar> {
  static const Duration _duration = Duration(milliseconds: 240);
  static const Curve _curve = Cubic(0.22, 1.0, 0.36, 1.0);

  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final GeocodingService _geocodingService = GeocodingService();

  Timer? _debounce;
  List<SearchPlace> _results = const <SearchPlace>[];

  @override
  void dispose() {
    _debounce?.cancel();
    _textController.dispose();
    _focusNode.dispose();
    _geocodingService.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() => _results = const <SearchPlace>[]);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 280), () async {
      final matches = await _geocodingService.search(
        value,
        localTracks: widget.localTracks,
        offlineOnly: widget.offlineOnly,
      );
      if (!mounted) return;
      setState(() => _results = matches);
    });
  }

  void _selectPlace(SearchPlace place) {
    HapticFeedback.selectionClick();
    _focusNode.unfocus();
    _textController.text = place.name;
    setState(() => _results = const <SearchPlace>[]);
    widget.onPlaceSelected(place);
  }

  void _clear() {
    _textController.clear();
    _focusNode.unfocus();
    setState(() => _results = const <SearchPlace>[]);
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _textController.text.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        ClipRRect(
          borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0x9EFFFFFF),
                borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: AppColors.inkBlack,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _textController,
                      focusNode: _focusNode,
                      onChanged: _onQueryChanged,
                      textInputAction: TextInputAction.search,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: AppColors.inkBlack,
                      ),
                      cursorColor: AppColors.inkBlack,
                      decoration: const InputDecoration(
                        hintText: 'Sommet, col, station…',
                        hintStyle: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w400,
                          color: Color(0x990A0D14),
                        ),
                        isDense: true,
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  if (hasText)
                    GestureDetector(
                      onTap: _clear,
                      behavior: HitTestBehavior.opaque,
                      child: const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.inkBlack,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        AnimatedSize(
          duration: _duration,
          curve: _curve,
          alignment: Alignment.topCenter,
          child: _results.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(22),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xD9FFFFFF),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            for (var i = 0; i < _results.length; i++) ...<Widget>[
                              _ResultRow(
                                place: _results[i],
                                onTap: () => _selectPlace(_results[i]),
                              ),
                              if (i < _results.length - 1)
                                const SizedBox(height: 12),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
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
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: <Widget>[
          Icon(
            place.isLocalTrack ? Icons.route_rounded : Icons.place_rounded,
            size: 18,
            color: AppColors.inkBlack,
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
                  style: AppTypography.listTitle,
                ),
                if (place.subtitle.isNotEmpty)
                  Text(
                    place.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.listSubtitle,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
