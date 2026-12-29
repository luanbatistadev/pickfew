enum CategoryId { duplicates, blurry, screenshots, largeVideos }

class CategorySummary {
  final CategoryId id;
  final int count;
  final int bytes;
  final int cloudBytes;
  final String? coverAssetId;
  final DateTime updatedAt;

  int get totalBytes => bytes + cloudBytes;

  const CategorySummary({
    required this.id,
    required this.count,
    required this.bytes,
    this.cloudBytes = 0,
    this.coverAssetId,
    required this.updatedAt,
  });

  @override
  bool operator ==(Object other) =>
      other is CategorySummary &&
      other.id == id &&
      other.count == count &&
      other.bytes == bytes &&
      other.cloudBytes == cloudBytes &&
      other.coverAssetId == coverAssetId &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode =>
      Object.hash(id, count, bytes, cloudBytes, coverAssetId, updatedAt);
}
