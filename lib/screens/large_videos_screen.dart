import 'package:flutter/material.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/device_info_channel.dart';
import '../services/media_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/asset_thumbnail.dart';
import '../widgets/delete_confirm_dialog.dart';
import '../widgets/gradient_progress_indicator.dart';

Future<Map<String, int>> _localFileSizes(List<String> ids) =>
    DeviceInfoChannel().localFileSizes(ids);

class LargeVideosScreen extends StatefulWidget {
  const LargeVideosScreen({
    super.key,
    required this.load,
    this.sizesOf = _localFileSizes,
  });

  final Future<List<MediaItem>> Function() load;
  final Future<Map<String, int>> Function(List<String> ids) sizesOf;

  @override
  State<LargeVideosScreen> createState() => _LargeVideosScreenState();
}

class _LargeVideosScreenState extends State<LargeVideosScreen> {
  final _selected = ValueNotifier<Set<String>>({});
  List<MediaItem>? _items;
  Map<String, int> _sizes = {};
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _selected.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    var items = <MediaItem>[];
    var sizes = <String, int>{};
    try {
      items = await widget.load();
      sizes = await widget.sizesOf([for (final i in items) i.asset.id]);
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _items = items;
      _sizes = sizes;
    });
  }

  void _toggle(MediaItem item) {
    final next = {..._selected.value};
    if (!next.remove(item.asset.id)) next.add(item.asset.id);
    _selected.value = next;
  }

  int _sizeOfIds(Set<String> ids) =>
      ids.fold(0, (sum, id) => sum + (_sizes[id] ?? 0));

  Future<void> _deleteSelected() async {
    final ids = _selected.value;
    final toDelete = _items!.where((i) => ids.contains(i.asset.id)).toList();
    if (toDelete.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteConfirmDialog(
        count: toDelete.length,
        sizeFuture: Future.value(_sizeOfIds(ids)),
        itemLabel: context.l10n.selectedFilesLabel,
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      final deletedCount = await MediaService().deleteMultipleMedia(toDelete);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.deletedSnack(deletedCount)),
          backgroundColor: AppColors.success,
        ),
      );
      _selected.value = {};
      await _load();
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    final Widget body;
    if (items == null || _isDeleting) {
      body = const Center(child: GradientProgressIndicator());
    } else if (items.isEmpty) {
      body = Center(
        child: Text(context.l10n.allClean, style: AppTextStyles.title),
      );
    } else {
      body = Column(
        children: [
          Expanded(
            child: ValueListenableBuilder<Set<String>>(
              valueListenable: _selected,
              builder: (context, selected, _) => GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                ),
                itemCount: items.length,
                itemBuilder: (context, index) => LargeVideoCell(
                  item: items[index],
                  sizeBytes: _sizes[items[index].asset.id] ?? 0,
                  isSelected: selected.contains(items[index].asset.id),
                  onTap: () => _toggle(items[index]),
                ),
              ),
            ),
          ),
          ValueListenableBuilder<Set<String>>(
            valueListenable: _selected,
            builder: (context, selected, _) => SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: selected.isEmpty ? null : _deleteSelected,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.danger,
                      minimumSize: const Size.fromHeight(52),
                    ),
                    child: Text(
                      context.l10n.videosSelectionLabel(
                        selected.length,
                        MediaItem.formatSize(_sizeOfIds(selected)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(context.l10n.largeVideosTitle, style: AppTextStyles.title),
      ),
      body: body,
    );
  }
}

class LargeVideoCell extends StatelessWidget {
  const LargeVideoCell({
    super.key,
    required this.item,
    required this.sizeBytes,
    required this.isSelected,
    required this.onTap,
  });

  final MediaItem item;
  final int sizeBytes;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AssetThumbnail(asset: item.asset),
            Positioned(
              left: 6,
              bottom: 6,
              right: 6,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  LargeVideoBadge(text: item.formattedDuration),
                  if (sizeBytes > 0)
                    Flexible(
                      child: LargeVideoBadge(
                        text: MediaItem.formatSize(sizeBytes),
                      ),
                    ),
                ],
              ),
            ),
            if (isSelected)
              ColoredBox(
                color: AppColors.primary.withValues(alpha: 0.35),
                child: const Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: EdgeInsets.all(6),
                    child: Icon(
                      Icons.check_circle,
                      color: AppColors.surface,
                      size: 24,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class LargeVideoBadge extends StatelessWidget {
  const LargeVideoBadge({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.textPrimary.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.caption.copyWith(
            color: AppColors.surface,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
