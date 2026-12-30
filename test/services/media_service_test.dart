import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:pickfew/services/media_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('com.fluttercandies/photo_manager');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  for (final (state, expected) in [
    (PermissionState.authorized, true),
    (PermissionState.limited, true),
    (PermissionState.denied, false),
    (PermissionState.notDetermined, false),
  ]) {
    test('${state.name} access grants $expected', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async =>
            call.method == 'requestPermissionExtend' ? state.index : null,
      );

      expect(await MediaService().requestPermission(), expected);
    });
  }
}
