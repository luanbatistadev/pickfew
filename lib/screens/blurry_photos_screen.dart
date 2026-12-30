import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../l10n/l10n_extension.dart';
import '../services/analytics.dart';
import '../services/blur_detection_service.dart';
import '../services/category_scanner.dart';
import '../services/category_summary.dart';
import '../theme/app_colors.dart';
import '../widgets/asset_thumbnail.dart';
import '../widgets/delete_confirm_dialog.dart';
import '../widgets/delete_limit_sheet.dart';
import '../widgets/gradient_progress_indicator.dart';
import '../widgets/home/storage_card.dart';
import '../widgets/image_viewer.dart';
import 'scanner_list_refresh.dart';

String blurLevelLabel(AppLocalizations l10n, BlurLevel level) =>
    switch (level) {
      BlurLevel.heavy => l10n.blurLevelHeavy,
      BlurLevel.medium => l10n.blurLevelMedium,
      BlurLevel.light => l10n.blurLevelLight,
    };

class BlurryPhotosScreen extends StatefulWidget {
  const BlurryPhotosScreen({super.key, required this.scanner});

  final CategoryScanner scanner;

  @override
  State<BlurryPhotosScreen> createState() => _BlurryPhotosScreenState();
}

class _BlurryPhotosScreenState extends State<BlurryPhotosScreen>
    with ScannerListRefresh {

  bool _isDeleting = false;
  List<BlurryPhoto> _blurryPhotos = [];
  final Set<String> _selectedToDelete = {};

  @override
  CategoryScanner get scanner => widget.scanner;

  @override
  CategoryId get category => CategoryId.blurry;

  @override
  void readLists() {
    _blurryPhotos = widget.scanner.blurryPhotos();
  }

  void _toggleSelection(BlurryPhoto photo) {
    final id = photo.item.asset.id;
    setState(() {
      if (!_selectedToDelete.remove(id)) {
        _selectedToDelete.add(id);
      }
    });
  }

  void _selectAll() {
    setState(() {
      _selectedToDelete.addAll(_blurryPhotos.map((p) => p.item.asset.id));
    });
  }

  void _deselectAll() {
    setState(() => _selectedToDelete.clear());
  }

  Future<void> _deleteSelected() async {
    if (_selectedToDelete.isEmpty) return;

    final toDelete = _blurryPhotos
        .where((p) => _selectedToDelete.contains(p.item.asset.id))
        .map((p) => p.item)
        .toList();
    final bytes = toDelete.fold<int>(
      0,
      (sum, i) => sum + widget.scanner.sizeOf(i.asset.id),
    );

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => DeleteConfirmDialog(
        title: context.l10n.selectedPhotosTitle(toDelete.length),
        sizeFuture: Future.value(bytes),
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);

    final deleted = await deleteWithinLimit(context, [
      for (final item in toDelete) item.asset.id,
    ], bytes: bytes, category: DeleteCategory.blurry);
    widget.scanner.forget(deleted);

    if (!mounted) return;

    setState(() {
      readLists();
      _selectedToDelete.removeAll(deleted);
      _isDeleting = false;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.deletedPhotosSnack(deleted.length)),
        backgroundColor: AppColors.success,
      ),
    );
  }

  bool get _allSelected =>
      _blurryPhotos.isNotEmpty &&
      _blurryPhotos.every((p) => _selectedToDelete.contains(p.item.asset.id));

  @override
  Widget build(BuildContext context) {
    final Widget body;

    if (_isDeleting) {
      body = const _DeletingWidget();
    } else if (!isScanning && _blurryPhotos.isEmpty) {
      body = const _EmptyWidget();
    } else {
      body = _BlurryPhotosList(
        photos: _blurryPhotos,
        selectedToDelete: _selectedToDelete,
        onToggleSelection: _toggleSelection,
        onSelectAll: _selectAll,
        onDeselectAll: _deselectAll,
        onOpenViewer: _openViewer,
        allSelected: _allSelected,
        progress: isScanning ? widget.scanner.scanProgress : null,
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
          context.l10n.blurryTitle,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (_blurryPhotos.isNotEmpty &&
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

  void _openViewer(int initialIndex) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ImageViewer(
          items: _blurryPhotos.map((p) => p.item).toList(),
          initialIndex: initialIndex,
          selectedToDelete: _selectedToDelete,
          onToggleSelection: (item) {
            final id = item.asset.id;
            setState(() {
              if (!_selectedToDelete.remove(id)) {
                _selectedToDelete.add(id);
              }
            });
          },
          accentColor: AppColors.primary,
        ),
      ),
    ).then((_) => setState(() {}));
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
          Icon(Icons.blur_off, size: 80, color: AppColors.textSecondary),
          const SizedBox(height: 24),
          Text(
            context.l10n.blurryEmptyTitle,
            style: TextStyle(color: AppColors.textPrimary, fontSize: 18),
          ),
          const SizedBox(height: 8),
          Text(
            context.l10n.blurryEmptySubtitle,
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

class _BlurryPhotosList extends StatelessWidget {
  final List<BlurryPhoto> photos;
  final Set<String> selectedToDelete;
  final void Function(BlurryPhoto) onToggleSelection;
  final VoidCallback onSelectAll;
  final VoidCallback onDeselectAll;
  final void Function(int) onOpenViewer;
  final bool allSelected;
  final ValueListenable<ScanProgress?>? progress;

  const _BlurryPhotosList({
    required this.photos,
    required this.selectedToDelete,
    required this.onToggleSelection,
    required this.onSelectAll,
    required this.onDeselectAll,
    required this.onOpenViewer,
    required this.allSelected,
    required this.progress,
  });

  @override
  Widget build(BuildContext context) {
    final progress = this.progress;
    final isScanning = progress != null;
    return Column(
      children: [
        _BlurryPhotosHeader(
          photoCount: photos.length,
          isScanning: isScanning,
          allSelected: allSelected,
          hasPhotos: photos.isNotEmpty,
          onSelectAll: onSelectAll,
          onDeselectAll: onDeselectAll,
        ),
        if (progress != null) _ScanningIndicator(progress: progress),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final cell = (constraints.maxWidth - 32 - 16) / 3 - 6;
              return GridView.builder(
                padding: const EdgeInsets.all(16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 1,
                ),
                itemCount: photos.length,
                itemBuilder: (context, index) {
                  final photo = photos[index];
                  final isSelected = selectedToDelete.contains(
                    photo.item.asset.id,
                  );
                  if (index % 3 == 0) {
                    prefetchThumbnails(
                      [
                        for (final next in photos.skip(index + 3).take(3))
                          next.item.asset,
                      ],
                      Size.square(cell),
                      MediaQuery.devicePixelRatioOf(context),
                    );
                  }
                  return _BlurryPhotoThumb(
                    photo: photo,
                    isSelected: isSelected,
                    onTap: () => onToggleSelection(photo),
                    onOpenViewer: () => onOpenViewer(index),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _BlurryPhotosHeader extends StatelessWidget {
  final int photoCount;
  final bool isScanning;
  final bool allSelected;
  final bool hasPhotos;
  final VoidCallback onSelectAll;
  final VoidCallback onDeselectAll;

  const _BlurryPhotosHeader({
    required this.photoCount,
    required this.isScanning,
    required this.allSelected,
    required this.hasPhotos,
    required this.onSelectAll,
    required this.onDeselectAll,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.blur_on, color: AppColors.primary, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    context.l10n.blurryCount(photoCount, isScanning ? '+' : ''),
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                context.l10n.blurryHint,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ],
          ),
          if (hasPhotos)
            TextButton(
              onPressed: allSelected ? onDeselectAll : onSelectAll,
              child: Text(
                allSelected ? context.l10n.deselect : context.l10n.select,
                style: const TextStyle(color: AppColors.primary),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScanningIndicator extends StatelessWidget {
  final ValueListenable<ScanProgress?> progress;

  const _ScanningIndicator({required this.progress});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
      ),
      child: LiveScanProgressLine(progress: progress),
    );
  }
}

class _BlurryPhotoThumb extends StatelessWidget {
  final BlurryPhoto photo;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onOpenViewer;

  const _BlurryPhotoThumb({
    required this.photo,
    required this.isSelected,
    required this.onTap,
    required this.onOpenViewer,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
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
              child: AssetThumbnail(asset: photo.item.asset),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 6),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      AppColors.textPrimary.withValues(alpha: 0.8),
                      Colors.transparent,
                    ],
                  ),
                  borderRadius: const BorderRadius.only(
                    bottomLeft: Radius.circular(9),
                    bottomRight: Radius.circular(9),
                  ),
                ),
                child: Text(
                  blurLevelLabel(context.l10n, photo.blurLevel),
                  style: const TextStyle(
                    color: AppColors.surface,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
            Positioned(
              top: 4,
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
                    size: 32,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
