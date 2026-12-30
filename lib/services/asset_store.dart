import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

const _schemaVersion = 2;
const _writeBatch = 500;
const _tokenKey = 'token';
const _completeKey = 'complete';
const _offlineBlurKey = 'offline_blur';

const kindImage = 1;
const kindVideo = 2;

class AssetRecord {
  final String id;
  final int modified;
  final int created;
  final int kind;
  final bool isScreenshot;
  final bool favorite;
  final int width;
  final int height;
  final int duration;
  final int? hash;
  final double? blur;
  final int? bytes;
  final int? cloud;
  final int attempts;
  final bool analyzed;

  const AssetRecord({
    required this.id,
    required this.modified,
    this.created = 0,
    this.kind = kindImage,
    this.isScreenshot = false,
    this.favorite = false,
    this.width = 0,
    this.height = 0,
    this.duration = 0,
    this.hash,
    this.blur,
    this.bytes,
    this.cloud,
    this.attempts = 0,
    this.analyzed = false,
  });

  bool get isImage => kind == kindImage;

  bool get isVideo => kind == kindVideo;

  bool get sized => bytes != null;

  int get totalBytes => (bytes ?? 0) + (cloud ?? 0);

  bool sameStamp(AssetRecord other) =>
      created == other.created &&
      kind == other.kind &&
      isScreenshot == other.isScreenshot &&
      favorite == other.favorite &&
      width == other.width &&
      height == other.height &&
      duration == other.duration;

  AssetRecord withStampOf(AssetRecord stamp) => AssetRecord(
    id: id,
    modified: modified,
    created: stamp.created,
    kind: stamp.kind,
    isScreenshot: stamp.isScreenshot,
    favorite: stamp.favorite,
    width: stamp.width,
    height: stamp.height,
    duration: stamp.duration,
    hash: hash,
    blur: blur,
    bytes: bytes,
    cloud: cloud,
    attempts: attempts,
    analyzed: analyzed,
  );

  AssetRecord withAnalysis({
    int? hash,
    double? blur,
    int? bytes,
    int? cloud,
    int? attempts,
    bool? analyzed,
  }) => AssetRecord(
    id: id,
    modified: modified,
    created: created,
    kind: kind,
    isScreenshot: isScreenshot,
    favorite: favorite,
    width: width,
    height: height,
    duration: duration,
    hash: hash ?? this.hash,
    blur: blur ?? this.blur,
    bytes: bytes ?? this.bytes,
    cloud: cloud ?? this.cloud,
    attempts: attempts ?? this.attempts,
    analyzed: analyzed ?? this.analyzed,
  );

  Map<String, Object?> toRow() => {
    'id': id,
    'modified': modified,
    'created': created,
    'kind': kind,
    'is_screenshot': isScreenshot ? 1 : 0,
    'favorite': favorite ? 1 : 0,
    'width': width,
    'height': height,
    'duration': duration,
    'hash': hash,
    'blur': blur,
    'bytes': bytes,
    'cloud': cloud,
    'attempts': attempts,
    'analyzed': analyzed ? 1 : 0,
  };

  factory AssetRecord.fromRow(Map<String, Object?> row) => AssetRecord(
    id: row['id'] as String,
    modified: row['modified'] as int? ?? 0,
    created: row['created'] as int? ?? 0,
    kind: row['kind'] as int? ?? kindImage,
    isScreenshot: row['is_screenshot'] == 1,
    favorite: row['favorite'] == 1,
    width: row['width'] as int? ?? 0,
    height: row['height'] as int? ?? 0,
    duration: row['duration'] as int? ?? 0,
    hash: row['hash'] as int?,
    blur: (row['blur'] as num?)?.toDouble(),
    bytes: row['bytes'] as int?,
    cloud: row['cloud'] as int?,
    attempts: row['attempts'] as int? ?? 0,
    analyzed: row['analyzed'] == 1,
  );
}

typedef StampDiff = ({List<AssetRecord> upserts, List<String> deletes});

StampDiff diffStamps(
  Map<String, AssetRecord> stored,
  List<AssetRecord> stamps, {
  Iterable<String>? scope,
}) {
  final upserts = <AssetRecord>[];
  final seen = <String>{};
  for (final stamp in stamps) {
    seen.add(stamp.id);
    final old = stored[stamp.id];
    if (old == null || old.modified != stamp.modified) {
      upserts.add(stamp);
    } else if (!old.sameStamp(stamp)) {
      upserts.add(old.withStampOf(stamp));
    }
  }
  final deletes = [
    for (final id in scope ?? stored.keys)
      if (!seen.contains(id) && stored.containsKey(id)) id,
  ];
  return (upserts: upserts, deletes: deletes);
}

