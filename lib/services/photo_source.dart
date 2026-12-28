import 'dart:typed_data';

import 'package:photo_manager/photo_manager.dart';

abstract class PhotoSource {
  Future<int> count();
  Future<List<AssetEntity>> range(int start, int end);
  Future<Uint8List?> localThumbnail(AssetEntity asset);
  Future<int> localFileSize(AssetEntity asset);
}

class DevicePhotoSource implements PhotoSource {
  static const _thumbnailSize = ThumbnailSize.square(64);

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
  Future<Uint8List?> localThumbnail(AssetEntity asset) async {
    if (!await asset.isLocallyAvailable(isOrigin: false)) return null;
    return asset.thumbnailDataWithSize(_thumbnailSize, quality: 80);
  }

  @override
  Future<int> localFileSize(AssetEntity asset) async {
    if (!await asset.isLocallyAvailable()) return 0;
    final file = await asset.file;
    if (file == null) return 0;
    return file.length();
  }
}
