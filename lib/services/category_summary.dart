enum CategoryId { duplicates, blurry, screenshots, largeVideos }

class CategorySummary {
  final CategoryId id;
  final int count;
  final int bytes;
  final String? coverAssetId;
  final DateTime updatedAt;

  const CategorySummary({
    required this.id,
    required this.count,
    required this.bytes,
    this.coverAssetId,
    required this.updatedAt,
  });

  @override
  bool operator ==(Object other) =>
      other is CategorySummary &&
      other.id == id &&
      other.count == count &&
      other.bytes == bytes &&
      other.coverAssetId == coverAssetId &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(id, count, bytes, coverAssetId, updatedAt);
}