typedef AssetReader = Future<Database> Function(String path);

Map<String, AssetRecord> recordsOf(List<Map<String, Object?>> rows) => {
  for (final row in rows) row['id'] as String: AssetRecord.fromRow(row),
};

Future<Map<String, AssetRecord>> readRecordsOffMain(
  String path,
  AssetReader open,
) => Isolate.run(() async {
  final database = await open(path);
  try {
    return recordsOf(await database.rawQuery('SELECT * FROM asset'));
  } finally {
    await database.close();
  }
});

AssetReader _platformReader(RootIsolateToken token) => (path) {
  BackgroundIsolateBinaryMessenger.ensureInitialized(token);
  return openDatabase(path, readOnly: true, singleInstance: false);
};

String candidateKey(List<String> ids) => ([...ids]..sort()).join('|');

Future<Database> openPickfewDatabase({String? path}) async => openDatabase(
  path ?? join(await getDatabasesPath(), 'photo_hashes.db'),
  version: _schemaVersion,
  onConfigure: (db) async {
    await db.rawQuery('PRAGMA journal_mode=WAL');
    await db.execute('PRAGMA synchronous=NORMAL');
  },
  onCreate: (db, _) => migratePickfewSchema(db),
  onUpgrade: (db, _, _) => migratePickfewSchema(db),
);

Future<void> migratePickfewSchema(Database db) async {
  await db.execute(
    'CREATE TABLE IF NOT EXISTS asset ('
    'id TEXT PRIMARY KEY, '
    'modified INTEGER NOT NULL, '
    'created INTEGER NOT NULL DEFAULT 0, '
    'kind INTEGER NOT NULL DEFAULT 1, '
    'is_screenshot INTEGER NOT NULL DEFAULT 0, '
    'favorite INTEGER NOT NULL DEFAULT 0, '
    'width INTEGER NOT NULL DEFAULT 0, '
    'height INTEGER NOT NULL DEFAULT 0, '
    'duration INTEGER NOT NULL DEFAULT 0, '
    'hash INTEGER, '
    'blur REAL, '
    'bytes INTEGER, '
    'cloud INTEGER, '
    'attempts INTEGER NOT NULL DEFAULT 0, '
    'analyzed INTEGER NOT NULL DEFAULT 0)',
  );
  final columns = await db.rawQuery('PRAGMA table_info(asset)');
  if (!columns.any((column) => column['name'] == 'attempts')) {
    await db.execute(
      'ALTER TABLE asset ADD COLUMN attempts INTEGER NOT NULL DEFAULT 0',
    );
  }
  await db.execute(
    'UPDATE asset SET modified = modified / 1000 * 1000, '
    'created = created / 1000 * 1000 '
    'WHERE modified % 1000 != 0 OR created % 1000 != 0',
  );
  await db.execute(
    'CREATE TABLE IF NOT EXISTS meta (key TEXT PRIMARY KEY, value BLOB)',
  );
  final metaKeys = await db.query('meta', columns: ['key']);
  if (!metaKeys.any((row) => row['key'] == _offlineBlurKey)) {
    await db.execute(
      'UPDATE asset SET analyzed = 0, attempts = 0 '
      'WHERE kind = 1 AND blur IS NULL',
    );
    await db.insert('meta', {'key': _offlineBlurKey, 'value': 1});
  }
  await db.execute(
    'CREATE TABLE IF NOT EXISTS verified ('
    'candidate TEXT PRIMARY KEY, '
    'groups TEXT NOT NULL)',
  );
  final legacy = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'photo_hash'",
  );
  if (legacy.isNotEmpty) {
    await db.execute(
      'INSERT OR IGNORE INTO asset (id, modified, hash) '
      'SELECT asset_id, modified, hash FROM photo_hash',
    );
    await db.execute('DROP TABLE photo_hash');
  }
  await db.execute('DROP TABLE IF EXISTS category_summary');
  await db.execute('DROP TABLE IF EXISTS category_freeable');
}

class AssetStore {
  Database? _database;
  final Map<String, AssetRecord> records = {};
  final Map<String, List<List<String>>> verified = {};
  Uint8List? token;
  bool complete = false;

  Future<void> open() async {
    try {
      final token = RootIsolateToken.instance;
      await openWith(
        await openPickfewDatabase(),
        reader: token == null ? null : _platformReader(token),
      );
    } catch (e) {
      debugPrint('AssetStore running in memory: $e');
      _database = null;
    }
  }

