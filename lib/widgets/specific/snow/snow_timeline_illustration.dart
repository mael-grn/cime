// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/models/snow_timeline_event.dart';

/// Illustration éditoriale alpine (100 % locale/hors-ligne) sans arrière-plan,
/// avec coins arrondis adaptés à sa position dans un groupe de sections.
final class SnowTimelineIllustration extends StatelessWidget {
  const SnowTimelineIllustration({
    super.key,
    required this.event,
    this.borderRadius = const BorderRadius.all(Radius.circular(6)),
    this.height = 128,
  });

  final SnowTimelineEvent event;
  final BorderRadius borderRadius;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: borderRadius,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Image.asset(
          event.assetPath,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => Container(
            color: event.qualityAfter.color.withValues(alpha: 0.14),
          ),
        ),
      ),
    );
  }
}
