import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'asset_store.dart';

class DeviceStorage {
  final int totalBytes;
  final int freeBytes;

  const DeviceStorage({required this.totalBytes, required this.freeBytes});

  int get usedBytes => totalBytes - freeBytes;
}

enum ThermalLevel { nominal, fair, serious, critical }

typedef Thumbnail = ({Uint8List bytes, bool degraded});

typedef LibraryChange = ({
  bool full,
  Uint8List? token,
  List<String> changed,
  List<String> deleted,
});

int wholeSeconds(int millis) => millis ~/ 1000 * 1000;

List<AssetRecord> unpackStamps(Map<Object?, Object?> packed) {
  final ids = (packed['ids'] as List<Object?>? ?? const []).cast<String>();
  final modified = packed['modified'] as Int64List;
  final created = packed['created'] as Int64List;
  final width = packed['width'] as Int64List;
  final height = packed['height'] as Int64List;
  final duration = packed['duration'] as Int64List;
  final kinds = packed['kinds'] as Uint8List;
  final flags = packed['flags'] as Uint8List;
  return [
    for (var i = 0; i < ids.length; i++)
      AssetRecord(
        id: ids[i],
        modified: wholeSeconds(modified[i]),
        created: wholeSeconds(created[i]),
        kind: kinds[i],
        isScreenshot: flags[i] & 1 != 0,
        favorite: flags[i] & 2 != 0,
        width: width[i],
        height: height[i],
        duration: duration[i],
      ),
  ];
}

class DeviceInfoChannel {
  static const _methods = MethodChannel('pickfew/device');
  static const _thermalEvents = EventChannel('pickfew/device/thermal');
  static const _libraryEvents = EventChannel('pickfew/device/library');
  static const _thumbnailTimeout = Duration(seconds: 10);
  static const _sharpTimeout = Duration(seconds: 25);
  static var _nextImageToken = 0;

  Future<T?> _invoke<T>(String method, [Object? arguments]) async {
    try {
      return await _methods.invokeMethod<T>(method, arguments);
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  Future<DeviceStorage> storage() async {
    final result = await _invoke<Map<Object?, Object?>>('storage');
    return DeviceStorage(
      totalBytes: (result?['total'] as num?)?.toInt() ?? 0,
      freeBytes: (result?['free'] as num?)?.toInt() ?? 0,
    );
  }

  Future<Map<String, int>> localFileSizes(List<String> assetIds) async {
    if (assetIds.isEmpty) return {};
    return _sizeMap(
      await _invoke<Map<Object?, Object?>>('localFileSizes', assetIds),
    );
  }

  Future<({Map<String, int> local, Map<String, int> cloud})> fileSizes(
    List<String> assetIds,
  ) async {
    const empty = <String, int>{};
    if (assetIds.isEmpty) return (local: empty, cloud: empty);
    final result = await _invoke<Map<Object?, Object?>>('fileSizes', assetIds);
    return (
      local: _sizeMap(result?['local']),
      cloud: _sizeMap(result?['cloud']),
    );
  }

  Map<String, int> _sizeMap(Object? value) => {
    for (final entry in (value as Map<Object?, Object?>? ?? {}).entries)
      entry.key as String: (entry.value as num).toInt(),
  };

  Future<({int photoBytes, int videoBytes})> galleryBytes() async {
    final result = await _invoke<Map<Object?, Object?>>('galleryBytes');
    return (
      photoBytes: (result?['photos'] as num?)?.toInt() ?? 0,
      videoBytes: (result?['videos'] as num?)?.toInt() ?? 0,
    );
  }

  Future<List<AssetRecord>?> assetStamps([List<String>? ids]) async {
    final result = await _invoke<Map<Object?, Object?>>('assetStamps', ids);
    return result == null ? null : unpackStamps(result);
  }

  Future<LibraryChange?> changesSince(Uint8List? token) async {
    final result = await _invoke<Map<Object?, Object?>>('changesSince', token);
    if (result == null) return null;
    List<String> ids(String key) =>
        (result[key] as List<Object?>? ?? const []).cast<String>();
    return (
      full: result['full'] == true,
      token: result['token'] as Uint8List?,
      changed: [...ids('inserted'), ...ids('updated')],
      deleted: ids('deleted'),
    );
  }

  Stream<void> libraryChanges() => _libraryEvents
      .receiveBroadcastStream()
      .handleError((Object e) => debugPrint('Library changes failed: $e'));

  Future<Thumbnail?> thumbnail(
    String id,
    int width,
    int height, {
    bool allowDegraded = true,
    Future<void>? cancelled,
  }) => _image(
    {
      'id': id,
      'width': width,
      'height': height,
      'allowDegraded': allowDegraded,
    },
    _thumbnailTimeout,
    cancelled,
  );

  Future<Uint8List?> sharpThumbnail(
    String id,
    int width,
    int height, {
    Future<void>? cancelled,
  }) async => (await _image(
    {
      'id': id,
      'width': width,
      'height': height,
      'allowDegraded': false,
      'allowNetwork': true,
    },
    _sharpTimeout,
    cancelled,
  ))?.bytes;

  Future<Thumbnail?> _image(
    Map<String, Object> arguments,
    Duration timeout,
    Future<void>? cancelled,
  ) async {
    final token = 'image${_nextImageToken++}';
    var done = false;
    void cancel() {
      if (!done) _invoke<void>('cancelThumbnail', token);
    }

    cancelled?.then((_) => cancel());
    final reply =
        await _invoke<Map<Object?, Object?>>('thumbnail', {
              ...arguments,
              'token': token,
            })
            .timeout(
              timeout,
              onTimeout: () {
                cancel();
                return null;
              },
            )
            .whenComplete(() => done = true);
    final bytes = reply?['data'];
    if (bytes is! Uint8List) return null;
    return (bytes: bytes, degraded: reply?['degraded'] != false);
  }

  Future<ThermalLevel> thermalLevel() async =>
      _parseThermal(await _invoke<String>('thermalLevel'));

  Stream<ThermalLevel> thermalChanges() async* {
    if (await _invoke<String>('thermalLevel') == null) {
      yield ThermalLevel.nominal;
      return;
    }
    try {
      await for (final value in _thermalEvents.receiveBroadcastStream()) {
        yield _parseThermal(value);
      }
    } on PlatformException {
      yield ThermalLevel.nominal;
    }
  }

  ThermalLevel _parseThermal(Object? value) => ThermalLevel.values.firstWhere(
        (level) => level.name == value,
        orElse: () => ThermalLevel.nominal,
      );
}
