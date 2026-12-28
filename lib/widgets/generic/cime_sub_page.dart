// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';

/// Route globale pour toutes les sous-pages de l'application :
/// utilise la transition native Material 3 (`PredictiveBackPageTransitionsBuilder`)
/// avec zoom/fondu M3 et geste Predictive Back natif Android.
final class CimeSubPageRoute<T> extends MaterialPageRoute<T> {
  static const PageTransitionsBuilder _m3Transition =
      PredictiveBackPageTransitionsBuilder();

  CimeSubPageRoute({required super.builder});

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return _m3Transition.buildTransitions<T>(
      this,
      context,
      animation,
      secondaryAnimation,
      child,
    );
  }
}

/// Gabarit global de sous-page Cime (Large Top App Bar Material 3 Expressive) :
/// - En-tête fixe avec bouton retour rond à gauche et actions éventuelles à droite
/// - Grand titre expressif (`32 px`) en haut du contenu avec marges généreuses
/// - Au scroll, le titre remonte, se réduit (`19 px`) et vient se caler dans la
///   barre fixe juste à droite du bouton retour.
final class CimeSubPage extends StatefulWidget {
  const CimeSubPage({
    super.key,
    required this.title,
    this.children = const <Widget>[],
    this.trailing,
    this.body,
    this.onBack,
    this.slivers,
    this.pinnedTitle = false,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final Widget? body;
  final VoidCallback? onBack;
  final List<Widget>? slivers;
  final bool pinnedTitle;

  /// Ouvre une sous-page globale avec la transition native Material 3.
  static Future<T?> push<T>(
    BuildContext context, {
    required WidgetBuilder builder,
  }) {
    return Navigator.of(context).push<T>(CimeSubPageRoute<T>(builder: builder));
  }

  @override
  State<CimeSubPage> createState() => _CimeSubPageState();
}

final class _CimeSubPageState extends State<CimeSubPage> {
  static const double _headerHeight = 66.0;
  static const double _titleTopGap = 64.0;
  static const double _titleBottomGap = 30.0;
  static const double _expandedTitleBoxHeight = 44.0;
  static const double _collapseDistance = 144.0;

  final ScrollController _scrollController = ScrollController();
  double _scrollOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  SystemUiOverlayStyle _overlayStyleFor(bool isDark) => SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    SystemChrome.setSystemUIOverlayStyle(_overlayStyleFor(isDark));
  }

  void _onScroll() {
    final next = _scrollController.hasClients
        ? _scrollController.offset.clamp(0.0, _collapseDistance + 20.0)
        : 0.0;
    if ((next - _scrollOffset).abs() > 0.25) {
      setState(() => _scrollOffset = next);
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = AppColors.scaffoldBg(isDark);
    final titleColor = AppColors.primaryText(isDark);
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final bottomPadding = viewPadding.bottom + 40.0;
    final customBody = widget.body;
    final trailingWidget = widget.trailing;

    final t = widget.pinnedTitle
        ? 1.0
        : (_scrollOffset / _collapseDistance).clamp(0.0, 1.0);

    final expandedTop = viewPadding.top + _headerHeight + _titleTopGap;
    final collapsedTop = viewPadding.top + (_headerHeight - 26.0) * 0.5;
    final titleTop = ui.lerpDouble(expandedTop, collapsedTop, t) ??
        collapsedTop;

    final expandedLeft = AppDimensions.screenMargin;
    final collapsedLeft = AppDimensions.screenMargin + 46.0 + 14.0;
    final titleLeft = ui.lerpDouble(expandedLeft, collapsedLeft, t) ??
        collapsedLeft;

    // Réserve l'espace des boutons de droite quand le titre entre dans la barre fixe.
    final collapsedRight = trailingWidget != null
        ? AppDimensions.screenMargin + 162.0
        : AppDimensions.screenMargin;
    final titleRight = ui.lerpDouble(
          AppDimensions.screenMargin,
          collapsedRight,
          t,
        ) ??
        AppDimensions.screenMargin;

    final fontSize = ui.lerpDouble(32.0, 19.0, t) ?? 19.0;
    final letterSpacing = ui.lerpDouble(-0.9, -0.3, t) ?? -0.3;

    final customSlivers = widget.slivers;
    final contentTopPad =
        expandedTop + _expandedTitleBoxHeight + _titleBottomGap;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _overlayStyleFor(isDark),
      child: Scaffold(
        backgroundColor: bgColor,
        body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: customBody ??
                (customSlivers != null
                    ? CustomScrollView(
                        controller: _scrollController,
                        scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                        slivers: <Widget>[
                          SliverToBoxAdapter(
                            child: SizedBox(height: contentTopPad),
                          ),
                          ...customSlivers,
                        ],
                      )
                    : ListView(
                        controller: _scrollController,
                        padding: EdgeInsets.fromLTRB(
                          AppDimensions.screenMargin,
                          contentTopPad,
                          AppDimensions.screenMargin,
                          bottomPadding,
                        ),
                        children: widget.children,
                      )),
          ),
          // En-tête fixe 100 % opaque à bordure nette
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: viewPadding.top + _headerHeight,
            child: IgnorePointer(
              child: ColoredBox(color: bgColor),
            ),
          ),
          // Boutons fixes (retour à gauche, actions éventuelles à droite)
          Positioned(
            top: viewPadding.top,
            left: AppDimensions.screenMargin,
            right: AppDimensions.screenMargin,
            height: _headerHeight,
            child: Row(
              children: <Widget>[
                CimeCloseButton(
                  size: 46,
                  icon: Icons.arrow_back_rounded,
                  iconSize: 22,
                  onTap: widget.onBack ?? () => Navigator.of(context).maybePop(),
                ),
                const Spacer(),
                if (trailingWidget != null) trailingWidget,
              ],
            ),
          ),
          // Titre fluide qui remonte et se cale à droite du bouton retour au scroll
          Positioned(
            top: titleTop,
            left: titleLeft,
            right: titleRight,
            child: IgnorePointer(
              child: Text(
                widget.title,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: letterSpacing,
                  height: 1.15,
                  color: titleColor,
                ),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}
