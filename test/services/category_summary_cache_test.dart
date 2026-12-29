import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:swipe/services/category_summary.dart';
import 'package:swipe/services/category_summary_cache.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('save then all returns the summary and survives a reopen', () async {
    final database = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
    );
    final cache = CategorySummaryCache();
    await cache.initWithDatabase(database);
    final summary = CategorySummary(
      id: CategoryId.duplicates,
      count: 12,
      bytes: 3400000,
      coverAssetId: 'cover',
      updatedAt: DateTime.fromMillisecondsSinceEpoch(1000),
    );

    await cache.save(summary);
    expect(cache.all()[CategoryId.duplicates], summary);

    final reopened = CategorySummaryCache();
    await reopened.initWithDatabase(database);
    expect(reopened.all(), {CategoryId.duplicates: summary});
    await database.close();
  });

  test('keeps working in memory when the database is closed', () async {
    final database = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
    );
    await database.close();
    final cache = CategorySummaryCache();
    await cache.initWithDatabase(database);
    final summary = CategorySummary(
      id: CategoryId.blurry,
      count: 1,
      bytes: 2,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(1000),
    );

    await cache.save(summary);

    expect(cache.all()[CategoryId.blurry], summary);
  });

  test('freeable bytes survive a reopen', () async {
    final database = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
    );
    final cache = CategorySummaryCache();
    await cache.initWithDatabase(database);
    expect(cache.freeableBytes, isNull);

    await cache.saveFreeable(4200);

    final reopened = CategorySummaryCache();
    await reopened.initWithDatabase(database);
    expect(reopened.freeableBytes, 4200);
    await database.close();
  });

  test('an old table without cloud bytes keeps its rows', () async {
    final database = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
    );
    await database.execute(
      'CREATE TABLE category_summary (id TEXT PRIMARY KEY, '
      'count INTEGER NOT NULL, bytes INTEGER NOT NULL, cover TEXT, '
      'updated INTEGER NOT NULL)',
    );
    await database.execute(
      'CREATE TABLE category_freeable (id INTEGER PRIMARY KEY, '
      'bytes INTEGER NOT NULL)',
    );
    await database.insert('category_summary', {
      'id': 'blurry',
      'count': 3,
      'bytes': 30,
      'updated': 1000,
    });
    await database.insert('category_freeable', {'id': 0, 'bytes': 99});

    final cache = CategorySummaryCache();
    await cache.initWithDatabase(database);

    final old = cache.all()[CategoryId.blurry]!;
    expect(old.bytes, 30);
    expect(old.cloudBytes, 0);
    expect(cache.freeableBytes, 99);
    expect(cache.freeableCloudBytes, 0);

    await cache.save(
      CategorySummary(
        id: CategoryId.blurry,
        count: 3,
        bytes: 30,
        cloudBytes: 70,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(2000),
      ),
    );
    await cache.saveFreeable(99, cloudBytes: 70);
    final reopened = CategorySummaryCache();
    await reopened.initWithDatabase(database);
    expect(reopened.all()[CategoryId.blurry]!.cloudBytes, 70);
    expect(reopened.freeableCloudBytes, 70);
    await database.close();
  });
}
