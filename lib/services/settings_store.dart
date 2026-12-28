// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/provider/user_database.dart';

/// Persistance SQLite dédiée aux préférences utilisateur (`cime_user.db` → `app_settings`).
final class SettingsStore {
  SettingsStore({UserDatabase? database})
      : _db = database ?? UserDatabase.instance;

  final UserDatabase _db;

  Future<Map<String, String>> loadAll() async {
    try {
      final db = await _db.database;
      final rows = await db.query('app_settings');
      return <String, String>{
        for (final row in rows)
          if (row['key'] is String && row['value'] is String)
            row['key'] as String: row['value'] as String,
      };
    } catch (e) {
      debugPrint('SettingsStore.loadAll error: $e');
      return const <String, String>{};
    }
  }

  Future<void> set(String key, String value) async {
    try {
      final db = await _db.database;
      await db.insert(
        'app_settings',
        <String, Object>{'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('SettingsStore.set($key) error: $e');
    }
  }

  Future<void> clearAll() async {
    try {
      final db = await _db.database;
      await db.delete('app_settings');
    } catch (e) {
      debugPrint('SettingsStore.clearAll error: $e');
    }
  }
}
