import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:swipe/services/photo_hash_cache.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<Database> openMemory() =>
      databaseFactoryFfi.openDatabase(inMemoryDatabasePath);

  test('saves and reads hashes, including negative values', () async {
    final database = await openMemory();
    final cache = PhotoHashCache();
    await cache.initWithDatabase(database);

    await cache.saveAll({
      'a': (modified: 100, hash: -123456789012345),
      'b': (modified: 200, hash: 42),
    });

    expect(cache.hashFor('a', 100), -123456789012345);
    expect(cache.hashFor('b', 200), 42);
    expect(cache.hashFor('c', 1), isNull);

    final reloaded = PhotoHashCache();
    await reloaded.initWithDatabase(database);
    expect(reloaded.hashFor('a', 100), -123456789012345);
    await database.close();
  });

  test('returns null when modified differs', () async {
    final database = await openMemory();
    final cache = PhotoHashCache();
    await cache.initWithDatabase(database);

    await cache.saveAll({'a': (modified: 100, hash: 7)});

    expect(cache.hashFor('a', 101), isNull);
    await database.close();
  });

  test('keeps working in memory when the database is closed', () async {
    final database = await openMemory();
    await database.close();
    final cache = PhotoHashCache();
    await cache.initWithDatabase(database);

    await cache.saveAll({'a': (modified: 100, hash: -5)});

    expect(cache.hashFor('a', 100), -5);
  });
}
