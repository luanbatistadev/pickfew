import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:pickfew/services/asset_store.dart';
import 'package:pickfew/services/device_info_channel.dart';

class FailingStore extends AssetStore {
  @override
  Future<void> writeRows(
    Transaction txn,
    List<AssetRecord> rows,
    List<String> deletes,
  ) async => throw StateError('disk full');
}

class KilledStore extends AssetStore {
  KilledStore(this.batchesBeforeKill);

  final int batchesBeforeKill;
  var _batches = 0;

  @override
  Future<void> writeRows(
    Transaction txn,
    List<AssetRecord> rows,
    List<String> deletes,
  ) async {
    if (_batches++ == batchesBeforeKill) throw StateError('killed');
    return super.writeRows(txn, rows, deletes);
  }
}

Future<Database> memoryDatabase() => databaseFactory.openDatabase(
  inMemoryDatabasePath,
  options: OpenDatabaseOptions(singleInstance: false),
);

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test(
    'migrating keeps the old cached hashes through a native stamp diff and '
    'drops the old tables',
    () async {
      const legacyModified = 1735400000000;
      final dir = await Directory.systemTemp.createTemp('pickfew');
      addTearDown(() => dir.delete(recursive: true));
      final path = join(dir.path, 'photo_hashes.db');
      final legacy = await openDatabase(
        path,
        version: 1,
        onCreate: (db, _) => db.execute(
          'CREATE TABLE photo_hash (asset_id TEXT PRIMARY KEY, '
          'modified INTEGER NOT NULL, hash INTEGER NOT NULL)',
        ),
      );
      await legacy.insert('photo_hash', {
        'asset_id': 'a',
        'modified': legacyModified,
        'hash': -123456789012345,
      });
      await legacy.execute(
        'CREATE TABLE category_summary (id TEXT PRIMARY KEY, count INTEGER)',
      );
      await legacy.close();

      final database = await openPickfewDatabase(path: path);
      final store = AssetStore();
      await store.openWith(database);

      expect(store.records['a']!.hash, -123456789012345);
      expect(store.records['a']!.modified, legacyModified);
      expect(store.records['a']!.analyzed, isFalse);
      final native = unpackStamps({
        'ids': ['a'],
        'modified': Int64List.fromList([legacyModified + 734]),
        'created': Int64List.fromList([1735300000456]),
        'width': Int64List.fromList([10]),
        'height': Int64List.fromList([10]),
        'duration': Int64List.fromList([0]),
        'kinds': Uint8List.fromList([kindImage]),
        'flags': Uint8List.fromList([0]),
      });
      final diff = diffStamps(store.records, native);
      expect(diff.upserts.single.hash, -123456789012345);
      final tables = await database.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table'",
      );
      expect(
        tables.map((t) => t['name']),
        isNot(anyOf(contains('photo_hash'), contains('category_summary'))),
      );
      expect(await database.getVersion(), 2);
      await database.close();
    },
  );

  test('diff finds inserted, updated, deleted and metadata-only changes', () {
    const kept = AssetRecord(id: 'kept', modified: 1, hash: 7, analyzed: true);
    const edited = AssetRecord(
      id: 'edited',
      modified: 1,
      hash: 8,
      analyzed: true,
    );
    const starred = AssetRecord(
      id: 'starred',
      modified: 1,
      hash: 9,
      analyzed: true,
    );
    const gone = AssetRecord(id: 'gone', modified: 1, analyzed: true);
    final stored = {
      for (final r in [kept, edited, starred, gone]) r.id: r,
    };

    final diff = diffStamps(stored, const [
      AssetRecord(id: 'kept', modified: 1),
      AssetRecord(id: 'edited', modified: 2),
      AssetRecord(id: 'starred', modified: 1, favorite: true),
      AssetRecord(id: 'new', modified: 5),
    ]);

    final upserts = {for (final r in diff.upserts) r.id: r};
    expect(upserts.keys, unorderedEquals(['edited', 'starred', 'new']));
    expect(upserts['edited']!.hash, isNull);
    expect(upserts['edited']!.analyzed, isFalse);
    expect(upserts['starred']!.favorite, isTrue);
    expect(upserts['starred']!.hash, 9);
    expect(upserts['starred']!.analyzed, isTrue);
    expect(upserts['new']!.analyzed, isFalse);
    expect(diff.deletes, ['gone']);
  });

  test('a scoped diff only deletes ids inside the scope', () {
    final stored = {
      'a': const AssetRecord(id: 'a', modified: 1),
      'b': const AssetRecord(id: 'b', modified: 1),
    };

    final diff = diffStamps(stored, const [], scope: {'a', 'missing'});

    expect(diff.deletes, ['a']);
    expect(diff.upserts, isEmpty);
  });

  test('rows, token and verified groups survive a reload', () async {
    final database = await memoryDatabase();
    final store = AssetStore();
    await store.openWith(database);

    await store.write(
      [
        const AssetRecord(
          id: 'a',
          modified: 1,
          blur: 12.5,
          bytes: 10,
          analyzed: true,
        ),
      ],
      newToken: Uint8List.fromList([1, 2, 3]),
      markComplete: true,
    );
    store.verified['a|b'] = [
      ['a', 'b'],
    ];
    await store.saveVerified();
    await store.write(const [], deletes: const []);

    final reloaded = AssetStore();
    await reloaded.openWith(database);
    expect(reloaded.records['a']!.blur, 12.5);
    expect(reloaded.records['a']!.bytes, 10);
    expect(reloaded.records['a']!.analyzed, isTrue);
    expect(reloaded.token, [1, 2, 3]);
    expect(reloaded.complete, isTrue);
    expect(reloaded.verified['a|b'], [
      ['a', 'b'],
    ]);
    await database.close();
  });

  test('the token is not saved when the rows fail to commit', () async {
    final database = await memoryDatabase();
    final store = FailingStore();
    await store.openWith(database);

    await store.write([
      const AssetRecord(id: 'a', modified: 1),
    ], newToken: Uint8List.fromList([9]));

    expect(store.token, isNull);
    final reloaded = AssetStore();
    await reloaded.openWith(database);
    expect(reloaded.token, isNull);
    await database.close();
  });

  test('more than one write batch lands in full', () async {
    final database = await memoryDatabase();
    final store = AssetStore();
    await store.openWith(database);

    await store.write([
      for (var i = 0; i < 1203; i++) AssetRecord(id: 'id$i', modified: i),
    ]);
    await store.write(const [], deletes: ['id0', 'id1']);

    final reloaded = AssetStore();
    await reloaded.openWith(database);
    expect(reloaded.records, hasLength(1201));
    await database.close();
  });

  test(
    'a store from before the retry counter gains it and keeps its rows',
    () async {
      final database = await memoryDatabase();
      await database.execute(
        'CREATE TABLE asset (id TEXT PRIMARY KEY, '
        'modified INTEGER NOT NULL, created INTEGER NOT NULL DEFAULT 0, '
        'kind INTEGER NOT NULL DEFAULT 1, '
        'is_screenshot INTEGER NOT NULL DEFAULT 0, '
        'favorite INTEGER NOT NULL DEFAULT 0, width INTEGER NOT NULL DEFAULT 0, '
        'height INTEGER NOT NULL DEFAULT 0, '
        'duration INTEGER NOT NULL DEFAULT 0, hash INTEGER, blur REAL, '
        'bytes INTEGER, cloud INTEGER, analyzed INTEGER NOT NULL DEFAULT 0)',
      );
      await database.insert('asset', {'id': 'a', 'modified': 1, 'hash': 5});

      final store = AssetStore();
      await store.openWith(database);
      expect(store.records['a']!.hash, 5);
      expect(store.records['a']!.attempts, 0);

      await store.write([store.records['a']!.withAnalysis(attempts: 2)]);
      final reloaded = AssetStore();
      await reloaded.openWith(database);
      expect(reloaded.records['a']!.attempts, 2);
      await database.close();
    },
  );

  test('images whose blur failed before offline blur are rescanned', () async {
    final database = await memoryDatabase();
    await migratePickfewSchema(database);
    await database.delete('meta');
    await database.insert('asset', {
      'id': 'failed',
      'modified': 1000,
      'kind': 1,
      'hash': 5,
      'attempts': 3,
      'analyzed': 1,
    });
    await database.insert('asset', {
      'id': 'scored',
      'modified': 1000,
      'kind': 1,
      'hash': 6,
      'blur': 40.0,
      'analyzed': 1,
    });
    await database.insert('asset', {
      'id': 'video',
      'modified': 1000,
      'kind': 2,
      'analyzed': 1,
    });

    final store = AssetStore();
    await store.openWith(database);
    expect(store.records['failed']!.analyzed, isFalse);
    expect(store.records['failed']!.attempts, 0);
    expect(store.records['failed']!.hash, 5);
    expect(store.records['scored']!.analyzed, isTrue);
    expect(store.records['video']!.analyzed, isTrue);

    await store.write([
      store.records['failed']!.withAnalysis(attempts: 3, analyzed: true),
    ]);
    final reopened = AssetStore();
    await reopened.openWith(database);
    expect(reopened.records['failed']!.analyzed, isTrue);
    await database.close();
  });

  test('a store with millisecond stamps is moved to whole seconds', () async {
    final database = await memoryDatabase();
    await migratePickfewSchema(database);
    await database.insert('asset', {
      'id': 'a',
      'modified': 1735400000734,
      'created': 1735300000456,
      'hash': 5,
    });

    final store = AssetStore();
    await store.openWith(database);

    expect(store.records['a']!.modified, 1735400000000);
    expect(store.records['a']!.created, 1735300000000);
    expect(store.records['a']!.hash, 5);
    await database.close();
  });

  test('a first scan killed after two batches keeps those batches analyzed and '
      'saves no token', () async {
    final database = await memoryDatabase();
    final killed = KilledStore(2);
    await killed.openWith(database);
    killed.verified['id10|other'] = [
      ['id10', 'other'],
    ];
    killed.verified['id1200|other'] = [
      ['id1200', 'other'],
    ];
    await killed.saveVerified();

    await killed.write(
      [
        for (var i = 0; i < 1500; i++)
          AssetRecord(id: 'id$i', modified: i * 1000, hash: i, analyzed: true),
      ],
      dropVerified: {'id10|other', 'id1200|other'},
      newToken: Uint8List.fromList([7]),
      markComplete: true,
    );

    final reopened = AssetStore();
    await reopened.openWith(database);
    expect(reopened.records, hasLength(1000));
    expect(reopened.records.values.every((r) => r.analyzed), isTrue);
    expect(reopened.records['id999']!.hash, 999);
    expect(reopened.records.containsKey('id1000'), isFalse);
    expect(reopened.token, isNull);
    expect(reopened.complete, isFalse);
    expect(reopened.verified.keys, ['id1200|other']);
    await database.close();
  });

  test('verified groups dropped with a row change commit or roll back with '
      'the rows', () async {
    final database = await memoryDatabase();
    final store = AssetStore();
    await store.openWith(database);
    store.verified['a|b'] = [
      ['a', 'b'],
    ];
    store.verified['c|d'] = [
      ['c', 'd'],
    ];
    await store.saveVerified();

    final failing = FailingStore();
    await failing.openWith(database);
    await failing.write(
      [const AssetRecord(id: 'a', modified: 2000)],
      dropVerified: {'a|b'},
    );
    final afterFailure = AssetStore();
    await afterFailure.openWith(database);
    expect(afterFailure.verified.keys, unorderedEquals(['a|b', 'c|d']));

    await store.write(
      [const AssetRecord(id: 'a', modified: 2000)],
      dropVerified: {'a|b'},
    );
    expect(store.verified.keys, ['c|d']);
    final reloaded = AssetStore();
    await reloaded.openWith(database);
    expect(reloaded.verified.keys, ['c|d']);
    expect(reloaded.records['a']!.modified, 2000);
    await database.close();
  });

  test('40k rows load off the main isolate', () async {
    final dir = await Directory.systemTemp.createTemp('pickfew');
    addTearDown(() => dir.delete(recursive: true));
    final database = await openPickfewDatabase(
      path: join(dir.path, 'photo_hashes.db'),
    );
    final store = AssetStore();
    await store.openWith(database);
    await store.write([
      for (var i = 0; i < 40000; i++)
        AssetRecord(
          id: '${i.toString().padLeft(8, '0')}-2345-6789-ABCD-0123456789AB/L0/001',
          modified: 1735400000000 + i * 1000,
          created: 1735300000000,
          width: 4032,
          height: 3024,
          hash: i * 7919,
          blur: 123.4,
          bytes: 3000000,
          cloud: 0,
          analyzed: true,
        ),
    ]);

    final clock = Stopwatch()..start();
    final inline = AssetStore();
    await inline.openWith(database);
    final inlineMs = clock.elapsedMilliseconds;

    var longestStall = 0;
    var last = clock.elapsedMilliseconds;
    final ticker = Timer.periodic(const Duration(milliseconds: 1), (_) {
      final now = clock.elapsedMilliseconds;
      if (now - last > longestStall) longestStall = now - last;
      last = now;
    });
    clock.reset();
    last = 0;
    final offMain = AssetStore();
    await offMain.openWith(database, reader: _ffiReader);
    final offMainMs = clock.elapsedMilliseconds;
    ticker.cancel();

    expect(offMain.records, hasLength(40000));
    expect(offMain.records.values.last.hash, isNotNull);
    final fallback = AssetStore();
    await fallback.openWith(
      database,
      reader: (path) async => throw StateError('no background channel'),
    );
    expect(fallback.records, hasLength(40000));
    debugPrint(
      '40k rows: inline load $inlineMs ms, off-main load $offMainMs ms, '
      'longest main isolate stall $longestStall ms',
    );
    await database.close();
  });
}

Future<Database> _ffiReader(String path) {
  sqfliteFfiInit();
  return databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(readOnly: true, singleInstance: false),
  );
}
