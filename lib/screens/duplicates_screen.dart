import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/category_scanner.dart';
import '../services/duplicate_detector_service.dart';
import '../services/kept_media_service.dart';
import '../services/media_service.dart';
import '../theme/app_colors.dart';
import '../widgets/asset_thumbnail.dart';
import '../widgets/delete_confirm_dialog.dart';
import '../widgets/gradient_progress_indicator.dart';
import '../widgets/home/storage_card.dart';
import '../widgets/image_viewer.dart';

class DuplicatesScreen extends StatefulWidget {
  const DuplicatesScreen({super.key, required this.scanner});

  final CategoryScanner scanner;

  @override
  State<DuplicatesScreen> createState() => _DuplicatesScreenState();
}

class _DuplicatesScreenState extends State<DuplicatesScreen> {
  final MediaService _mediaService = MediaService();
  final KeptMediaService _keptService = KeptMediaService();
  late final Listenable _updates = Listenable.merge([
    widget.scanner.summaries,
    widget.scanner.scanProgress,
  ]);

  bool _isDeleting = false;
  List<DuplicateGroup> _groups = [];
  final Set<String> _selectedToDelete = {};
  ScanProgress? _progress;

  bool get _isScanning => _progress != null && !_progress!.paused;

  @override
  void initState() {
    super.initState();
    _read();
    _updates.addListener(_refresh);
  }

  @override
  void dispose() {
    _updates.removeListener(_refresh);
    super.dispose();
  }

  void _read() {
    _groups = widget.scanner.duplicateGroups();
    _progress = widget.scanner.scanProgress.value;
  }

  void _refresh() {
    if (mounted) setState(_read);
  }

  void _toggleSelection(MediaItem item) {
    setState(() {
      if (_selectedToDelete.contains(item.asset.id)) {
        _selectedToDelete.remove(item.asset.id);
      } else {
        _selectedToDelete.add(item.asset.id);
      }
    });
  }

  void _selectAllExceptFirst(DuplicateGroup group) {
    setState(() => _selectedToDelete.addAll(group.suggestedDeletions));
  }

  Future<void> _keepGroup(DuplicateGroup group) async {
    final ids = group.items.map((item) => item.asset.id).toList();
    final idsSet = ids.toSet();
    await _keptService.addKeptBatch(ids);

    setState(() {
      for (final id in ids) {
        _selectedToDelete.remove(id);
      }
      _groups = _groups.where((g) {
        if (g.items.isEmpty) return false;
        return !g.items.any((item) => idsSet.contains(item.asset.id));
      }).toList();
    });
  }

