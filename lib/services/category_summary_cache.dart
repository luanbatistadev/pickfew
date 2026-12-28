import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'category_summary.dart';

class CategorySummaryCache {
  Database? _database;
  final Map<CategoryId, CategorySummary> _entries = {};
  int? _freeableBytes;

  Future<void> init() async {
    try {
      final path = join(await getDatabasesPath(), 'photo_hashes.db');
      await initWithDatabase(await openDatabase(path));
    } catch (e) {
      debugPrint('CategorySummaryCache running in memory: $e');
      _database = null;
    }
  }

  Future<void> initWithDatabase(Database database) async {
    try {
      _database = database;
      await database.execute(
        'CREATE TABLE IF NOT EXISTS category_summary ('
        'id TEXT PRIMARY KEY, '
        'count INTEGER NOT NULL, '
        'bytes INTEGER NOT NULL, '
        'cover TEXT, '
        'updated INTEGER NOT NULL)',
      );
      await database.execute(
        'CREATE TABLE IF NOT EXISTS category_freeable ('
        'id INTEGER PRIMARY KEY, '
        'bytes INTEGER NOT NULL)',
      );
      await _load();
    } catch (e) {
      debugPrint('CategorySummaryCache running in memory: $e');
      _database = null;
    }
  }

  Future<void> _load() async {
    final rows = await _database!.query('category_summary');
    for (final row in rows) {
      final id = CategoryId.values.asNameMap()[row['id']];
      if (id == null) continue;
      _entries[id] = CategorySummary(
        id: id,
        count: row['count'] as int,
        bytes: row['bytes'] as int,
        coverAssetId: row['cover'] as String?,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated'] as int),
      );
    }
    final freeable = await _database!.query('category_freeable', limit: 1);
    _freeableBytes = freeable.firstOrNull?['bytes'] as int?;
  }

  Map<CategoryId, CategorySummary> all() => Map.unmodifiable(_entries);

  int? get freeableBytes => _freeableBytes;

  Future<void> saveFreeable(int bytes) async {
    _freeableBytes = bytes;
    try {
      await _database?.insert('category_freeable', {
        'id': 0,
        'bytes': bytes,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {
      debugPrint('CategorySummaryCache write failed: $e');
    }
  }

  Future<void> save(CategorySummary summary) async {
    _entries[summary.id] = summary;
    try {
      await _database?.insert('category_summary', {
        'id': summary.id.name,
        'count': summary.count,
        'bytes': summary.bytes,
        'cover': summary.coverAssetId,
        'updated': summary.updatedAt.millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    } catch (e) {
      debugPrint('CategorySummaryCache write failed: $e');
    }
  }
}
