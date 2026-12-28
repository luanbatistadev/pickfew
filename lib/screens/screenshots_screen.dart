import 'dart:async';

import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/media_service.dart';
import '../services/screenshot_detector_service.dart';
import '../theme/app_colors.dart';
import '../widgets/asset_thumbnail.dart';
import '../widgets/delete_confirm_dialog.dart';
import '../widgets/gradient_progress_indicator.dart';
import '../widgets/image_viewer.dart';

String screenshotAgeLabel(AppLocalizations l10n, ScreenshotAge age) => switch (age) {
  ScreenshotAge.lastWeek => l10n.ageLastWeek,
  ScreenshotAge.lastMonth => l10n.ageLastMonth,
  ScreenshotAge.last3Months => l10n.ageLast3Months,
  ScreenshotAge.last6Months => l10n.ageLast6Months,
  ScreenshotAge.olderThan6Months => l10n.ageOlderThan6Months,
};

class ScreenshotsScreen extends StatefulWidget {
  const ScreenshotsScreen({super.key});

  @override
  State<ScreenshotsScreen> createState() => _ScreenshotsScreenState();
}

class _ScreenshotsScreenState extends State<ScreenshotsScreen> {
  final _detector = ScreenshotDetectorService();
  final _mediaService = MediaService();
  final Set<String> _selectedToDelete = {};

