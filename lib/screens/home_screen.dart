import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/l10n_extension.dart';
import '../services/analytics.dart';
import '../services/category_scanner.dart';
import '../services/category_summary.dart';
import '../services/device_info_channel.dart';
import '../services/media_service.dart';
import '../store/pro_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_layout.dart';
import '../theme/app_text_styles.dart';
import '../widgets/home/category_row.dart';
import '../widgets/home/category_tile.dart';
import '../widgets/home/home_tip.dart';
import '../widgets/home/on_this_day_strip.dart';
import '../widgets/home/permission_card.dart';
import '../widgets/home/review_card.dart';
import '../widgets/home/section_title.dart';
import '../widgets/home/storage_card.dart';
import 'blurry_photos_screen.dart';
import 'duplicates_screen.dart';
import 'large_videos_screen.dart';
import 'on_this_day_viewer.dart';
import 'paywall_screen.dart';
import 'screenshots_screen.dart';
import 'swipe_screen.dart';

const homeTipSeenKey = 'homeTipSeen';

enum PhotoAccess { granted, notAsked, denied }

Future<PermissionState> _currentPermission() => PhotoManager.getPermissionState(
  requestOption: const PermissionRequestOption(),
);

Future<List<AssetEntity>> _onThisDay() => MediaService().loadOnThisDay();

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.device,
    this.scanner,
    this.permissionState = _currentPermission,
    this.onThisDay = _onThisDay,
  });

  final DeviceInfoChannel? device;
  final CategoryScanner? scanner;
  final Future<PermissionState> Function() permissionState;
  final Future<List<AssetEntity>> Function() onThisDay;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  late final DeviceInfoChannel _device = widget.device ?? DeviceInfoChannel();
  late final CategoryScanner _scanner =
      widget.scanner ?? CategoryScanner(device: _device);

  final _storage = ValueNotifier<DeviceStorage?>(null);
  final _gallery = ValueNotifier<({int photoBytes, int videoBytes})>((
    photoBytes: 0,
    videoBytes: 0,
  ));
  final _access = ValueNotifier<PhotoAccess?>(null);
  var _requesting = false;
  var _asked = false;
  final _showTip = ValueNotifier(false);
  final _onThisDayAssets = ValueNotifier<List<AssetEntity>>(const []);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ProStore().scanner = _scanner;
    _loadTip();
    _loadStorage();
    _checkPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (ProStore().scanner == _scanner) ProStore().scanner = null;
    if (widget.scanner == null) _scanner.dispose();
    _storage.dispose();
    _gallery.dispose();
    _access.dispose();
    _showTip.dispose();
    _onThisDayAssets.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_access.value != PhotoAccess.granted ||
        _scanner.permissionDenied.value) {
      _checkPermission();
    }
  }

  Future<void> _loadTip() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) _showTip.value = !(prefs.getBool(homeTipSeenKey) ?? false);
  }

  Future<void> _dismissTip() async {
    _showTip.value = false;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(homeTipSeenKey, true);
  }

  Future<void> _loadStorage() async {
    var storage = const DeviceStorage(totalBytes: 0, freeBytes: 0);
    try {
      storage = await _device.storage();
    } catch (e) {
      debugPrint('Storage failed: $e');
    }
    if (mounted) _storage.value = storage;
  }

  Future<void> _loadGallery() async {
    try {
      final gallery = await _device.galleryBytes();
      if (mounted) _gallery.value = gallery;
    } catch (e) {
      debugPrint('Gallery bytes failed: $e');
    }
  }

  Future<void> _loadOnThisDay() async {
    final assets = await widget.onThisDay();
    if (mounted) _onThisDayAssets.value = assets;
  }

  Future<void> _checkPermission() async {
    PermissionState state;
    try {
      state = await widget.permissionState();
    } catch (_) {
      state = PermissionState.notDetermined;
    }
    if (!mounted || _requesting) return;
    final neverAsked =
        state == PermissionState.notDetermined ||
        (defaultTargetPlatform == TargetPlatform.android &&
            !state.hasAccess &&
            !_asked);
    if (neverAsked) {
      _access.value = PhotoAccess.notAsked;
      await _requestOnce();
      return;
    }
    if (!state.hasAccess) {
      _access.value = PhotoAccess.denied;
      return;
    }
    if (_access.value != PhotoAccess.granted) _onGranted();
  }

  Future<void> _requestOnce() async {
    if (_requesting) return;
    _requesting = true;
    _asked = true;
    try {
      await _onPermissionTap(false);
    } finally {
      _requesting = false;
    }
  }

  void _onGranted() {
    _access.value = PhotoAccess.granted;
    _loadGallery();
    _loadOnThisDay();
    unawaited(_scanner.start());
  }

  Future<void> _onPermissionTap(bool denied) async {
    if (denied) {
      PhotoManager.openSetting();
      return;
    }
    final granted = await _scanner.requestAccess();
    if (!mounted) return;
    if (!granted) {
      _access.value = PhotoAccess.denied;
      return;
    }
    _onGranted();
  }

  Future<void> _open(CategoryId id) async {
    final screen = switch (id) {
      CategoryId.duplicates => DuplicatesScreen(scanner: _scanner),
      CategoryId.blurry => BlurryPhotosScreen(scanner: _scanner),
      CategoryId.screenshots => ScreenshotsScreen(scanner: _scanner),
      CategoryId.largeVideos => LargeVideosScreen(
        load: _scanner.largeVideos,
        onDeleted: _scanner.forget,
      ),
    };
    final playsVideo = id == CategoryId.largeVideos;
    if (playsVideo) _scanner.hold();
    await _push(screen);
    if (playsVideo) _scanner.release();
    if (mounted) unawaited(_scanner.rescan(id));
  }

  Future<void> _openOnThisDay(List<AssetEntity> assets) async {
    _scanner.hold();
    await _push(
      OnThisDayViewer(
        assets: assets,
        onDeleted: _scanner.forget,
        onRemoved: (id) => _onThisDayAssets.value = [
          for (final asset in _onThisDayAssets.value)
            if (asset.id != id) asset,
        ],
      ),
    );
    _scanner.release();
  }

  Future<void> _push(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) await _loadStorage();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: DefaultTextStyle.merge(
        style: const TextStyle(letterSpacing: -0.2, height: 1.2),
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: Listenable.merge([
              _scanner.summaries,
              _scanner.freeableBytes,
              _scanner.freeableCloudBytes,
              _scanner.freeableKnown,
              _scanner.scanProgress,
              _scanner.permissionDenied,
              _storage,
              _gallery,
              _access,
              _showTip,
              _onThisDayAssets,
              ProStore().isPro,
            ]),
            builder: (context, _) {
              final denied =
                  _access.value == PhotoAccess.denied ||
                  _scanner.permissionDenied.value;
              final granted = _access.value == PhotoAccess.granted && !denied;
              final summaries = granted
                  ? _scanner.summaries.value
                  : const <CategoryId, CategorySummary>{};
              final found = summaries.values.where((s) => s.count > 0).toList()
                ..sort((a, b) => b.totalBytes.compareTo(a.totalBytes));
              final bentoIds = [
                for (final summary in found) summary.id,
                if (granted)
                  for (final id in CategoryId.values)
                    if (!summaries.containsKey(id)) id,
              ];
              final cleanIds = [
                for (final summary in summaries.values)
                  if (summary.count == 0) summary.id,
              ];
              final freeable = granted ? _scanner.freeableBytes.value : 0;
              final freeableCloud = granted
                  ? _scanner.freeableCloudBytes.value
                  : 0;
              final storage = _storage.value;
              final onThisDay = _onThisDayAssets.value;

              final inset = AppLayout.sideInset(context, 14);
              return ListView(
                padding: EdgeInsets.fromLTRB(inset, 0, inset, 30),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(2, 6, 2, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.l10n.appTitle,
                            style: AppTextStyles.largeTitle.copyWith(
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        GestureDetector(
                          key: const Key('home-pro-pill'),
                          behavior: HitTestBehavior.opaque,
                          onTap: ProStore().isPro.value
                              ? null
                              : () => showPaywall(
                                  context,
                                  source: PaywallSource.home,
                                ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: AppColors.primary,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (ProStore().isPro.value)
                                      const Padding(
                                        padding: EdgeInsets.only(right: 3),
                                        child: Icon(
                                          Icons.check_circle,
                                          size: 14,
                                          color: AppColors.surface,
                                        ),
                                      ),
                                    Text(
                                      context.l10n.homePro,
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.surface,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (storage != null)
                    StorageCard(
                      storage: storage,
                      photoBytes: _gallery.value.photoBytes,
                      videoBytes: _gallery.value.videoBytes,
                      freeableBytes: freeable,
                      freeableCloudBytes: freeableCloud,
                      freeableKnown: _scanner.freeableKnown.value,
                      scanProgress: granted
                          ? _scanner.scanProgress.value
                          : null,
                    ),
                  if (_showTip.value)
                    Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 2),
                      child: HomeTip(onDismiss: _dismissTip),
                    ),
                  if (denied)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: PermissionCard(
                        denied: denied,
                        onTap: () => _onPermissionTap(denied),
                      ),
                    ),
                  if (bentoIds.isNotEmpty) ...[
                    SectionTitle(context.l10n.homeSectionClean),
                    CategoryBento(
                      ids: bentoIds,
                      summaries: summaries,
                      onOpen: _open,
                    ),
                  ],
                  if (cleanIds.isNotEmpty) ...[
                    SectionTitle(context.l10n.homeSectionOthers),
                    CleanCategoryList(ids: cleanIds),
                  ],
                  if (onThisDay.isNotEmpty) ...[
                    SectionTitle(context.l10n.homeSectionOnThisDay),
                    OnThisDayStrip(assets: onThisDay, onOpen: _openOnThisDay),
                  ],
                  if (granted) ...[
                    SectionTitle(context.l10n.homeSectionReview),
                    ReviewCard(onTap: () => _push(const SwipeScreen())),
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
