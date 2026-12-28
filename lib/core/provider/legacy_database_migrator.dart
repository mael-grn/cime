// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/provider/user_database.dart';

/// Migre les préférences valides de l'ancienne base monolithique `cime_offline.db`
/// vers `cime_user.db`, puis supprime définitivement l'ancienne base et ses
/// fichiers WAL/SHM pour éliminer toute donnée hors-ligne orpheline.
final class LegacyDatabaseMigrator {
  const LegacyDatabaseMigrator._();

  static const String _legacyDbName = 'cime_offline.db';
  static const Set<String> _excludedLegacyKeys = <String>{
    'offline_outings_v1',
    'library_pinned_ids',
  };

  static Future<void> migrateIfNeeded({UserDatabase? userDatabase}) async {
    try {
      final dbPath = await getDatabasesPath();
      final legacyPath = p.join(dbPath, _legacyDbName);
      final legacyFile = File(legacyPath);
      if (!await legacyFile.exists()) return;

      final userDb = await (userDatabase ?? UserDatabase.instance).database;
      Database? oldDb;
      try {
        oldDb = await openReadOnlyDatabase(legacyPath);
        final tables = await oldDb.rawQuery(
          "SELECT name FROM sqlite_master WHERE type='table' AND name='app_settings'",
        );
        if (tables.isNotEmpty) {
          final rows = await oldDb.query('app_settings');
          final batch = userDb.batch();
          for (final row in rows) {
            final key = row['key'];
            final value = row['value'];
            if (key is String &&
                value is String &&
                !_excludedLegacyKeys.contains(key)) {
              batch.insert(
                'app_settings',
                <String, Object>{'key': key, 'value': value},
                conflictAlgorithm: ConflictAlgorithm.ignore,
              );
            }
          }
          await batch.commit(noResult: true);
        }
      } catch (e) {
        debugPrint('LegacyDatabaseMigrator read error: $e');
      } finally {
        await oldDb?.close();
      }

      await deleteDatabase(legacyPath);
      for (final suffix in const <String>['-wal', '-shm']) {
        final f = File('$legacyPath$suffix');
        if (await f.exists()) {
          await f.delete();
        }
      }
    } catch (e) {
      debugPrint('LegacyDatabaseMigrator error: $e');
    }
  }
}