  Future<void> openWith(Database database, {AssetReader? reader}) async {
    try {
      _database = database;
      await migratePickfewSchema(database);
      await _load(database, reader);
    } catch (e) {
      debugPrint('AssetStore running in memory: $e');
      _database = null;
    }
  }

  Future<void> _load(Database database, AssetReader? reader) async {
    records.addAll(await _readRecords(database, reader));
    for (final row in await database.query('verified')) {
      verified[row['candidate'] as String] = [
        for (final group in jsonDecode(row['groups'] as String) as List)
          [for (final id in group as List) id as String],
      ];
    }
    for (final row in await database.query('meta')) {
      final value = row['value'];
      switch (row['key']) {
        case _tokenKey:
          token = value is Uint8List ? value : null;
        case _completeKey:
          complete = value == 1;
      }
    }
  }

  Future<Map<String, AssetRecord>> _readRecords(
    Database database,
    AssetReader? reader,
  ) async {
    if (reader != null) {
      try {
        return await readRecordsOffMain(database.path, reader);
      } catch (e) {
        debugPrint('AssetStore off-main read failed: $e');
      }
    }
    return recordsOf(await database.rawQuery('SELECT * FROM asset'));
  }

  Future<void> write(
    List<AssetRecord> rows, {
    List<String> deletes = const [],
    Set<String> dropVerified = const {},
    Uint8List? newToken,
    bool markComplete = false,
  }) async {
    for (final row in rows) {
      records[row.id] = row;
    }
    deletes.forEach(records.remove);
    dropVerified.forEach(verified.remove);
    if (markComplete) complete = true;
    final database = _database;
    if (database == null) {
      if (newToken != null) token = newToken;
      return;
    }
    try {
      final pendingDrops = {...dropVerified};
      for (var start = 0; start < rows.length; start += _writeBatch) {
        final slice = rows.skip(start).take(_writeBatch).toList();
        await _commitBatch(database, slice, const [], pendingDrops);
      }
      for (var start = 0; start < deletes.length; start += _writeBatch) {
        final slice = deletes.skip(start).take(_writeBatch).toList();
        await _commitBatch(database, const [], slice, pendingDrops);
      }
      if (newToken != null || markComplete || pendingDrops.isNotEmpty) {
        await database.transaction((txn) async {
          await _deleteIn(txn, 'verified', 'candidate', pendingDrops.toList());
          if (newToken != null) await _putMeta(txn, _tokenKey, newToken);
          if (markComplete) await _putMeta(txn, _completeKey, 1);
        });
      }
      if (newToken != null) token = newToken;
    } catch (e) {
      debugPrint('AssetStore write failed: $e');
    }
  }

  Future<void> _commitBatch(
    Database database,
    List<AssetRecord> rows,
    List<String> deletes,
    Set<String> pendingDrops,
  ) {
    final ids = {for (final row in rows) row.id, ...deletes};
    final drops = [
      for (final candidate in pendingDrops)
        if (candidate.split('|').any(ids.contains)) candidate,
    ];
    pendingDrops.removeAll(drops);
    return database.transaction((txn) async {
      await writeRows(txn, rows, deletes);
      await _deleteIn(txn, 'verified', 'candidate', drops);
    });
  }

  @visibleForTesting
  Future<void> writeRows(
    Transaction txn,
    List<AssetRecord> rows,
    List<String> deletes,
  ) async {
    for (var start = 0; start < rows.length; start += _writeBatch) {
      final batch = txn.batch();
      for (final row in rows.skip(start).take(_writeBatch)) {
        batch.insert(
          'asset',
          row.toRow(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      await batch.commit(noResult: true);
    }
    await _deleteIn(txn, 'asset', 'id', deletes);
  }

  Future<void> _deleteIn(
    Transaction txn,
    String table,
    String column,
    List<String> keys,
  ) async {
    for (var start = 0; start < keys.length; start += _writeBatch) {
      final slice = keys.skip(start).take(_writeBatch).toList();
      final marks = List.filled(slice.length, '?').join(',');
      await txn.rawDelete(
        'DELETE FROM $table WHERE $column IN ($marks)',
        slice,
      );
    }
  }

  Future<void> _putMeta(Transaction txn, String key, Object value) =>
      txn.insert('meta', {
        'key': key,
        'value': value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> saveVerified() async {
    final database = _database;
    if (database == null) return;
    try {
      await database.transaction((txn) async {
        await txn.delete('verified');
        final batch = txn.batch();
        verified.forEach((candidate, groups) {
          batch.insert('verified', {
            'candidate': candidate,
            'groups': jsonEncode(groups),
          });
        });
        await batch.commit(noResult: true);
      });
    } catch (e) {
      debugPrint('AssetStore verified write failed: $e');
    }
  }
}
