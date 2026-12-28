import 'package:intl/intl.dart';
import 'package:photo_manager/photo_manager.dart';

import '../services/device_info_channel.dart';

class MediaItem {
  final AssetEntity asset;
  final bool isVideo;
  final bool isLivePhoto;
  final String title;
  final DateTime? createDate;

  const MediaItem({
    required this.asset,
    required this.isVideo,
    this.isLivePhoto = false,
    required this.title,
    this.createDate,
  });

  factory MediaItem.fromAsset(AssetEntity asset) {
    return MediaItem(
      asset: asset,
      isVideo: asset.type == AssetType.video,
      isLivePhoto: asset.isLivePhoto,
      title: (asset.title != null && asset.title!.isNotEmpty) ? asset.title! : asset.relativePath ?? 'Sem titulo',
      createDate: asset.createDateTime,
    );
  }

  Future<int> get fileSizeAsync async {
    final sizes = await DeviceInfoChannel().localFileSizes([asset.id]);
    return sizes[asset.id] ?? 0;
  }

  static String formatSize(int bytes) {
    const kb = 1024;
    const mb = kb * 1024;
    const gb = mb * 1024;

    final decimal = NumberFormat('0.0');
    if (bytes >= gb) return '${decimal.format(bytes / gb)} GB';
    if (bytes >= mb) return '${decimal.format(bytes / mb)} MB';
    if (bytes >= kb) return '${decimal.format(bytes / kb)} KB';
    return '$bytes B';
  }

  String get formattedDate {
    if (createDate == null) return 'Data desconhecida';
    final d = createDate!;
    return '${_pad(d.day)}/${_pad(d.month)}/${d.year}';
  }

  String get formattedDuration {
    if (!isVideo) return '';
    final duration = asset.videoDuration;
    return '${_pad(duration.inMinutes)}:${_pad(duration.inSeconds % 60)}';
  }

  String get dimensions => '${asset.width} x ${asset.height}';

  static String _pad(int value) => value.toString().padLeft(2, '0');
}
