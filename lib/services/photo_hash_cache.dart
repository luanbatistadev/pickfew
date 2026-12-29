import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import 'asset_store.dart';

class PhotoHashCache {
  Database? _database;
  final Map<String, ({int modified, int hash})> _entries = {};

  Future<void> init() async {
    try {
      await initWithDatabase(await openPickfewDatabase());
    } catch (e) {
      debugPrint('PhotoHashCache running in memory: $e');
      _database = null;
    }
  }

  Future<void> initWithDatabase(Database database) async {
    try {
      _database = database;
      await migratePickfewSchema(database);
      await _load();
    } catch (e) {
      debugPrint('PhotoHashCache running in memory: $e');
      _database = null;
    }
  }

  Future<void> _load() async {
    final rows = await _database!.rawQuery(
      'SELECT id, modified, hash FROM asset WHERE hash IS NOT NULL',
    );
    for (final row in rows) {
      _entries[row['id'] as String] = (
        modified: row['modified'] as int,
        hash: row['hash'] as int,
      );
    }
  }

  int? hashFor(String assetId, int modifiedMillis) {
    final entry = _entries[assetId];
    if (entry == null || entry.modified != modifiedMillis) return null;
    return entry.hash;
  }

  Future<void> saveAll(Map<String, ({int modified, int hash})> entries) async {
    if (entries.isEmpty) return;
    _entries.addAll(entries);

    final database = _database;
    if (database == null) return;
    try {
      final batch = database.batch();
      entries.forEach((id, entry) {
        batch.rawInsert(
          'INSERT INTO asset (id, modified, hash) VALUES (?, ?, ?) '
          'ON CONFLICT(id) DO UPDATE SET hash = excluded.hash '
          'WHERE asset.modified = excluded.modified',
          [id, entry.modified, entry.hash],
        );
      });
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('PhotoHashCache write failed: $e');
    }
  }
}
