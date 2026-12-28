// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/confirm_delete_carnet_dialog.dart';
import 'package:cime/dialogs/delete_track_dialog.dart';
import 'package:cime/dialogs/folder_picker_dialog.dart';
import 'package:cime/models/carnet_node.dart';
import 'package:cime/models/track.dart';
import 'package:cime/views/tracks/track_detail_page.dart';
import 'package:cime/widgets/specific/tracks/carnet_folder_card.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';
import 'package:cime/widgets/specific/tracks/library_animated_column.dart';
import 'package:cime/widgets/specific/tracks/library_pinned_grid.dart';
import 'package:cime/widgets/generic/scroll_nav_fade_wrapper.dart';
import 'package:cime/widgets/specific/tracks/track_summary_card.dart';
import 'package:cime/widgets/specific/tracks/tracks_selection_bar.dart';

/// Sous-page affichant l'intégralité du contenu de la Bibliothèque
/// (dossiers, sous-dossiers, activités, tracés et points enregistrés).
final class LibraryAllContentPage extends StatefulWidget {
  const LibraryAllContentPage({super.key, this.embedded = false});

  final bool embedded;

  static Future<void> push(BuildContext context) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => const LibraryAllContentPage(),
    );
  }

  @override
  State<LibraryAllContentPage> createState() => _LibraryAllContentPageState();
}

final class _LibraryAllContentPageState extends State<LibraryAllContentPage> {
  final GlobalKey<SliverAnimatedListState> _listKey =
      GlobalKey<SliverAnimatedListState>();
  final List<Track> _items = <Track>[];
  final Set<String> _selectedIds = <String>{};
  TrackController? _controller;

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
        duration: const Duration(milliseconds: 620),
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

    // 3. Synchronise les métadonnées modifiées (ex. dossier assigné)
    final byId = <String, Track>{for (final t in latest) t.id: t};
    var metadataChanged = false;
    for (var i = 0; i < _items.length; i++) {
      final updated = byId[_items[i].id];
      if (updated != null && updated.folderName != _items[i].folderName) {
        _items[i] = updated;
        metadataChanged = true;
      }
    }

