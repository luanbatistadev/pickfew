import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:pickfew/models/media_item.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('pickfew/device');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  MediaItem item(String id) =>
      MediaItem.fromAsset(AssetEntity(id: id, typeInt: 2, width: 1, height: 1));

  test('fileSizeAsync reads the size from the device channel', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'localFileSizes');
      expect(call.arguments, ['a']);
      return {'a': 4321};
    });
    expect(await item('a').fileSizeAsync, 4321);
  });

  test('fileSizeAsync is 0 when the asset is not local', () async {
    messenger.setMockMethodCallHandler(channel, (call) async => {});
    expect(await item('b').fileSizeAsync, 0);
  });

  group('formatSize follows the current locale', () {
    tearDown(() => Intl.defaultLocale = null);

    test('pt_BR uses a decimal comma', () {
      Intl.defaultLocale = 'pt_BR';
      expect(
        MediaItem.formatSize(14 * 1024 * 1024 * 1024 + 215 * 1024 * 1024),
        '14,2 GB',
      );
    });

    test('en uses a decimal point', () {
      Intl.defaultLocale = 'en';
      expect(
        MediaItem.formatSize(14 * 1024 * 1024 * 1024 + 215 * 1024 * 1024),
        '14.2 GB',
      );
    });
  });
}
