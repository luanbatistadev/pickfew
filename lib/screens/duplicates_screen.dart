import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/duplicate_detector_service.dart';
import '../services/kept_media_service.dart';
import '../services/media_service.dart';
import '../theme/app_colors.dart';
import '../widgets/asset_thumbnail.dart';
import '../widgets/delete_confirm_dialog.dart';
import '../widgets/gradient_progress_indicator.dart';
import '../widgets/image_viewer.dart';

class DuplicatesScreen extends StatefulWidget {
  const DuplicatesScreen({super.key, this.detector});

  final DuplicateDetectorService? detector;

  @override
  State<DuplicatesScreen> createState() => _DuplicatesScreenState();
}

class _DuplicatesScreenState extends State<DuplicatesScreen> {
  late final DuplicateDetectorService _detector =
      widget.detector ?? DuplicateDetectorService();
  final MediaService _mediaService = MediaService();
  final KeptMediaService _keptService = KeptMediaService();

  bool _isScanning = true;
  bool _isDeleting = false;
  List<DuplicateGroup> _groups = [];
  final Set<String> _selectedToDelete = {};
  int _progress = 0;
  int _total = 0;
  ScanPhase _phase = ScanPhase.loading;
  String? _error;
  StreamSubscription<DuplicateScanProgress>? _subscription;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  void _scan() {
    _subscription?.cancel();

    setState(() {
      _isScanning = true;
      _isDeleting = false;
      _progress = 0;
      _total = 0;
      _phase = ScanPhase.loading;
      _groups = [];
      _selectedToDelete.clear();
      _error = null;
    });

    _subscription = _detector.detectDuplicatesStream().listen(
      (event) {
        if (!mounted) return;

        setState(() {
          _progress = event.current;
          _total = event.total;
          _phase = event.phase;

          if (event.newGroup != null) {
            _groups.add(event.newGroup!);
          }

          if (event.isComplete) {
            _isScanning = false;
          }

          if (event.error != null) {
            _error = event.error;
          }
        });
      },
      onError: (e) {
        if (!mounted) return;
        setState(() {
          _isScanning = false;
          _error = e.toString();
        });
      },
    );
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

  Future<int> _computeTotalSize(List<MediaItem> items) async {
    int total = 0;
    for (final item in items) {
      total += await item.fileSizeAsync;
    }
    return total;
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

    final sizeFuture = _computeTotalSize(toDelete);

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteConfirmDialog(
        count: toDelete.length,
        sizeFuture: sizeFuture,
        itemLabel: context.l10n.selectedFilesLabel,
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);

    final deleted = await _mediaService.deleteMultipleMedia(toDelete);

    if (!mounted) return;

    setState(() {
      final updatedGroups = <DuplicateGroup>[];
      for (final group in _groups) {
        final remainingItems = group.items
            .where((item) => !_selectedToDelete.contains(item.asset.id))
            .toList();
        if (remainingItems.length > 1) {
          updatedGroups.add(DuplicateGroup(items: remainingItems));
        }
      }
      _groups = updatedGroups;
      _selectedToDelete.clear();
      _isDeleting = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.deletedSnack(deleted)),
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
    } else if (_error != null && _groups.isEmpty) {
      body = _ErrorWidget(error: _error!, onRetry: _scan);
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
        isScanning: _isScanning,
        progress: _progress,
        total: _total,
        phase: _phase,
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

class _ErrorWidget extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;

  const _ErrorWidget({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 80, color: AppColors.textSecondary),
          const SizedBox(height: 24),
          Text(
            context.l10n.scanError,
            style: const TextStyle(color: AppColors.textPrimary, fontSize: 18),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              error,
              style: TextStyle(color: AppColors.textSecondary),
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: onRetry,
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.primary),
            child: Text(
              context.l10n.retry,
              style: const TextStyle(color: AppColors.surface),
            ),
          ),
        ],
      ),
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
  final bool isScanning;
  final int progress;
  final int total;
  final ScanPhase phase;

  const _DuplicatesList({
    required this.groups,
    required this.selectedToDelete,
    required this.onToggleSelection,
    required this.onSelectAllExceptFirst,
    required this.onKeepGroup,
    required this.onOpenViewer,
    required this.isScanning,
    required this.progress,
    required this.total,
    required this.phase,
  });

  @override
  Widget build(BuildContext context) {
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
          return _ScanningIndicator(
            progress: progress,
            total: total,
            phase: phase,
          );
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
  final int progress;
  final int total;
  final ScanPhase phase;

  const _ScanningIndicator({
    required this.progress,
    required this.total,
    required this.phase,
  });

  @override
  Widget build(BuildContext context) {
    final phaseText = switch (phase) {
      ScanPhase.loading => context.l10n.phaseLoading,
      ScanPhase.grouping => context.l10n.phaseGrouping,
      ScanPhase.hashing => context.l10n.phaseHashing,
    };
    final percent = total > 0 ? (progress / total * 100).toInt() : 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 24,
            height: 24,
            child: GradientProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  phaseText,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$progress / $total ($percent%)',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