  Future<void> _deleteSelected() async {
    if (_selectedToDelete.isEmpty) return;

    final toDelete = <MediaItem>[];
    for (final group in _groups) {
      for (final item in group.items) {
        if (_selectedToDelete.contains(item.asset.id)) {
          toDelete.add(item);
        }
      }
    }


    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteConfirmDialog(
        title: context.l10n.selectedFilesTitle(toDelete.length),
        sizeFuture: Future.value(
          toDelete.fold<int>(
            0,
            (sum, i) => sum + widget.scanner.sizeOf(i.asset.id),
          ),
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);

    final deleted = (await _mediaService.deleteReturningIds([
      for (final item in toDelete) item.asset.id,
    ])).toSet();
    widget.scanner.forget(deleted);

    if (!mounted) return;

    setState(() {
      _read();
      _selectedToDelete.clear();
      _isDeleting = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.deletedSnack(deleted.length)),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _openViewer(DuplicateGroup group, int initialIndex) {
    final items = group.items;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ImageViewer(
          items: items,
          initialIndex: initialIndex,
          selectedToDelete: _selectedToDelete,
          onToggleSelection: _toggleSelection,
          accentColor: AppColors.primary,
        ),
      ),
    ).then((_) => setState(() {}));
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;

    if (_isDeleting) {
      body = const _DeletingWidget();
    } else if (!_isScanning && _groups.isEmpty) {
      body = const _EmptyWidget();
    } else {
      body = _DuplicatesList(
        groups: _groups,
        selectedToDelete: _selectedToDelete,
        onToggleSelection: _toggleSelection,
        onSelectAllExceptFirst: _selectAllExceptFirst,
        onKeepGroup: _keepGroup,
        onOpenViewer: _openViewer,
        progress: _isScanning ? _progress : null,
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          context.l10n.duplicatesTitle,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (_groups.isNotEmpty &&
              _selectedToDelete.isNotEmpty &&
              !_isDeleting)
            TextButton.icon(
              onPressed: _deleteSelected,
              icon: const Icon(Icons.delete, color: AppColors.danger),
              label: Text(
                context.l10n.deleteSelected(_selectedToDelete.length),
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
        ],
      ),
      body: body,
    );
  }
}

class _EmptyWidget extends StatelessWidget {
  const _EmptyWidget();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.check_circle_outline,
            size: 80,
            color: AppColors.textSecondary,
          ),
          const SizedBox(height: 24),
          Text(
            context.l10n.emptyTitle,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 18),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.emptySubtitle,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _DeletingWidget extends StatelessWidget {
  const _DeletingWidget();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const GradientProgressIndicator(),
          const SizedBox(height: 24),
          Text(
            context.l10n.deleting,
            style: const TextStyle(color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _DuplicatesList extends StatelessWidget {
  final List<DuplicateGroup> groups;
  final Set<String> selectedToDelete;
  final void Function(MediaItem) onToggleSelection;
  final void Function(DuplicateGroup) onSelectAllExceptFirst;
  final void Function(DuplicateGroup) onKeepGroup;
  final void Function(DuplicateGroup, int) onOpenViewer;
  final ScanProgress? progress;

  const _DuplicatesList({
    required this.groups,
    required this.selectedToDelete,
    required this.onToggleSelection,
    required this.onSelectAllExceptFirst,
    required this.onKeepGroup,
    required this.onOpenViewer,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final progress = this.progress;
    final isScanning = progress != null;
    final itemCount = groups.length + 1 + (isScanning ? 1 : 0);

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (index == 0) {
          return _DuplicatesSummary(
            groupCount: groups.length,
            isScanning: isScanning,
            groups: groups,
          );
        }

        if (isScanning && index == itemCount - 1) {
          return _ScanningIndicator(progress: progress);
        }

        final group = groups[index - 1];
        return _DuplicateGroupCard(
          key: ValueKey(group.items.first.asset.id),
          group: group,
          groupIndex: index,
          selectedToDelete: selectedToDelete,
          onToggleSelection: onToggleSelection,
          onSelectAllExceptFirst: onSelectAllExceptFirst,
          onKeepGroup: onKeepGroup,
          onOpenViewer: onOpenViewer,
        );
      },
    );
  }
}

class _DuplicatesSummary extends StatelessWidget {
  final int groupCount;
  final bool isScanning;
  final List<DuplicateGroup> groups;

  const _DuplicatesSummary({
    required this.groupCount,
    required this.isScanning,
    required this.groups,
  });

  @override
  Widget build(BuildContext context) {
    final totalDuplicates = groups.fold<int>(
      0,
      (sum, g) => sum + g.items.length - 1,
    );
    final totalPhotos = groups.fold<int>(0, (sum, g) => sum + g.items.length);
    final suffix = isScanning ? '+' : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _SummaryItem(
            icon: Icons.photo_library,
            value: '$groupCount$suffix',
            label: context.l10n.summaryGroups,
          ),
          _SummaryItem(
            icon: Icons.content_copy,
            value: '$totalDuplicates$suffix',
            label: context.l10n.summaryDuplicates,
          ),
          _SummaryItem(
            icon: Icons.photo,
            value: '$totalPhotos$suffix',
            label: context.l10n.summaryPhotos,
          ),
        ],
      ),
    );
  }
}

class _ScanningIndicator extends StatelessWidget {
  final ScanProgress progress;

