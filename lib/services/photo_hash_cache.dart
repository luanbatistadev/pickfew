import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class PhotoHashCache {
  Database? _database;
  final Map<String, ({int modified, int hash})> _entries = {};

  Future<void> init() async {
    try {
      final dbPath = await getDatabasesPath();
      final path = join(dbPath, 'photo_hashes.db');
      _database = await openDatabase(path, version: 1, onCreate: _onCreate);
      await _load();
    } catch (e) {
      debugPrint('PhotoHashCache running in memory: $e');
      _database = null;
    }
  }

  Future<void> initWithDatabase(Database database) async {
    try {
      _database = database;
      await _onCreate(database, 1);
      await _load();
    } catch (e) {
      debugPrint('PhotoHashCache running in memory: $e');
      _database = null;
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute(
      'CREATE TABLE IF NOT EXISTS photo_hash ('
      'asset_id TEXT PRIMARY KEY, '
      'modified INTEGER NOT NULL, '
      'hash INTEGER NOT NULL)',
    );
  }

  Future<void> _load() async {
    final rows = await _database!.query('photo_hash');
    for (final row in rows) {
      _entries[row['asset_id'] as String] = (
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
        batch.insert(
          'photo_hash',
          {'asset_id': id, 'modified': entry.modified, 'hash': entry.hash},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      });
      await batch.commit(noResult: true);
    } catch (e) {
      debugPrint('PhotoHashCache write failed: $e');
    }
  }
}
