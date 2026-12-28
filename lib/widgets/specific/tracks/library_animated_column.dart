// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';

/// Colonne animée qui conserve brièvement les éléments retirés pour jouer
/// leur animation de sortie (`SizeTransition` + `FadeTransition` + `ScaleTransition`),
/// ce qui fait glisser fluidement tous les éléments situés en dessous.
final class LibraryAnimatedColumn<T> extends StatefulWidget {
  const LibraryAnimatedColumn({
    super.key,
    required this.items,
    required this.idOf,
    required this.itemBuilder,
  });

  final List<T> items;
  final String Function(T item) idOf;
  final Widget Function(BuildContext context, T item, int index, int count)
      itemBuilder;

  @override
  State<LibraryAnimatedColumn<T>> createState() =>
      _LibraryAnimatedColumnState<T>();
}

final class _LibraryAnimatedColumnState<T>
    extends State<LibraryAnimatedColumn<T>> with TickerProviderStateMixin {
  final List<String> _order = <String>[];
  final Map<String, T> _itemMap = <String, T>{};
  final Map<String, AnimationController> _controllers =
      <String, AnimationController>{};

  @override
  void initState() {
    super.initState();
    for (final item in widget.items) {
      final id = widget.idOf(item);
      _order.add(id);
      _itemMap[id] = item;
      _controllers[id] = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 300),
        reverseDuration: const Duration(milliseconds: 240),
        value: 1.0,
      );
    }
  }

  @override
  void didUpdateWidget(covariant LibraryAnimatedColumn<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final incomingIds = <String>{
      for (final item in widget.items) widget.idOf(item),
    };

    // Ajouts et mises à jour en conservant l'ordre d'origine autant que possible.
    for (var i = 0; i < widget.items.length; i++) {
      final item = widget.items[i];
      final id = widget.idOf(item);
      _itemMap[id] = item;
      final existing = _controllers[id];
      if (existing == null) {
        final ctrl = AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 300),
          reverseDuration: const Duration(milliseconds: 240),
          value: 0.0,
        );
        _controllers[id] = ctrl;
        final insertAt = i.clamp(0, _order.length);
        _order.insert(insertAt, id);
        ctrl.forward();
      } else if (existing.status == AnimationStatus.reverse ||
          existing.status == AnimationStatus.dismissed) {
        existing.forward();
      }
    }

    // Suppressions avec animation inverse avant retrait réel.
    for (final id in _order.toList(growable: false)) {
      if (!incomingIds.contains(id)) {
        final ctrl = _controllers[id];
        if (ctrl != null && ctrl.status != AnimationStatus.reverse) {
          ctrl.reverse().then((_) {
            if (!mounted) return;
            final stillPresent = widget.items.any((e) => widget.idOf(e) == id);
            if (!stillPresent) {
              setState(() {
                _order.remove(id);
                _itemMap.remove(id);
                _controllers.remove(id)?.dispose();
              });
            }
          });
        }
      }
    }
  }

  @override
  void dispose() {
    for (final ctrl in _controllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ids = _order.where(_itemMap.containsKey).toList(growable: false);
    final activeIds = ids
        .where((id) {
          final ctrl = _controllers[id];
          return ctrl != null && ctrl.status != AnimationStatus.reverse;
        })
        .toList(growable: false);
    final activeCount = activeIds.length;
    final activeIndexMap = <String, int>{
      for (var i = 0; i < activeCount; i++) activeIds[i]: i,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < ids.length; i++)
          _buildRow(
            context,
            ids[i],
            activeIndexMap[ids[i]] ?? i,
            activeIndexMap.containsKey(ids[i]) ? activeCount : ids.length,
          ),
      ],
    );
  }

  Widget _buildRow(BuildContext context, String id, int index, int count) {
    final item = _itemMap[id];
    final ctrl = _controllers[id];
    if (item == null || ctrl == null) return const SizedBox.shrink();

    final curved = CurvedAnimation(
      parent: ctrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return SizeTransition(
      key: ValueKey<String>('anim_row_$id'),
      sizeFactor: curved,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: widget.itemBuilder(context, item, index, count),
        ),
      ),
    );
  }
}
