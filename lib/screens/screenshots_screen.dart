import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../services/category_scanner.dart';
import '../services/media_service.dart';
import '../services/screenshot_detector_service.dart';
import '../theme/app_colors.dart';
import '../widgets/asset_thumbnail.dart';
import '../widgets/delete_confirm_dialog.dart';
import '../widgets/gradient_progress_indicator.dart';
import '../widgets/home/storage_card.dart';
import '../widgets/image_viewer.dart';

const _gridGap = 4.0;
const _gridColumns = 3;
const _gridPadding = 16.0;
const _tileAspect = 9 / 16;

String screenshotAgeLabel(AppLocalizations l10n, ScreenshotAge age) =>
    switch (age) {
      ScreenshotAge.lastWeek => l10n.ageLastWeek,
      ScreenshotAge.lastMonth => l10n.ageLastMonth,
      ScreenshotAge.last3Months => l10n.ageLast3Months,
      ScreenshotAge.last6Months => l10n.ageLast6Months,
      ScreenshotAge.olderThan6Months => l10n.ageOlderThan6Months,
    };

class ScreenshotsScreen extends StatefulWidget {
  const ScreenshotsScreen({super.key, required this.scanner});

  final CategoryScanner scanner;

  @override
  State<ScreenshotsScreen> createState() => _ScreenshotsScreenState();
}

class _ScreenshotsScreenState extends State<ScreenshotsScreen> {
  final _mediaService = MediaService();
  final Set<String> _selectedToDelete = {};
  late final Listenable _updates = Listenable.merge([
    widget.scanner.summaries,
    widget.scanner.scanProgress,
  ]);

