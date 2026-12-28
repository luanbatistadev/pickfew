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
}
