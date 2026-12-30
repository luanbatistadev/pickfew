import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:pickfew/models/media_item.dart';
import 'package:pickfew/services/duplicate_detector_service.dart';

AssetEntity asset(
  String id, {
  int width = 100,
  int height = 100,
  bool favorite = false,
}) {
  return AssetEntity(
    id: id,
    typeInt: 1,
    width: width,
    height: height,
    modifiedDateSecond: 1000,
    isFavorite: favorite,
  );
}

void main() {
  test('suggested deletions never include favorites', () {
    final group = DuplicateGroup(
      items: [
        MediaItem.fromAsset(asset('keeper', favorite: true)),
        MediaItem.fromAsset(asset('fav', favorite: true)),
        MediaItem.fromAsset(asset('copy')),
      ],
    );
    expect(group.suggestedDeletions, ['copy']);
  });
}
