import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../l10n/l10n_extension.dart';
import '../models/media_item.dart';
import '../theme/app_colors.dart';
import 'asset_thumbnail.dart';
import 'gradient_progress_indicator.dart';
import 'media_card.dart';

class ImageViewer extends StatefulWidget {
  final List<MediaItem> items;
  final int initialIndex;
  final Set<String> selectedToDelete;
  final void Function(MediaItem) onToggleSelection;
  final Color accentColor;

  const ImageViewer({
    super.key,
    required this.items,
    required this.initialIndex,
    required this.selectedToDelete,
    required this.onToggleSelection,
    this.accentColor = AppColors.primary,
  });

  @override
  State<ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<ImageViewer> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _handleToggleSelection() {
    widget.onToggleSelection(widget.items[_currentIndex]);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final currentItem = widget.items[_currentIndex];
    final isSelected = widget.selectedToDelete.contains(currentItem.asset.id);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          context.l10n.positionOfTotal(_currentIndex + 1, widget.items.length),
          style: const TextStyle(color: AppColors.textPrimary),
        ),
        actions: [
          IconButton(
            icon: Icon(
              isSelected ? Icons.check_circle : Icons.circle_outlined,
              color: isSelected ? AppColors.danger : AppColors.textPrimary,
            ),
            onPressed: _handleToggleSelection,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              itemCount: widget.items.length,
              onPageChanged: (index) => setState(() => _currentIndex = index),
              itemBuilder: (context, index) {
                return FullImagePage(
                  item: widget.items[index],
                  accentColor: widget.accentColor,
                );
              },
            ),
          ),
          ViewerBottomBar(
            itemCount: widget.items.length,
            currentIndex: _currentIndex,
            isSelected: isSelected,
            accentColor: widget.accentColor,
            onToggleSelection: _handleToggleSelection,
          ),
        ],
      ),
    );
  }
}

class ViewerBottomBar extends StatelessWidget {
  final int itemCount;
  final int currentIndex;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onToggleSelection;

  const ViewerBottomBar({
    super.key,
    required this.itemCount,
    required this.currentIndex,
    required this.isSelected,
    required this.accentColor,
    required this.onToggleSelection,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                itemCount,
                (index) => Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: index == currentIndex
                        ? accentColor
                        : AppColors.separator,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: isSelected ? null : onToggleSelection,
                    icon: Icon(
                      isSelected ? Icons.check : Icons.delete_outline,
                      color: isSelected ? AppColors.success : AppColors.danger,
                    ),
                    label: Text(
                      isSelected ? context.l10n.markedToDelete : context.l10n.markToDelete,
                      style: TextStyle(
                        color: isSelected
                            ? AppColors.success
                            : AppColors.danger,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: isSelected
                            ? AppColors.success
                            : AppColors.danger,
                      ),
                      disabledForegroundColor: AppColors.success,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                if (isSelected) ...[
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: onToggleSelection,
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AppColors.textSecondary),
                      padding: const EdgeInsets.symmetric(
                        vertical: 12,
                        horizontal: 16,
                      ),
                    ),
                    child: Text(
                      context.l10n.deselect,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class FullImagePage extends StatefulWidget {
  final MediaItem item;
  final Color accentColor;
  final ThumbnailLoader loader;
  final SharpThumbnailLoader sharpLoader;

  const FullImagePage({
    super.key,
    required this.item,
    this.accentColor = AppColors.primary,
    this.loader = localThumbnailLoader,
    this.sharpLoader = sharpThumbnailLoader,
  });

  @override
  State<FullImagePage> createState() => _FullImagePageState();
}

class _FullImagePageState extends State<FullImagePage> {
  final _cancel = Completer<void>();
  Uint8List? _imageData;
  bool _loading = true;
  bool _sharpening = false;
  bool _started = false;

  @override
  void dispose() {
    if (!_cancel.isCompleted) _cancel.complete();
    super.dispose();
  }

  Future<void> _loadImage(Size box) async {
    try {
      final data = await loadCardThumbnail(
        context,
        widget.item.asset,
        box,
        loader: widget.loader,
      ).timeout(const Duration(seconds: 10), onTimeout: () => null);
      if (!mounted) return;
      setState(() {
        _imageData = data;
        _loading = false;
        _sharpening = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _sharpening = true;
      });
    }
    await _loadSharp(box);
  }

  Future<void> _loadSharp(Size box) async {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final data = await ThumbnailMemoryCache.instance.loadSharp(
      widget.item.asset,
      (box.width * dpr).round(),
      (box.height * dpr).round(),
      widget.sharpLoader,
      _cancel.future,
    );
    if (!mounted || _cancel.isCompleted) return;
    setState(() {
      if (data != null) _imageData = data;
      _sharpening = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (!_started && constraints.biggest.isFinite) {
          _started = true;
          final box = constraints.biggest;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _loadImage(box);
          });
        }
        if (_loading) {
          return const Center(child: GradientProgressIndicator());
        }

        final data = _imageData;
        if (data == null && !_sharpening) {
          return const Center(
            child: Icon(
              Icons.broken_image,
              size: 64,
              color: AppColors.separator,
            ),
          );
        }

        return Stack(
          fit: StackFit.expand,
          children: [
            if (data != null)
              InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: SizedBox.expand(
                  child: Image.memory(
                    data,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            if (_sharpening)
              const Positioned(
                top: 12,
                right: 12,
                child: SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