  const _ScanningIndicator({required this.progress});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: ScanProgressLine(progress: progress),
    );
  }
}

class _SummaryItem extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;

  const _SummaryItem({
    required this.icon,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: AppColors.primary, size: 24),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ],
    );
  }
}

class _DuplicateGroupCard extends StatelessWidget {
  final DuplicateGroup group;
  final int groupIndex;
  final Set<String> selectedToDelete;
  final void Function(MediaItem) onToggleSelection;
  final void Function(DuplicateGroup) onSelectAllExceptFirst;
  final void Function(DuplicateGroup) onKeepGroup;
  final void Function(DuplicateGroup, int) onOpenViewer;

  const _DuplicateGroupCard({
    super.key,
    required this.group,
    required this.groupIndex,
    required this.selectedToDelete,
    required this.onToggleSelection,
    required this.onSelectAllExceptFirst,
    required this.onKeepGroup,
    required this.onOpenViewer,
  });

  @override
  Widget build(BuildContext context) {
    final dateTimeText = group.items.isEmpty
        ? ''
        : DateFormat.yMd(
            Localizations.localeOf(context).toString(),
          ).add_Hm().format(group.items.first.asset.createDateTime);
    final selectedInGroup = group.items
        .where((i) => selectedToDelete.contains(i.asset.id))
        .length;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    context.l10n.groupPhotoCount(group.items.length),
                    style: const TextStyle(
                      color: AppColors.surface,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    dateTimeText,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (selectedInGroup > 0)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          context.l10n.groupSelectedCount(selectedInGroup),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ),
                  ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onKeepGroup(group),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      context.l10n.keep,
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 160,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: group.items.length,
              itemBuilder: (context, index) {
                final item = group.items[index];
                final isSelected = selectedToDelete.contains(item.asset.id);
                prefetchThumbnails(
                  [
                    for (final next in group.items.skip(index + 1).take(3))
                      next.asset,
                  ],
                  const Size(114, 154),
                  MediaQuery.devicePixelRatioOf(context),
                );
                return _DuplicateThumb(
                  item: item,
                  isSelected: isSelected,
                  isFirst: index == 0,
                  onTap: () => onToggleSelection(item),
                  onLongPress: () => onOpenViewer(group, index),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => onSelectAllExceptFirst(group),
                icon: const Icon(Icons.auto_fix_high, size: 18),
                label: Text(context.l10n.deleteCopies),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: BorderSide(
                    color: AppColors.danger.withValues(alpha: 0.5),
                  ),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DuplicateThumb extends StatelessWidget {
  final MediaItem item;
  final bool isSelected;
  final bool isFirst;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _DuplicateThumb({
    required this.item,
    required this.isSelected,
    required this.isFirst,
    required this.onTap,
    required this.onLongPress,
  });

  Color get _borderColor {
    if (isSelected) return AppColors.danger;
    if (isFirst) return AppColors.success;
    return Colors.transparent;
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 120,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _borderColor, width: 3),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: AppColors.danger.withValues(alpha: 0.3),
                    blurRadius: 8,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: AssetThumbnail(asset: item.asset),
            ),
            if (isSelected)
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  color: AppColors.danger.withValues(alpha: 0.5),
                ),
                child: const Center(
                  child: Icon(
                    Icons.check_circle,
                    color: AppColors.surface,
                    size: 40,
                  ),
                ),
              ),
            Positioned(
              top: 6,
              left: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: isFirst
                      ? AppColors.success
                      : AppColors.textPrimary.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isFirst ? context.l10n.keep : context.l10n.copyLabel,
                  style: const TextStyle(
                    color: AppColors.surface,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.textPrimary.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Icon(
                  Icons.fullscreen,
                  color: AppColors.surface,
                  size: 16,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
