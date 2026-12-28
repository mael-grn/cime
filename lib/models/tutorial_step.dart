// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart';
import 'package:cime/enums/tutorial_avatar.dart';

/// Étape immuable d'un tutoriel contextuel (avatar + texte explicatif sans titre).
@immutable
final class TutorialStep {
  const TutorialStep({
    required this.avatar,
    required this.text,
  });

  final TutorialAvatar avatar;
  final String text;
}
