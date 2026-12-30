import 'package:flutter/material.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/analytics.dart';
import '../services/category_scanner.dart';
import '../services/kept_media_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/asset_thumbnail.dart';
import '../widgets/delete_confirm_dialog.dart';
import '../widgets/delete_limit_sheet.dart';
import '../widgets/gradient_progress_indicator.dart';
import 'large_video_viewer.dart';

class LargeVideosScreen extends StatefulWidget {
  const LargeVideosScreen({super.key, required this.load, this.onDeleted});

  final Stream<List<SizedMedia>> Function() load;
  final ValueChanged<Set<String>>? onDeleted;

  @override
  State<LargeVideosScreen> createState() => _LargeVideosScreenState();
}

class _LargeVideosScreenState extends State<LargeVideosScreen> {
  final _selected = ValueNotifier<Set<String>>({});
  final _items = ValueNotifier<List<SizedMedia>?>(null);
  final _isDeleting = ValueNotifier(false);
  Map<String, int> _sizes = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _selected.dispose();
    _items.dispose();
    _isDeleting.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    List<SizedMedia>? latest;
    try {
      await for (final items in widget.load()) {
        if (!mounted) return;
        latest = items;
        if (items.isNotEmpty) _show(items);
      }
    } catch (_) {}
    if (mounted) _show(latest ?? const []);
  }

  void _show(List<SizedMedia> items) {
    _sizes = {
      for (final entry in items)
        entry.item.asset.id: entry.bytes + entry.cloudBytes,
    };
    _items.value = items;
  }

  void _toggle(MediaItem item) {
    final next = {..._selected.value};
    if (!next.remove(item.asset.id)) next.add(item.asset.id);
    _selected.value = next;
  }

  int _sizeOfIds(Set<String> ids) =>
      ids.fold(0, (sum, id) => sum + (_sizes[id] ?? 0));

  Future<void> _deleteSelected() {
    final ids = _selected.value;
    return _delete([
      for (final entry in _items.value ?? const <SizedMedia>[])
        if (ids.contains(entry.item.asset.id)) entry.item,
    ]);
  }

  Future<void> _delete(List<MediaItem> toDelete) async {
    if (toDelete.isEmpty) return;
    final ids = {for (final item in toDelete) item.asset.id};
    final bytes = _sizeOfIds(ids);

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteConfirmDialog(
        title: context.l10n.selectedFilesTitle(toDelete.length),
        sizeFuture: Future.value(bytes),
      ),
    );
    if (confirmed != true || !mounted) return;

    _isDeleting.value = true;
    try {
      final deleted = await deleteWithinLimit(context, [
        for (final item in toDelete) item.asset.id,
      ], bytes: bytes, category: DeleteCategory.largeVideos);
      widget.onDeleted?.call(deleted);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.deletedSnack(deleted.length)),
          backgroundColor: AppColors.success,
        ),
      );
      _drop(deleted, deleted);
    } finally {
      if (mounted) _isDeleting.value = false;
    }
  }

  void _drop(Set<String> unselect, Set<String> remove) {
    _selected.value = _selected.value.difference(unselect);
    _items.value = [
      for (final entry in _items.value ?? const <SizedMedia>[])
        if (!remove.contains(entry.item.asset.id)) entry,
    ];
  }

  Future<void> _keep(SizedMedia entry) async {
    final id = entry.item.asset.id;
    await KeptMediaService().addKept(id);
    if (mounted) _drop({id}, {id});
  }

  void _open(SizedMedia entry) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => LargeVideoViewer(
          items: _items,
          initialId: entry.item.asset.id,
          onDelete: (entry) => _delete([entry.item]),
          onKeep: _keep,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(context.l10n.largeVideosTitle, style: AppTextStyles.title),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([_items, _isDeleting]),
        builder: (context, _) {
          final items = _items.value;
          if (items == null || _isDeleting.value) {
            return const Center(child: GradientProgressIndicator());
          }
          if (items.isEmpty) {
            return Center(
              child: Text(context.l10n.allClean, style: AppTextStyles.title),
            );
          }
          return Column(
            children: [
              Expanded(
                child: ValueListenableBuilder<Set<String>>(
                  valueListenable: _selected,
                  builder: (context, selected, _) => GridView.builder(
                    padding: const EdgeInsets.all(12),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                        ),
                    itemCount: items.length,
                    itemBuilder: (context, index) => LargeVideoCell(
                      item: items[index].item,
                      sizeBytes: _sizes[items[index].item.asset.id] ?? 0,
                      isSelected: selected.contains(items[index].item.asset.id),
                      onTap: () => _open(items[index]),
                      onToggle: () => _toggle(items[index].item),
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
                          selected.isEmpty
                              ? context.l10n.selectVideos
                              : context.l10n.videosSelectionLabel(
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
        },
      ),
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
    required this.onToggle,
  });

  final MediaItem item;
  final int sizeBytes;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onToggle,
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
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 4,
                runSpacing: 4,
                children: [
                  LargeVideoBadge(text: item.formattedDuration),
                  if (sizeBytes > 0)
                    LargeVideoBadge(text: MediaItem.formatSize(sizeBytes)),
                ],
              ),
            ),
            if (isSelected)
              ColoredBox(color: AppColors.primary.withValues(alpha: 0.35)),
            Positioned(
              top: 0,
              right: 0,
              child: Semantics(
                button: true,
                selected: isSelected,
                label: isSelected ? context.l10n.deselect : context.l10n.select,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onToggle,
                  child: SizedBox.square(
                    dimension: 44,
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          isSelected
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          color: AppColors.surface,
                          size: 24,
                        ),
                      ),
                    ),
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
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            maxLines: 1,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.surface,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
