import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:photo_manager/photo_manager.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/analytics.dart';
import '../services/category_scanner.dart';
import '../services/kept_media_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../widgets/delete_confirm_dialog.dart';
import '../widgets/delete_limit_sheet.dart';
import 'large_video_viewer.dart';

class OnThisDayViewer extends StatefulWidget {
  const OnThisDayViewer({
    super.key,
    required this.assets,
    required this.onRemoved,
    this.onDeleted,
  });

  final List<AssetEntity> assets;
  final ValueChanged<String> onRemoved;
  final ValueChanged<Set<String>>? onDeleted;

  @override
  State<OnThisDayViewer> createState() => _OnThisDayViewerState();
}

class _OnThisDayViewerState extends State<OnThisDayViewer> {
  late final _items = ValueNotifier<List<SizedMedia>?>([
    for (final asset in widget.assets)
      (item: MediaItem.fromAsset(asset), bytes: 0, cloudBytes: 0),
  ]);

  @override
  void dispose() {
    _items.dispose();
    super.dispose();
  }

  void _drop(String id) {
    _items.value = [
      for (final entry in _items.value ?? const <SizedMedia>[])
        if (entry.item.asset.id != id) entry,
    ];
    widget.onRemoved(id);
  }

  Future<void> _delete(SizedMedia entry) async {
    final size = entry.item.fileSizeAsync;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteConfirmDialog(
        title: context.l10n.selectedFilesTitle(1),
        sizeFuture: size,
      ),
    );
    final bytes = await size;
    if (confirmed != true || !mounted) return;
    final deleted = await deleteWithinLimit(context, [
      entry.item.asset.id,
    ], bytes: bytes, category: DeleteCategory.onThisDay);
    widget.onDeleted?.call(deleted);
    if (mounted && deleted.isNotEmpty) _drop(entry.item.asset.id);
  }

  Future<void> _keep(SizedMedia entry) async {
    await KeptMediaService().addKept(entry.item.asset.id);
    if (mounted) _drop(entry.item.asset.id);
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toLanguageTag();
    return LargeVideoViewer(
      items: _items,
      initialId: widget.assets.first.id,
      onDelete: _delete,
      onKeep: _keep,
      header: (context, page, items) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            DateFormat.yMMMMd(
              locale,
            ).format(items[page].item.asset.createDateTime),
            textAlign: TextAlign.center,
            style: AppTextStyles.title.copyWith(color: AppColors.surface),
          ),
          Text(
            context.l10n.positionOfTotal(page + 1, items.length),
            textAlign: TextAlign.center,
            style: AppTextStyles.caption.copyWith(
              color: AppColors.surface.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }
}