  bool _isScanning = true;
  bool _isDeleting = false;
  Map<ScreenshotAge, ScreenshotGroup> _groups = {};
  int _progress = 0;
  int _total = 0;
  String? _error;
  StreamSubscription<ScreenshotScanProgress>? _subscription;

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
      _groups = {};
      _selectedToDelete.clear();
      _error = null;
    });

    _subscription = _detector.detectScreenshotsStream().listen(
      (event) {
        if (!mounted) return;
        setState(() {
          _progress = event.current;
          _total = event.total;
          _groups = event.groups;
          if (event.isComplete) _isScanning = false;
          if (event.error != null) _error = event.error;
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

  List<ScreenshotGroup> get _sortedGroups {
    final sorted = _groups.values.toList();
    sorted.sort((a, b) => b.age.index.compareTo(a.age.index));
    return sorted;
  }

  void _toggleSelection(MediaItem item) {
    setState(() {
      final id = item.asset.id;
      if (!_selectedToDelete.remove(id)) {
        _selectedToDelete.add(id);
      }
    });
  }

  void _selectAllInGroup(ScreenshotGroup group) {
    setState(() {
      for (final item in group.items) {
        _selectedToDelete.add(item.asset.id);
      }
    });
  }

  void _deselectAllInGroup(ScreenshotGroup group) {
    setState(() {
      for (final item in group.items) {
        _selectedToDelete.remove(item.asset.id);
      }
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

    final toDelete = _groups.values
        .expand((g) => g.items)
        .where((item) => _selectedToDelete.contains(item.asset.id))
        .toList();

    final sizeFuture = _computeTotalSize(toDelete);

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteConfirmDialog(
        title: context.l10n.selectedPrintsTitle(toDelete.length),
        sizeFuture: sizeFuture,
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);

    final deleted = await _mediaService.deleteMultipleMedia(toDelete);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.deletedPrintsSnack(deleted)),
        backgroundColor: AppColors.success,
      ),
    );
    _scan();
  }

  void _openViewer(List<MediaItem> items, int initialIndex) {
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
      body = _ScreenshotsList(
        groups: _sortedGroups,
        selectedToDelete: _selectedToDelete,
        onToggleSelection: _toggleSelection,
        onSelectAll: _selectAllInGroup,
        onDeselectAll: _deselectAllInGroup,
        onOpenViewer: _openViewer,
        isScanning: _isScanning,
        progress: _progress,
        total: _total,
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
          context.l10n.categoryScreenshots,
          style: TextStyle(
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
            context.l10n.printsScanError,
            style: TextStyle(color: AppColors.textPrimary, fontSize: 18),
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
              style: TextStyle(color: AppColors.surface),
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
          Icon(Icons.screenshot, size: 80, color: AppColors.textSecondary),
          const SizedBox(height: 24),
          Text(
            context.l10n.printsEmptyTitle,
            style: TextStyle(color: AppColors.textPrimary, fontSize: 18),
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
            style: TextStyle(color: AppColors.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _ScreenshotsList extends StatelessWidget {
  final List<ScreenshotGroup> groups;
  final Set<String> selectedToDelete;
  final void Function(MediaItem) onToggleSelection;
  final void Function(ScreenshotGroup) onSelectAll;
  final void Function(ScreenshotGroup) onDeselectAll;
  final void Function(List<MediaItem>, int) onOpenViewer;
  final bool isScanning;
  final int progress;
  final int total;

  const _ScreenshotsList({
    required this.groups,
    required this.selectedToDelete,
    required this.onToggleSelection,
    required this.onSelectAll,
    required this.onDeselectAll,
    required this.onOpenViewer,
    required this.isScanning,
    required this.progress,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final itemCount = groups.length + 1 + (isScanning ? 1 : 0);

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (index == 0) {
          return _ScreenshotsSummary(groups: groups, isScanning: isScanning);
        }

        if (isScanning && index == itemCount - 1) {
          return _ScanningIndicator(progress: progress, total: total);
        }

        return _ScreenshotGroupCard(
          group: groups[index - 1],
          selectedToDelete: selectedToDelete,
          onToggleSelection: onToggleSelection,
          onSelectAll: onSelectAll,
          onDeselectAll: onDeselectAll,
          onOpenViewer: onOpenViewer,
        );
      },
    );
  }
}

class _ScreenshotsSummary extends StatelessWidget {
  final List<ScreenshotGroup> groups;
  final bool isScanning;

  const _ScreenshotsSummary({required this.groups, required this.isScanning});

  @override
  Widget build(BuildContext context) {
    final totalScreenshots = groups.fold<int>(
      0,
      (sum, g) => sum + g.items.length,
    );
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
            icon: Icons.screenshot,
            value: '$totalScreenshots${isScanning ? '+' : ''}',
            label: context.l10n.summaryPrints,
          ),
          _SummaryItem(
            icon: Icons.folder,
            value: '${groups.length}${isScanning ? '+' : ''}',
            label: context.l10n.summaryPeriods,
          ),
        ],
      ),
    );
  }
}

class _ScanningIndicator extends StatelessWidget {
  final int progress;
  final int total;

  const _ScanningIndicator({required this.progress, required this.total});

  @override
  Widget build(BuildContext context) {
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
                  context.l10n.scanningMorePrints,
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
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

class _ScreenshotGroupCard extends StatelessWidget {
  final ScreenshotGroup group;
  final Set<String> selectedToDelete;
  final void Function(MediaItem) onToggleSelection;
  final void Function(ScreenshotGroup) onSelectAll;
  final void Function(ScreenshotGroup) onDeselectAll;
  final void Function(List<MediaItem>, int) onOpenViewer;

  const _ScreenshotGroupCard({
    required this.group,
    required this.selectedToDelete,
    required this.onToggleSelection,
    required this.onSelectAll,
    required this.onDeselectAll,
    required this.onOpenViewer,
  });

  bool get _allSelected =>
      group.items.isNotEmpty &&
      group.items.every((i) => selectedToDelete.contains(i.asset.id));

  @override
  Widget build(BuildContext context) {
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
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      screenshotAgeLabel(context.l10n, group.age),
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      context.l10n.groupPrintCount(group.items.length),
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                TextButton(
                  onPressed: () =>
                      _allSelected ? onDeselectAll(group) : onSelectAll(group),
                  child: Text(
                    _allSelected ? context.l10n.deselectAll : context.l10n.selectAll,
                    style: const TextStyle(color: AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: 120,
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
                  const Size(74, 114),
                  MediaQuery.devicePixelRatioOf(context),
                );
                return _ScreenshotThumb(
                  item: item,
                  isSelected: isSelected,
                  onTap: () => onToggleSelection(item),
                  onOpenViewer: () => onOpenViewer(group.items, index),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _ScreenshotThumb extends StatelessWidget {
  final MediaItem item;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onOpenViewer;

  const _ScreenshotThumb({
    required this.item,
    required this.isSelected,
    required this.onTap,
    required this.onOpenViewer,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 80,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.danger : Colors.transparent,
            width: 3,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(9),
              child: AssetThumbnail(asset: item.asset),
            ),
            Positioned(
              bottom: 4,
              right: 4,
              child: GestureDetector(
                onTap: onOpenViewer,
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
            ),
            if (isSelected)
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  color: AppColors.danger.withValues(alpha: 0.4),
                ),
                child: const Center(
                  child: Icon(
                    Icons.check_circle,
                    color: AppColors.surface,
                    size: 28,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