  bool _isDeleting = false;
  Map<ScreenshotAge, ScreenshotGroup> _groups = {};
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
    _groups = widget.scanner.screenshotGroups();
    _progress = widget.scanner.scanProgress.value;
  }

  void _refresh() {
    if (mounted) setState(_read);
  }

  int _sizeOf(Iterable<String> ids) =>
      ids.fold(0, (sum, id) => sum + widget.scanner.sizeOf(id));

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

  Future<void> _deleteSelected() async {
    if (_selectedToDelete.isEmpty) return;

    final toDelete = _groups.values
        .expand((g) => g.items)
        .where((item) => _selectedToDelete.contains(item.asset.id))
        .toList();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteConfirmDialog(
        title: context.l10n.selectedPrintsTitle(toDelete.length),
        sizeFuture: Future.value(_sizeOf(_selectedToDelete)),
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
        content: Text(context.l10n.deletedPrintsSnack(deleted.length)),
        backgroundColor: AppColors.success,
      ),
    );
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
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    final selectedCount = _selectedToDelete.length;

    if (_isDeleting) {
      body = const _DeletingWidget();
    } else if (!_isScanning && _groups.isEmpty) {
      body = const _EmptyWidget();
    } else {
      body = _ScreenshotsGrid(
        groups: _sortedGroups,
        selectedToDelete: _selectedToDelete,
        sizeOf: _sizeOf,
        onToggleSelection: _toggleSelection,
        onSelectAll: _selectAllInGroup,
        onDeselectAll: _deselectAllInGroup,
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
          context.l10n.categoryScreenshots,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: body,
      bottomNavigationBar: selectedCount > 0 && !_isDeleting
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: _deleteSelected,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.danger,
                    foregroundColor: AppColors.surface,
                    minimumSize: const Size.fromHeight(50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: Text(
                    context.l10n.printsDeleteButton(
                      selectedCount,
                      MediaItem.formatSize(_sizeOf(_selectedToDelete)),
                    ),
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            )
          : null,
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

class _ScreenshotsGrid extends StatelessWidget {
  final List<ScreenshotGroup> groups;
  final Set<String> selectedToDelete;
  final int Function(Iterable<String>) sizeOf;
  final void Function(MediaItem) onToggleSelection;
  final void Function(ScreenshotGroup) onSelectAll;
  final void Function(ScreenshotGroup) onDeselectAll;
  final void Function(List<MediaItem>, int) onOpenViewer;
  final ScanProgress? progress;

  const _ScreenshotsGrid({
    required this.groups,
    required this.selectedToDelete,
    required this.sizeOf,
    required this.onToggleSelection,
    required this.onSelectAll,
    required this.onDeselectAll,
    required this.onOpenViewer,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final cellWidth =
        (width - _gridPadding * 2 - _gridGap * (_gridColumns - 1)) /
        _gridColumns;
    final cellSize = Size(cellWidth, cellWidth / _tileAspect);
    final pixelRatio = MediaQuery.devicePixelRatioOf(context);
    final allIds = [
      for (final group in groups)
        for (final item in group.items) item.asset.id,
    ];

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(_gridPadding, 4, _gridPadding, 12),
          sliver: SliverToBoxAdapter(
            child: _PrintsSummary(count: allIds.length, bytes: sizeOf(allIds)),
          ),
        ),
        for (final group in groups) ...[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              _gridPadding,
              8,
              _gridPadding,
              8,
            ),
            sliver: SliverToBoxAdapter(
              child: _SectionHeader(
                group: group,
                bytes: sizeOf(group.items.map((item) => item.asset.id)),
                allSelected: group.items.every(
                  (item) => selectedToDelete.contains(item.asset.id),
                ),
                onSelectAll: () => onSelectAll(group),
                onDeselectAll: () => onDeselectAll(group),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: _gridPadding),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: _gridColumns,
                mainAxisSpacing: _gridGap,
                crossAxisSpacing: _gridGap,
                childAspectRatio: _tileAspect,
              ),
              itemCount: group.items.length,
              itemBuilder: (context, index) {
                final item = group.items[index];
                prefetchThumbnails(
                  [
                    for (final next in group.items.skip(index + 1).take(6))
                      next.asset,
                  ],
                  cellSize,
                  pixelRatio,
                );
                return PrintTile(
                  item: item,
                  isSelected: selectedToDelete.contains(item.asset.id),
                  onTap: () => onToggleSelection(item),
                  onLongPress: () => onOpenViewer(group.items, index),
                );
              },
            ),
          ),
        ],
        if (progress case final progress?)
          SliverPadding(
            padding: const EdgeInsets.all(_gridPadding),
            sliver: SliverToBoxAdapter(
              child: _ScanningIndicator(progress: progress),
            ),
          ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }
}

class _PrintsSummary extends StatelessWidget {
  final int count;
  final int bytes;

  const _PrintsSummary({required this.count, required this.bytes});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.groupPrintCount(count),
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                ),
              ),
            ),
            Text(
              MediaItem.formatSize(bytes),
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final ScreenshotGroup group;
  final int bytes;
  final bool allSelected;
  final VoidCallback onSelectAll;
  final VoidCallback onDeselectAll;

  const _SectionHeader({
    required this.group,
    required this.bytes,
    required this.allSelected,
    required this.onSelectAll,
    required this.onDeselectAll,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: screenshotAgeLabel(context.l10n, group.age),
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text:
                      '  ${context.l10n.printsSectionMeta(group.items.length, MediaItem.formatSize(bytes))}',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
        TextButton(
          onPressed: allSelected ? onDeselectAll : onSelectAll,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 36),
          ),
          child: Text(
            allSelected
                ? context.l10n.printsUnmarkAll
                : context.l10n.printsMarkAll,
            style: const TextStyle(
              color: AppColors.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class PrintTile extends StatelessWidget {
  final MediaItem item;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const PrintTile({
    super.key,
    required this.item,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: Stack(
          fit: StackFit.expand,
          children: [
            AssetThumbnail(asset: item.asset),
            Positioned(
              right: 6,
              bottom: 6,
              child: isSelected
                  ? const DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(3),
                        child: Icon(
                          Icons.check,
                          size: 16,
                          color: AppColors.surface,
                        ),
                      ),
                    )
                  : Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.textPrimary.withValues(alpha: 0.15),
                        border: Border.all(color: AppColors.surface, width: 2),
                      ),
                    ),
            ),
          ],
        ),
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: ScanProgressLine(progress: progress),
    );
  }
}
