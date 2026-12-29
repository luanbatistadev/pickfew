import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/media_item.dart';
import 'kept_media_service.dart';

class SwipeResult {
  final DateTime? date;
  final bool isOnThisDay;
  final int deletedCount;
  final int keptCount;

  SwipeResult({
    this.date,
    this.isOnThisDay = false,
    required this.deletedCount,
    required this.keptCount,
  });

  bool get hasChanges => deletedCount > 0 || keptCount > 0;
}

class MediaService {
  static final MediaService _instance = MediaService._internal();
  factory MediaService() => _instance;
  MediaService._internal();

  final KeptMediaService _keptService = KeptMediaService();

  Future<bool> requestPermission() async {
    final permission = await PhotoManager.requestPermissionExtend();
    return permission.hasAccess;
  }

  Future<List<MediaItem>> loadMediaByDayAndYear({
    required int day,
    required int month,
    required int year,
    required AssetPathEntity album,
  }) async {
    return _loadMediaWithFilter(
      min: DateTime(year, month, day),
      max: DateTime(year, month, day, 23, 59, 59),
    );
  }

  Future<List<MediaItem>> loadMediaByDate({
    required DateTime date,
    required AssetPathEntity album,
  }) async {
    return _loadMediaWithFilter(
      min: DateTime(date.year, date.month),
      max: DateTime(date.year, date.month + 1, 0, 23, 59, 59),
    );
  }

  Future<List<MediaItem>> _loadMediaWithFilter({
    required DateTime min,
    required DateTime max,
  }) async {
    final filter = FilterOptionGroup(
      createTimeCond: DateTimeCond(min: min, max: max),
      orders: [const OrderOption(type: OrderOptionType.createDate, asc: false)],
    );

    final albums = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      hasAll: true,
      filterOption: filter,
    );

    if (albums.isEmpty) return [];

    final allPhotos = albums.first;
    final count = await allPhotos.assetCountAsync;
    final assets = await allPhotos.getAssetListRange(start: 0, end: count);

    return assets
        .where((e) => !_keptService.isKept(e.id))
        .map(MediaItem.fromAsset)
        .toList();
  }

  Future<List<AssetEntity>> loadOnThisDay({int limit = 20, int maxYearsBack = 20}) async {
    final now = DateTime.now();
    final found = <AssetEntity>[];
    try {
      for (var year = now.year - 1; year >= now.year - maxYearsBack && found.length < limit; year--) {
        if (now.month == 2 && now.day == 29 && DateTime(year, 2, 29).month != 2) continue;
        final albums = await PhotoManager.getAssetPathList(
          type: RequestType.image,
          hasAll: true,
          filterOption: FilterOptionGroup(
            createTimeCond: DateTimeCond(
              min: DateTime(year, now.month, now.day),
              max: DateTime(year, now.month, now.day, 23, 59, 59),
            ),
          ),
        );
        if (albums.isEmpty) continue;
        final assets = await albums.first.getAssetListRange(start: 0, end: limit - found.length);
        found.addAll(assets.where((asset) => !_keptService.isKept(asset.id)));
      }
    } catch (e) {
      debugPrint('On this day failed: $e');
    }
    return found;
  }

  Future<List<MediaItem>> loadAllMedia() async {
    final albums = await PhotoManager.getAssetPathList(type: RequestType.common, hasAll: true);
    if (albums.isEmpty) return [];

    final album = albums.first;
    final totalCount = await album.assetCountAsync;
    const pageSize = 200;
    const maxItems = 5000;
    final List<MediaItem> result = [];

    for (var start = 0; start < totalCount && result.length < maxItems; start += pageSize) {
      final end = (start + pageSize).clamp(0, totalCount);
      final assets = await album.getAssetListRange(start: start, end: end);
      for (final asset in assets) {
        if (_keptService.isKept(asset.id)) continue;
        result.add(MediaItem.fromAsset(asset));
        if (result.length >= maxItems) break;
      }
    }

    return result;
  }

  Future<int> deleteMultipleMedia(List<MediaItem> mediaItems) async {
    final ids = mediaItems.map((m) => m.asset.id).toList();
    return deleteByIds(ids);
  }

  Future<int> deleteByIds(List<String> ids) async =>
      (await deleteReturningIds(ids)).length;

  Future<List<String>> deleteReturningIds(List<String> ids) async {
    try {
      return await PhotoManager.editor.deleteWithIds(ids);
    } catch (e) {
      return const [];
    }
  }

  Future<bool> setFavorite(AssetEntity asset, {required bool favorite}) async {
    try {
      if (Platform.isIOS || Platform.isMacOS) {
        await PhotoManager.editor.darwin.favoriteAsset(
          entity: asset,
          favorite: favorite,
        );
        return true;
      }
      if (Platform.isAndroid) {
        await PhotoManager.editor.android.favoriteAsset(
          entity: asset,
          favorite: favorite,
        );
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}
