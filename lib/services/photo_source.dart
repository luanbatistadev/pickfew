import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

import 'device_info_channel.dart';

@visibleForTesting
bool useNativeThumbnails = Platform.isIOS || Platform.isAndroid;

final _device = DeviceInfoChannel();

Future<Uint8List?> localThumbnailData(
  AssetEntity asset,
  ThumbnailSize size, {
  bool allowDegraded = true,
}) async =>
    (await localThumbnail(asset, size, allowDegraded: allowDegraded))?.bytes;

Future<Thumbnail?> localThumbnail(
  AssetEntity asset,
  ThumbnailSize size, {
  bool allowDegraded = true,
  Future<void>? cancelled,
}) async {
  if (useNativeThumbnails) {
    return _device.thumbnail(
      asset.id,
      size.width,
      size.height,
      allowDegraded: allowDegraded,
      cancelled: cancelled,
    );
  }
  if (!await asset.isLocallyAvailable(isOrigin: false)) return null;
  final bytes = await asset.thumbnailDataWithSize(size, quality: 80);
  return bytes == null ? null : (bytes: bytes, degraded: false);
}

Future<Uint8List?> sharpThumbnailData(
  AssetEntity asset,
  ThumbnailSize size, {
  Future<void>? cancelled,
}) async {
  if (!useNativeThumbnails) return null;
  return _device.sharpThumbnail(
    asset.id,
    size.width,
    size.height,
    cancelled: cancelled,
  );
}

Future<Uint8List?> zoomImageData(
  AssetEntity asset,
  ThumbnailSize size, {
  Future<void>? cancelled,
}) async {
  if (useNativeThumbnails) {
    return _device.sharpThumbnail(
      asset.id,
      size.width,
      size.height,
      cancelled: cancelled,
    );
  }
  try {
    if (!await asset.isLocallyAvailable(isOrigin: true)) return null;
    return await asset.thumbnailDataWithSize(size, quality: 90);
  } catch (_) {
    return null;
  }
}
