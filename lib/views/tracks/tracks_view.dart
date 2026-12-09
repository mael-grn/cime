import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/delete_track_dialog.dart';
import 'package:cime/models/track.dart';
import 'package:cime/widgets/expandable_track_card.dart';
import 'package:cime/widgets/page_bottom_artwork.dart';

/// Vue des traces & activités triées du plus récent au plus ancien.
/// Utilise `AnimatedList` pour insérer avec animation en haut toute nouvelle
/// activité terminée ou trace GPX importée, en poussant les autres vers le bas.
final class TracksView extends StatefulWidget {
  const TracksView({super.key});

  @override
  State<TracksView> createState() => _TracksViewState();
}

final class _TracksViewState extends State<TracksView> {
  final GlobalKey<AnimatedListState> _listKey = GlobalKey<AnimatedListState>();
  final List<Track> _items = <Track>[];
  TrackController? _controller;
  String? _expandedTrackId;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ctrl = AppScope.of(context).trackController;
    if (_controller != ctrl) {
      _controller?.removeListener(_syncFromController);
      _controller = ctrl;
      _items
        ..clear()
        ..addAll(ctrl.tracks);
      ctrl.addListener(_syncFromController);
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_syncFromController);
    super.dispose();
  }

  void _syncFromController() {
    final ctrl = _controller;
    if (ctrl == null || !mounted) return;
    final latest = ctrl.tracks;
    final wasEmpty = _items.isEmpty;

    // 1. Nouvelles entrées insérées en haut (ordre chronologique inversé)
    final existingIds = _items.map((t) => t.id).toSet();
    final added = latest.where((t) => !existingIds.contains(t.id)).toList();
    for (var i = added.length - 1; i >= 0; i--) {
      _items.insert(0, added[i]);
      _listKey.currentState?.insertItem(
        0,
        duration: const Duration(milliseconds: 560),
      );
    }

    // 2. Entrées supprimées ailleurs
    final latestIds = latest.map((t) => t.id).toSet();
    for (var i = _items.length - 1; i >= 0; i--) {
      if (!latestIds.contains(_items[i].id)) {
        final removed = _items.removeAt(i);
        _listKey.currentState?.removeItem(
          i,
          (context, animation) => _buildRemovedItem(removed, animation),
          duration: const Duration(milliseconds: 340),
        );
      }
    }

    if (wasEmpty != _items.isEmpty) {
      setState(() {});
    }
  }

  Future<void> _deleteTrack(Track track) async {
    final confirmed = await DeleteTrackDialog.show(context, track: track);
    if (!confirmed || !mounted) return;

    final index = _items.indexWhere((t) => t.id == track.id);
    if (index == -1) return;

    final scope = AppScope.of(context);
    final removed = _items.removeAt(index);
    if (_expandedTrackId == track.id || _items.isEmpty) {
      setState(() {
        if (_expandedTrackId == track.id) {
          _expandedTrackId = null;
        }
      });
    }
    _listKey.currentState?.removeItem(
      index,
      (context, animation) => _buildRemovedItem(removed, animation),
      duration: const Duration(milliseconds: 440),
    );
    scope.mapController.hideTrack(track.id);
    scope.trackController.removeTrack(track.id);
  }

  Widget _buildRemovedItem(Track track, Animation<double> animation) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppAnimations.appleCurve,
    );
    return SizeTransition(
      sizeFactor: curved,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.86, end: 1.0).animate(curved),
          alignment: Alignment.center,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppDimensions.screenMargin,
              0,
              AppDimensions.screenMargin,
              14,
            ),
            child: ExpandableTrackCard(
              track: track,
              isExpanded: false,
              isVisibleOnMap: false,
              onToggleExpand: () {},
              onToggleMapVisibility: () {},
              onOpenOnMap: () {},
              onDelete: () {},
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mapController = AppScope.of(context).mapController;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ColoredBox(
      color: isDark ? const Color(0xFF0A0F1A) : AppColors.snowWhite,
      child: Stack(
        children: <Widget>[
          // Illustration montagne en arrière-plan (floutée par les tuiles en verre dépoli).
          const Align(
            alignment: Alignment.bottomCenter,
            child: IgnorePointer(
              child: PageBottomArtwork(
                tab: AppTab.tracks,
                assetPath: 'assets/images/bg_1.png',
              ),
            ),
          ),
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: mapController,
                builder: (context, _) {
                  return Stack(
                    children: <Widget>[
                      AnimatedList(
                        key: _listKey,
                        initialItemCount: _items.length,
                        clipBehavior: Clip.none,
                        padding: const EdgeInsets.fromLTRB(0, 18, 0, 210),
                        itemBuilder: (context, index, animation) {
                          final track = _items[index];
                          final curved = CurvedAnimation(
                            parent: animation,
                            curve: AppAnimations.appleCurve,
                          );
                          return SizeTransition(
                            sizeFactor: curved,
                            alignment: Alignment.topCenter,
                            child: FadeTransition(
                              opacity: curved,
                              child: SlideTransition(
                                position: Tween<Offset>(
                                  begin: const Offset(0, -0.22),
                                  end: Offset.zero,
                                ).animate(curved),
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppDimensions.screenMargin,
                                    0,
                                    AppDimensions.screenMargin,
                                    14,
                                  ),
                                  child: ExpandableTrackCard(
                                    key: ValueKey<String>(track.id),
                                    track: track,
                                    isExpanded: _expandedTrackId == track.id,
                                    isVisibleOnMap:
                                        mapController.isTrackVisible(track.id),
                                    onToggleExpand: () => setState(() {
                                      _expandedTrackId =
                                          _expandedTrackId == track.id
                                              ? null
                                              : track.id;
                                    }),
                                    onToggleMapVisibility: () => mapController
                                        .toggleTrackVisibility(track),
                                    onOpenOnMap: () {
                                      final scope = AppScope.of(context);
                                      scope.mapController.focusOnTrack(track);
                                      scope.navigationController
                                          .selectTab(AppTab.map);
                                    },
                                    onDelete: () => _deleteTrack(track),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                      IgnorePointer(
                        child: AnimatedOpacity(
                          opacity: _items.isEmpty ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 320),
                          curve: AppAnimations.appleCurve,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(36, 0, 36, 150),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.route_rounded,
                                    size: 28,
                                    color: isDark
                                        ? AppColors.snowWhite
                                        : AppColors.inkBlack,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Aucune activité',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? AppColors.snowWhite
                                          : AppColors.deepMidnightBlue,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Démarre une activité ou importe manuellement un GPX.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      height: 1.4,
                                      color: AppColors.neutralGray,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
