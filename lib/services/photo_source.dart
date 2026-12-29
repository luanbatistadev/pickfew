import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

import 'device_info_channel.dart';

@visibleForTesting
bool useNativeThumbnails = Platform.isIOS;

final _device = DeviceInfoChannel();

abstract class PhotoSource {
  Future<int> count();
  Future<List<AssetEntity>> range(int start, int end);
  Future<Uint8List?> localThumbnail(AssetEntity asset);
  Future<Uint8List?> verificationThumbnail(AssetEntity asset);
}

class DevicePhotoSource implements PhotoSource {
  static const _thumbnailSize = ThumbnailSize.square(64);
  static const _verificationSize = ThumbnailSize.square(256);

  AssetPathEntity? _album;

  Future<AssetPathEntity?> _loadAlbum() async {
    if (_album != null) return _album;
    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.image,
      hasAll: true,
    );
    if (albums.isEmpty) return null;
    return _album = albums.first;
  }

  @override
  Future<int> count() async {
    final album = await _loadAlbum();
    if (album == null) return 0;
    return album.assetCountAsync;
  }

  @override
  Future<List<AssetEntity>> range(int start, int end) async {
    final album = await _loadAlbum();
    if (album == null) return [];
    return album.getAssetListRange(start: start, end: end);
  }

  @override
  Future<Uint8List?> localThumbnail(AssetEntity asset) =>
      _localThumbnail(asset, _thumbnailSize);

  @override
  Future<Uint8List?> verificationThumbnail(AssetEntity asset) =>
      _localThumbnail(asset, _verificationSize);

  Future<Uint8List?> _localThumbnail(AssetEntity asset, ThumbnailSize size) =>
      localThumbnailData(asset, size, allowDegraded: false);
}

Future<Uint8List?> localThumbnailData(
  AssetEntity asset,
  ThumbnailSize size, {
  bool allowDegraded = true,
}) async {
  if (useNativeThumbnails) {
    return _device.thumbnail(
      asset.id,
      size.width,
      size.height,
      allowDegraded: allowDegraded,
    );
  }
  if (!await asset.isLocallyAvailable(isOrigin: false)) return null;
  return asset.thumbnailDataWithSize(size, quality: 80);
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

Future<Uint8List?> zoomImageData(AssetEntity asset, ThumbnailSize size) async {
  if (useNativeThumbnails) {
    return _device.sharpThumbnail(asset.id, size.width, size.height);
  }
  try {
    if (!await asset.isLocallyAvailable(isOrigin: true)) return null;
    return await asset.thumbnailDataWithSize(size, quality: 90);
  } catch (_) {
    return null;
  }
}
