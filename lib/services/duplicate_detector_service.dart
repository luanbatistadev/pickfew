import '../models/media_item.dart';

class DuplicateGroup {
  final List<MediaItem> items;

  const DuplicateGroup({required this.items});

  Iterable<String> get suggestedDeletions => [
    for (final item in items.skip(1))
      if (!item.asset.isFavorite) item.asset.id,
  ];
}