    if (wasEmpty != _items.isEmpty || metadataChanged || mounted) {
      setState(() {});
    }
  }

  void _toggleSelection(String trackId) {
    setState(() {
      if (!_selectedIds.remove(trackId)) {
        _selectedIds.add(trackId);
      }
    });
    AppScope.of(context).navigationController.setSelectionMode(
          _selectedIds.isNotEmpty,
        );
  }

  void _clearSelection() {
    if (_selectedIds.isEmpty) return;
    setState(() => _selectedIds.clear());
    AppScope.of(context).navigationController.setSelectionMode(false);
  }

  List<CarnetNode> _currentVisibleNodes(TrackController ctrl) {
    final all = CarnetNode.buildChildren(
      folders: ctrl.folders,
      tracks: ctrl.tracks,
      parentId: ctrl.currentFolderId,
    );
    if (ctrl.currentFolderId != null) return all;
    // Un élément épinglé n'apparaît plus dans la liste principale.
    return all.where((n) => !ctrl.isPinned(n.id)).toList(growable: false);
  }

  List<CarnetNode> _pinnedNodes(TrackController ctrl) {
    final allRoot = CarnetNode.buildChildren(
      folders: ctrl.folders,
      tracks: ctrl.tracks,
      parentId: null,
    );
    final byId = <String, CarnetNode>{for (final n in allRoot) n.id: n};
    return <CarnetNode>[
      for (final id in ctrl.pinnedIds)
        ?byId[id],
    ];
  }

  void _togglePinSelected() {
    final scope = AppScope.of(context);
    final ctrl = scope.trackController;
    final ids = _selectedIds.toList(growable: false);
    if (ids.isEmpty) return;

    final allPinned = ids.every(ctrl.isPinned);
    if (allPinned) {
      for (final id in ids) {
        ctrl.unpin(id);
      }
      return;
    }

    // Mix ou aucun épinglé : épingle tous les éléments non encore épinglés (max 4).
    var hitLimit = false;
    for (final id in ids) {
      if (ctrl.isPinned(id)) continue;
      if (!ctrl.togglePin(id)) {
        hitLimit = true;
        break;
      }
    }
    if (hitLimit && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 4 éléments épinglés.')),
      );
    }
  }

  List<CarnetNode> _selectedNodes(TrackController ctrl) {
    final all = CarnetNode.buildChildren(
      folders: ctrl.folders,
      tracks: ctrl.tracks,
      parentId: ctrl.currentFolderId,
    );
    return all
        .where((n) => _selectedIds.contains(n.id))
        .toList(growable: false);
  }

  void _showSelectedOnMap() {
    final scope = AppScope.of(context);
    final tracks = <Track>[
      for (final node in _selectedNodes(scope.trackController))
        ...node.allTracks,
    ];
    scope.mapController.showTracks(tracks);
  }

  void _hideSelectedFromMap() {
    final scope = AppScope.of(context);
    final trackIds = <String>[
      for (final node in _selectedNodes(scope.trackController))
        for (final t in node.allTracks) t.id,
    ];
    scope.mapController.hideTracks(trackIds);
  }

  Future<void> _addSelectedToFolder() async {
    final scope = AppScope.of(context);
    final ctrl = scope.trackController;
    final selectedTrackIds = _selectedNodes(ctrl)
        .whereType<CarnetTrackLeaf>()
        .map((l) => l.track.id)
        .toList(growable: false);
    if (selectedTrackIds.isEmpty) {
      _clearSelection();
      return;
    }

    final candidateFolders = ctrl.folders
        .where((f) => f.id != ctrl.currentFolderId)
        .toList(growable: false);

    final result = await FolderPickerDialog.show(
      context,
      folders: candidateFolders,
      showRootOption: ctrl.currentFolderId != null,
      onCreateFolder: ctrl.createFolder,
    );
    if (result == null || !mounted) return;

    String? targetFolderId;
    if (!result.isRoot) {
      targetFolderId = result.existingFolderId;
      final newName = result.newFolderName;
      if (targetFolderId == null && newName != null) {
        final created = ctrl.createFolder(newName);
        targetFolderId = created?.id;
      }
      if (targetFolderId == null) return;
    }

    ctrl.moveTracksToFolder(
      trackIds: selectedTrackIds,
      targetFolderId: targetFolderId,
    );
    _clearSelection();
  }

  Future<void> _deleteSelected() async {
    if (_selectedIds.isEmpty) return;
    final scope = AppScope.of(context);
    final nodes = _selectedNodes(scope.trackController);
    if (nodes.isEmpty) return;

    final folderIds = nodes
        .whereType<CarnetFolderComposite>()
        .map((f) => f.id)
        .toList(growable: false);
    final leafTrackIds = nodes
        .whereType<CarnetTrackLeaf>()
        .map((l) => l.track.id)
        .toList(growable: false);
    final allAffectedTrackIds = <String>{
      for (final node in nodes)
        for (final t in node.allTracks) t.id,
    };

    final confirmed = await ConfirmDeleteCarnetDialog.show(
      context,
      folderCount: folderIds.length,
      trackCount: allAffectedTrackIds.length,
    );
    if (!confirmed || !mounted) return;

    _clearSelection();
    scope.mapController.hideTracks(allAffectedTrackIds);
    if (folderIds.isNotEmpty) {
      scope.trackController.removeFolders(folderIds);
    }
    if (leafTrackIds.isNotEmpty) {
      scope.trackController.removeTracks(leafTrackIds);
    }
  }

  Future<bool> _deleteTrack(Track track) async {
    final confirmed = await DeleteTrackDialog.show(context, track: track);
    if (!confirmed || !mounted) return false;

    final index = _items.indexWhere((t) => t.id == track.id);
    if (index == -1) return false;

    final scope = AppScope.of(context);
    final removed = _items.removeAt(index);
    if (_items.isEmpty) {
      setState(() {});
    }
    _listKey.currentState?.removeItem(
      index,
      (context, animation) => _buildRemovedItem(removed, animation),
      duration: const Duration(milliseconds: 440),
    );
    scope.mapController.hideTrack(track.id);
    scope.trackController.removeTrack(track.id);
    return true;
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
            child: TrackSummaryCard(
              track: track,
              onTap: () {},
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final mapController = scope.mapController;
    final settingsController = scope.settingsController;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final body = ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[
          mapController,
          settingsController,
          scope.trackController,
        ]),
        builder: (context, _) {
          final viewPadding = MediaQuery.viewPaddingOf(context);
          final topPadding = viewPadding.top + (widget.embedded ? 18.0 : 68.0);
          final bottomPadding =
              viewPadding.bottom + (widget.embedded ? 110.0 : 40.0);

          final ctrl = scope.trackController;
          final currentFolderId = ctrl.currentFolderId;
          final currentFolder = currentFolderId == null
              ? null
              : ctrl.folders.where((f) => f.id == currentFolderId).firstOrNull;
          final visibleNodes = _currentVisibleNodes(ctrl);
          final pinnedNodes =
              currentFolderId == null ? _pinnedNodes(ctrl) : const <CarnetNode>[];

          return PopScope(
            canPop: _selectedIds.isEmpty && currentFolderId == null,
            onPopInvokedWithResult: (didPop, _) {
              if (didPop) return;
              if (_selectedIds.isNotEmpty) {
                _clearSelection();
              } else {
                ctrl.popFolder();
              }
            },
            child: Stack(
            children: <Widget>[
              ScrollNavFadeWrapper(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: AppAnimations.appleCurve,
                  switchOutCurve: AppAnimations.appleReverseCurve,
                  layoutBuilder: (currentChild, previousChildren) {
                    return Stack(
                      alignment: Alignment.topCenter,
                      children: <Widget>[
                        ...previousChildren,
                        ?currentChild,
                      ],
                    );
                  },
                  transitionBuilder: (child, animation) {
                    final isFolderChild =
                        child.key != const ValueKey<String>('__root__');
                    final beginOffset = isFolderChild
                        ? const Offset(1.0, 0.0)
                        : const Offset(-0.32, 0.0);
                    return SlideTransition(
                      position: Tween<Offset>(
                        begin: beginOffset,
                        end: Offset.zero,
                      ).animate(animation),
                      child: FadeTransition(
                        opacity: animation,
                        child: child,
                      ),
                    );
                  },
                  child: currentFolder != null
                      ? CimeSubPage(
                          key: ValueKey<String>(currentFolder.id),
                          title: currentFolder.name,
                          onBack: () {
                            _clearSelection();
                            ctrl.popFolder();
                          },
                          slivers: <Widget>[
                            SliverPadding(
                              padding: EdgeInsets.only(bottom: bottomPadding),
                              sliver: SliverList.builder(
                                itemCount: visibleNodes.length,
                                itemBuilder: (context, index) {
                                  final node = visibleNodes[index];
                                  final count = visibleNodes.length;
                                  final topR = Radius.circular(
                                    index == 0 ? 24.0 : 6.0,
                                  );
                                  final bottomR = Radius.circular(
                                    index == count - 1 ? 24.0 : 6.0,
                                  );
                                  final itemRadius = BorderRadius.only(
                                    topLeft: topR,
                                    topRight: topR,
                                    bottomLeft: bottomR,
                                    bottomRight: bottomR,
                                  );
                                  return RepaintBoundary(
                                    child: Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        AppDimensions.screenMargin,
                                        0,
                                        AppDimensions.screenMargin,
                                        index < count - 1 ? 3.5 : 0,
                                      ),
                                      child: switch (node) {
                                        CarnetFolderComposite() =>
                                          CarnetFolderCard(
                                            key: ValueKey<String>(node.id),
                                            folder: node,
                                            borderRadius: itemRadius,
                                            isSelected:
                                                _selectedIds.contains(node.id),
                                            onLongPress: () =>
                                                _toggleSelection(node.id),
                                            onTap: () {
                                              if (_selectedIds.isNotEmpty) {
                                                _toggleSelection(node.id);
                                                return;
                                              }
                                              ctrl.openFolder(node.id);
                                            },
                                          ),
                                        CarnetTrackLeaf(:final track) =>
                                          TrackSummaryCard(
                                            key: ValueKey<String>(track.id),
                                            track: track,
                                            borderRadius: itemRadius,
                                            isSelected:
                                                _selectedIds.contains(track.id),
                                            onLongPress: () =>
                                                _toggleSelection(track.id),
                                            onTap: () {
                                              if (_selectedIds.isNotEmpty) {
                                                _toggleSelection(track.id);
                                                return;
                                              }
                                              TrackDetailPage.push(
                                                context,
                                                track: track,
                                                mapController:
                                                    scope.mapController,
                                                onOpenOnMap: () {
                                                  scope.mapController
                                                      .focusOnTrack(track);
                                                  scope.navigationController
                                                      .selectTab(AppTab.map);
                                                },
                                                onDelete: () =>
                                                    _deleteTrack(track),
                                              );
                                            },
                                          ),
                                      },
                                    ),
                                  );
                                },
                              ),
                            ),
                            if (visibleNodes.isEmpty)
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 48),
                                  child: Center(
                                    child: Text(
                                      'Dossier vide',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w500,
                                        color: AppColors.secondaryText(isDark),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        )
                      : CustomScrollView(
                          key: const ValueKey<String>('__root__'),
                          scrollCacheExtent:
                              const ScrollCacheExtent.pixels(600),
                          slivers: <Widget>[
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.only(top: topPadding),
                                child: LibraryPinnedGrid(
                                  nodes: pinnedNodes,
                                  selectedIds: _selectedIds,
                                  onToggleSelect: (node) =>
                                      _toggleSelection(node.id),
                                  onTapNode: (node) {
                                    if (_selectedIds.isNotEmpty) {
                                      _toggleSelection(node.id);
                                      return;
                                    }
                                    switch (node) {
                                      case CarnetFolderComposite(:final folder):
                                        ctrl.openFolder(folder.id);
                                      case CarnetTrackLeaf(:final track):
                                        TrackDetailPage.push(
                                          context,
                                          track: track,
                                          mapController: scope.mapController,
                                          onOpenOnMap: () {
                                            scope.mapController
                                                .focusOnTrack(track);
                                            scope.navigationController
                                                .selectTab(AppTab.map);
                                          },
                                          onDelete: () => _deleteTrack(track),
                                        );
                                    }
                                  },
                                ),
                              ),
                            ),
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.only(bottom: bottomPadding),
                                child: LibraryAnimatedColumn<CarnetNode>(
                                  items: visibleNodes,
                                  idOf: (n) => n.id,
                                  itemBuilder: (context, node, index, count) {
                                    final topR =
                                        Radius.circular(index == 0 ? 24.0 : 6.0);
                                    final bottomR = Radius.circular(
                                      index == count - 1 ? 24.0 : 6.0,
                                    );
                                    final itemRadius = BorderRadius.only(
                                      topLeft: topR,
                                      topRight: topR,
                                      bottomLeft: bottomR,
                                      bottomRight: bottomR,
                                    );
                                    return RepaintBoundary(
                                      child: Padding(
                                        padding: EdgeInsets.fromLTRB(
                                          AppDimensions.screenMargin,
                                          0,
                                          AppDimensions.screenMargin,
                                          index < count - 1 ? 3.5 : 0,
                                        ),
                                        child: switch (node) {
                                          CarnetFolderComposite() =>
                                            CarnetFolderCard(
                                              key: ValueKey<String>(node.id),
                                              folder: node,
                                              borderRadius: itemRadius,
                                              isSelected: _selectedIds
                                                  .contains(node.id),
                                              onLongPress: () =>
                                                  _toggleSelection(node.id),
                                              onTap: () {
                                                if (_selectedIds.isNotEmpty) {
                                                  _toggleSelection(node.id);
                                                  return;
                                                }
                                                ctrl.openFolder(node.id);
                                              },
                                            ),
                                          CarnetTrackLeaf(:final track) =>
                                            TrackSummaryCard(
                                              key: ValueKey<String>(track.id),
                                              track: track,
                                              borderRadius: itemRadius,
                                              isSelected: _selectedIds
                                                  .contains(track.id),
                                              onLongPress: () =>
                                                  _toggleSelection(track.id),
                                              onTap: () {
                                                if (_selectedIds.isNotEmpty) {
                                                  _toggleSelection(track.id);
                                                  return;
                                                }
                                                TrackDetailPage.push(
                                                  context,
                                                  track: track,
                                                  mapController:
                                                      scope.mapController,
                                                  onOpenOnMap: () {
                                                    scope.mapController
                                                        .focusOnTrack(track);
                                                    scope.navigationController
                                                        .selectTab(AppTab.map);
                                                  },
                                                  onDelete: () =>
                                                      _deleteTrack(track),
                                                );
                                              },
                                            ),
                                        },
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                    if (visibleNodes.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(36, 0, 36, 110),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  'Aucune activité',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.primaryText(isDark),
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
                  ],
                ),
                ),
              ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: Builder(
                        builder: (context) {
                          final selectedNodes = _selectedNodes(ctrl);
                          final selectedTracks = selectedNodes
                              .expand((n) => n.allTracks)
                              .toList(growable: false);
                          final allVisible = selectedTracks.isNotEmpty &&
                              selectedTracks.every(
                                (t) => mapController.isTrackVisible(t.id),
                              );
                          final allPinned = _selectedIds.isNotEmpty &&
                              _selectedIds.every(ctrl.isPinned);
                          final hasFolderOrPinned = selectedNodes.any(
                            (n) =>
                                n is CarnetFolderComposite ||
                                ctrl.isPinned(n.id),
                          );
                          return TracksSelectionBar(
                            visible: _selectedIds.isNotEmpty,
                            allVisible: allVisible,
                            showFolderAction: !hasFolderOrPinned,
                            onToggleVisibility: allVisible
                                ? _hideSelectedFromMap
                                : _showSelectedOnMap,
                            onAddToFolder: _addSelectedToFolder,
                            onDelete: _deleteSelected,
                            onTogglePin: currentFolderId == null
                                ? _togglePinSelected
                                : null,
                            isPinned: allPinned,
                            onClose: _clearSelection,
                          );
                        },
                      ),
                    ),
            ],
          ),
          );
        },
      );
    if (widget.embedded) {
      return ColoredBox(
        color: AppColors.scaffoldBg(isDark),
        child: body,
      );
    }
    return CimeSubPage(
      title: 'Tout le contenu',
      pinnedTitle: true,
      body: body,
    );
  }
}
