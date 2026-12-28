// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Expressions de l'avatar affichées au-dessus des étapes du tutoriel.
enum TutorialAvatar {
  thinking('assets/images/tutorial/tuto_thinking.png'),
  warning('assets/images/tutorial/tuto_warning.png'),
  thumbsUp('assets/images/tutorial/tuto_thumbs_up.png'),
  explaining('assets/images/tutorial/tuto_explaining.png');

  const TutorialAvatar(this.assetPath);

  final String assetPath;
}
