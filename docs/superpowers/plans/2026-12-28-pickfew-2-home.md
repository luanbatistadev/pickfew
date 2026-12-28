# Pickfew 2: abertura, tema claro, home Bento, fotos nitidas e analise leve

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** O app abre com a animacao C, todas as telas ficam claras e laranja, a home vira o Bento por categorias com o armazenamento real do aparelho, as fotos abrem nitidas e todo texto fica traduzido.

**Architecture:** Tema central em `lib/theme/` (cores, textos, ThemeData claro) usado por todas as telas. Um canal nativo `pickfew/device` le armazenamento do aparelho, tamanho real dos arquivos (sem baixar do iCloud) e o estado de temperatura do iPhone. Um servico de resumo das categorias roda leve em segundo plano, guarda o resultado em SQLite e alimenta a home. Um widget unico de miniatura pede a imagem no tamanho exato da celula.

**Tech Stack:** Flutter (Dart ^3.9), photo_manager 3.8.3, sqflite, shared_preferences, Swift (PhotoKit) e Kotlin (MediaStore, StatFs) para o canal nativo.

**Spec:** `docs/superpowers/specs/2026-12-28-pickfew-design.md`. Escolhas visuais dos donos: abertura C em `rb-swipe-brand/splash/splash-opcoes.html` e home 1 (Bento) em `rb-swipe-brand/home/home-opcoes.html`.

## Global Constraints

- App claro, com cara de app nativo do iOS. Laranja `#FF6A00` (degrade `#FF9A2E` para `#FF5A00`). Sem fonte serifada, sem roxo, sem efeito de vidro. Fonte do sistema.
- Cores so em `AppColors`, estilos de texto so em `AppTextStyles`; nenhuma tela usa `Color(0x...)` direto.
- Nunca baixar foto ou video do iCloud: tamanho e miniatura so do que esta no aparelho.
- Numeros honestos: armazenamento lido do sistema; "Da para liberar" e a soma dos tamanhos reais das categorias, nunca estimada para cima.
- Analise leve: lotes com pausa, para quando o app vai para segundo plano e quando o iPhone avisa temperatura `serious` ou `critical`; resultados guardados e mostrados na hora na proxima abertura.
- Fotos nitidas: miniatura pedida no tamanho da celula vezes `devicePixelRatio`; fundo cinza com fade, nunca a miniatura borrada de 50 px; tela cheia no tamanho da tela, nunca 4000 px.
- Todo texto visivel vem dos ARB (pt template, en, es), acessado por `context.l10n`; o teste de chaves continua passando. Textos curtos, sem travessao, sem emoji, caixa de frase.
- Projeto: sem comentarios no codigo; sem metodos privados que retornam Widget; `ValueNotifier` + `ValueListenableBuilder`; imports em ordem dart, package, relativos; bundle id `com.rb.pickfew`.
- Categorias da home neste plano: Duplicadas, Borradas, Prints, Videos grandes. Gravacoes de tela, Live Photos e Comprimir videos entram no plano 4, junto com as telas delas.

## Review Focus

1. Galeria vazia, permissao negada ou acesso limitado: a home abre sem erro, mostra o armazenamento e as categorias com "Tudo limpo" ou o pedido de permissao. Teste na Task 7.
2. Capa de categoria que so existe no iCloud: mostra o fundo cinza e nunca baixa. Teste na Task 4 (fonte falsa devolve null).
3. App vai para segundo plano no meio da analise: a analise pausa e continua ao voltar, sem perder o que ja fez. Teste na Task 5.
4. Tela estreita (360 pt) e texto grande do sistema: a home nao estoura (overflow). Teste na Task 7.
5. Segunda abertura com 50 mil fotos: a home mostra os numeros guardados antes de qualquer analise nova. Teste na Task 5.

---

### Task 1: Tema claro central

**Files:**
- Create: `lib/theme/app_colors.dart`, `lib/theme/app_text_styles.dart`, `lib/theme/app_theme.dart`
- Modify: `lib/main.dart` (ThemeData escuro nas linhas 84-96, status bar na linha 54)
- Test: `test/theme/app_theme_test.dart`

**Interfaces:**
- Produces: `abstract final class AppColors` com `primary = Color(0xFFFF6A00)`, `primaryLight = Color(0xFFFF9A2E)`, `primaryDark = Color(0xFFFF5A00)`, `primarySoft = Color(0xFFFFF4EC)`, `background = Color(0xFFF2F2F7)`, `surface = Colors.white`, `textPrimary = Color(0xFF1C1C1E)`, `textSecondary = Color(0xFF8E8E93)`, `separator = Color(0xFFE5E5EA)`, `placeholder = Color(0xFFE5E5EA)`, `success = Color(0xFF34C759)`, `danger = Color(0xFFFF3B30)`, `videos = Color(0xFFFFB15E)`, `apps = Color(0xFF5AC8FA)`, `other = Color(0xFFC7C7CC)`; `abstract final class AppTextStyles` com `largeTitle` (28, w800), `title` (17, w700), `body` (15), `caption` (12, textSecondary), `number` (26, w800); `ThemeData buildAppTheme()`.

- [ ] **Step 1: Write the failing test** `buildAppTheme is light and orange`: `expect(theme.brightness, Brightness.light)`, `expect(theme.colorScheme.primary, AppColors.primary)`, `expect(theme.scaffoldBackgroundColor, AppColors.background)`, and that `theme.textTheme.bodyMedium!.fontFamily` is null (fonte do sistema).
- [ ] **Step 2: Run** `flutter test test/theme/app_theme_test.dart`, expect FAIL (arquivo nao existe).
- [ ] **Step 3: Implement** the three files; `main.dart` usa `theme: buildAppTheme()` e `SystemUiOverlayStyle.dark` com fundo transparente.
- [ ] **Step 4: Run** the test, expect PASS; `flutter test` inteiro passa.
- [ ] **Step 5: Commit** `feat: add light orange app theme`.

### Task 2: Abertura animada C

**Files:**
- Modify: `lib/screens/splash_screen.dart` (reescrever), `pubspec.yaml` (`flutter_native_splash`), arquivos gerados do splash nativo
- Test: `test/screens/splash_screen_test.dart`

**Interfaces:**
- Consumes: `AppColors` (Task 1).
- Produces: `SplashScreen({required WidgetBuilder next})`; ao terminar chama `Navigator.pushReplacement` com `next`. `main.dart` passa a home atual (a Task 7 troca pela home nova).

- [ ] **Step 1: Write the failing tests**: (a) `navigates to next after the animation`: pump `SplashScreen(next: (_) => const Text('home'))`, `pump(Duration(milliseconds: 1300))`, `pumpAndSettle`, `expect(find.text('home'), findsOneWidget)`; (b) `skips the animation when animations are disabled`: com `MediaQuery(data: MediaQueryData(disableAnimations: true))`, depois de `pump(Duration(milliseconds: 100))` e `pumpAndSettle` ja mostra `home`; (c) mostra o texto `Pickfew`.
- [ ] **Step 2: Run** and expect FAIL.
- [ ] **Step 3: Implement** the animation from option C, one `AnimationController` of 1100 ms: background white; orange gradient circle (`primaryLight` to `primaryDark`) scales from 0 to cover the screen in 0-500 ms (`Curves.easeInOutCubic`); the three white cards (same geometry as `kept-icon.svg`: back cards opacity .35 and .6, top card rotated 12 degrees) scale from 0 with `Curves.easeOutBack` at 400-750 ms, the top card also rotating from -30 to 12 degrees; wordmark `Pickfew` (w800, white) fades and rises 10 px at 800-1100 ms; then navigate. Call `FlutterNativeSplash.remove()` on the first frame. Native splash: `color: "#FFFFFF"` with no image for iOS and Android, and `android_12: color: "#FFFFFF"` with `icon_background_color: "#FFFFFF"` and no image; run `dart run flutter_native_splash:create`.
- [ ] **Step 4: Run** the tests, expect PASS; full suite passes.
- [ ] **Step 5: Commit** `feat: animated opening with orange bloom` (stage the generated splash files by path; never project.pbxproj changes that are not from the generator).

### Task 3: Canal nativo do aparelho

**Files:**
- Create: `lib/services/device_info_channel.dart`, `ios/Runner/DeviceChannel.swift`, `android/app/src/main/kotlin/com/rb/pickfew/DeviceChannel.kt`
- Modify: `ios/Runner/AppDelegate.swift`, `android/app/src/main/kotlin/com/rb/pickfew/MainActivity.kt`, `ios/Runner.xcodeproj/project.pbxproj` (only the lines that add `DeviceChannel.swift` to the Runner target)
- Test: `test/services/device_info_channel_test.dart`

**Interfaces:**
- Produces: `class DeviceStorage { final int totalBytes; final int freeBytes; int get usedBytes; }`; `enum ThermalLevel { nominal, fair, serious, critical }`; `class DeviceInfoChannel` with `Future<DeviceStorage> storage()`, `Future<Map<String, int>> localFileSizes(List<String> assetIds)` (ids without a local file are absent from the map), `Future<({int photoBytes, int videoBytes})> galleryBytes()` (sum of local primary resources by media type, computed natively off the main thread), `Future<ThermalLevel> thermalLevel()`, `Stream<ThermalLevel> thermalChanges()`. Method channel `pickfew/device`, event channel `pickfew/device/thermal`.

- [ ] **Step 1: Write the failing tests** with `TestDefaultBinaryMessengerBinding` mock handlers: `storage parses total and free` (`{'total': 256000000000, 'free': 58000000000}` gives `usedBytes == 198000000000`); `localFileSizes casts values to int and keeps only returned ids`; `galleryBytes reads photos and videos`; `thermalLevel maps 'serious' to ThermalLevel.serious and unknown strings to nominal`; `storage falls back to zeros on PlatformException`.
- [ ] **Step 2: Run** and expect FAIL.
- [ ] **Step 3: Implement**. iOS: storage from `URLResourceValues` of the home directory (`volumeTotalCapacity`, `volumeAvailableCapacityForImportantUsage`); sizes from `PHAsset.fetchAssets(withLocalIdentifiers:)` then `PHAssetResource.assetResources(for:)`, primary resource (`.photo`, `.video`, `.fullSizePhoto` when edited), size via `value(forKey: "fileSize")`, skip resources whose `locallyAvailable` key is false; thermal from `ProcessInfo.processInfo.thermalState` and `thermalStateDidChangeNotification`. Android: `StatFs(Environment.getDataDirectory())`; sizes from `MediaStore.Files` `SIZE` column for the given ids; thermal from `PowerManager.currentThermalStatus` on API 29+ (`MODERATE` maps to fair, `SEVERE` to serious, `CRITICAL` and above to critical), else nominal.
- [ ] **Step 4: Run** the tests, expect PASS; `flutter build ios --no-codesign` succeeds.
- [ ] **Step 5: Commit** `feat: native device channel for storage file sizes and thermal state`.

### Task 4: Miniatura nitida

**Files:**
- Create: `lib/widgets/asset_thumbnail.dart`
- Modify: `lib/services/photo_source.dart` (reuse the local-only gate)
- Test: `test/widgets/asset_thumbnail_test.dart`

**Interfaces:**
- Produces: `typedef ThumbnailLoader = Future<Uint8List?> Function(AssetEntity asset, int widthPx, int heightPx);` `class AssetThumbnail extends StatefulWidget { AssetThumbnail({required AssetEntity asset, BoxFit fit = BoxFit.cover, ThumbnailLoader? loader}) }`; `class ThumbnailMemoryCache` (LRU, 300 entries, key `id@wxh`) with `static final instance`; `Future<void> prefetchThumbnails(List<AssetEntity>, Size cellSize, double devicePixelRatio)`. The default loader uses `thumbnailDataWithSize` only after `isLocallyAvailable(isOrigin: false)`.

- [ ] **Step 1: Write the failing tests**: `requests cell size times device pixel ratio` (120x120 cell with `devicePixelRatio: 3` calls the loader with 360x360); `shows the grey placeholder while loading and never a smaller image` (only one loader call per size, and a `ColoredBox` with `AppColors.placeholder` before the future completes); `fades the image in` (an `AnimatedOpacity` or `FadeInImage` goes to 1); `keeps the placeholder when the loader returns null`; `second build of the same size hits the cache` (loader called once).
- [ ] **Step 2: Run** and expect FAIL.
- [ ] **Step 3: Implement** with `LayoutBuilder` for the cell size, `MediaQuery.devicePixelRatioOf`, rounding to whole pixels, `Image.memory(gaplessPlayback: true)` with a 150 ms fade.
- [ ] **Step 4: Run**, expect PASS.
- [ ] **Step 5: Commit** `feat: sharp asset thumbnail with exact size and fade`.

### Task 5: Resumo das categorias em segundo plano

**Files:**
- Create: `lib/services/category_summary.dart`, `lib/services/category_scanner.dart`, `lib/services/category_summary_cache.dart`
- Test: `test/services/category_scanner_test.dart`, `test/services/category_summary_cache_test.dart`

**Interfaces:**
- Consumes: `DeviceInfoChannel.localFileSizes`, `thermalChanges` (Task 3); `DuplicateDetectorService.detectDuplicatesStream` (plan 1); `BlurDetectionService`, `ScreenshotDetectorService` (existing).
- Produces: `enum CategoryId { duplicates, blurry, screenshots, largeVideos }`; `class CategorySummary { CategoryId id; int count; int bytes; String? coverAssetId; DateTime updatedAt; }`; `class CategorySummaryCache` (own table `category_summary` in `photo_hashes.db`, memory fallback like `PhotoHashCache`) with `init()`, `initWithDatabase(Database)`, `Map<CategoryId, CategorySummary> all()`, `Future<void> save(CategorySummary)`; `class CategoryScanner` with `ValueNotifier<Map<CategoryId, CategorySummary>> summaries`, `ValueNotifier<bool> isScanning`, `Future<void> start()`, `void pause()`, `void resume()`, `void dispose()`. It observes `AppLifecycleState` (pause on `paused`/`inactive`, resume on `resumed`) and stops the run when thermal is `serious` or `critical`. Large videos = local videos with real size at least 100 MB, sorted by size. Bytes for duplicates = sum of the sizes of each group's suggested deletions; blurry and screenshots = sum of all items; cover = the first item that is not kept or favorite.

- [ ] **Step 1: Write the failing tests** with fake sources: `publishes cached summaries before scanning` (cache pre-filled, `summaries.value` filled right after `start()` returns its first microtask, before any fake source call); `pause stops between batches and resume continues without repeating work` (fake source counts calls); `serious thermal stops the scan and keeps partial results`; `large videos only counts videos of 100 MB or more`; `duplicates bytes counts only suggested deletions`; cache test: `save then all returns the summary and survives a reopen`.
- [ ] **Step 2: Run** and expect FAIL.
- [ ] **Step 3: Implement**. Run categories one after the other, cheapest first (screenshots, large videos, duplicates, blurry), with the same 30 ms pause between batches as the duplicate detector. Keep each category service unchanged except for adding a cancel hook where it lacks one.
- [ ] **Step 4: Run**, expect PASS; full suite passes.
- [ ] **Step 5: Commit** `feat: light background category scan with cached summaries`.

### Task 6: Tela de videos grandes

**Files:**
- Create: `lib/screens/large_videos_screen.dart`
- Test: `test/screens/large_videos_screen_test.dart`

**Interfaces:**
- Consumes: `CategoryScanner` large-video list (expose `Future<List<MediaItem>> largeVideos()` on `CategoryScanner`), `AssetThumbnail` (Task 4), the existing delete call used by `screenshots_screen.dart`.
- Produces: `LargeVideosScreen({required Future<List<MediaItem>> Function() load})`.

- [ ] **Step 1: Write the failing tests**: grid shows each video with duration and size label from the l10n keys; nothing preselected; the bottom button shows `{count} videos, {size}` of the selection and is disabled at zero; empty list shows the `allClean` text.
- [ ] **Step 2: Run**, expect FAIL.
- [ ] **Step 3: Implement** with the same grid and delete flow as the screenshots screen, styled with `AppColors`.
- [ ] **Step 4: Run**, expect PASS.
- [ ] **Step 5: Commit** `feat: large videos category screen`.

### Task 7: Home Bento

**Files:**
- Create: `lib/screens/home_screen.dart`, `lib/widgets/home/storage_card.dart`, `lib/widgets/home/category_tile.dart`, `lib/widgets/home/category_row.dart`, `lib/widgets/home/on_this_day_strip.dart`, `lib/widgets/home/review_card.dart`
- Modify: `lib/main.dart` (`SplashScreen(next: (_) => const HomeScreen())`)
- Test: `test/screens/home_screen_test.dart`

**Interfaces:**
- Consumes: `DeviceInfoChannel.storage` (Task 3), `CategoryScanner` (Task 5), `AssetThumbnail` (Task 4), `MediaService` on-this-day data, existing category screens and `SwipeScreen`.
- Produces: `HomeScreen({DeviceInfoChannel? device, CategoryScanner? scanner})`.

Layout, top to bottom, as in option 1 of `home-opcoes.html`: large title `Pickfew` with an orange `PRO` pill (tap does nothing yet; plan 5 opens the paywall); storage card (`usedBytes` in GB of `totalBytes`, bar with Fotos, Videos and Outros, where Fotos and Videos come from `galleryBytes()` and Outros is the rest of `usedBytes` (iOS gives no per-app figure, so there is no Apps segment), and the orange line "Da para liberar" with the sum of category bytes); first-use tip "Toque numa categoria para liberar espaco" saved with `shared_preferences` key `homeTipSeen`, dismissed by its OK; section "Limpar" with a two-column bento: the category with the most bytes gets the tall tile, the next two get square tiles, the fourth gets the wide tile, each with its cover through `AssetThumbnail`, name and `count · size`; categories with zero items leave the bento and appear in the compact list under "Outras" with "Tudo limpo"; section "Neste dia" with a horizontal strip (year label on each photo), hidden when empty; card "Revisar fotos uma a uma" opening `SwipeScreen`. Pull to refresh restarts the scan.

- [ ] **Step 1: Write the failing tests** with fake device and scanner: `biggest category gets the tall tile`; `empty category shows Tudo limpo in the list and not in the bento`; `free space line sums category bytes`; `tip disappears after OK and stays hidden on rebuild`; `no overflow at 360 pt wide with textScaler 1.3` (`tester.view.physicalSize`, `takeException` is null); `permission denied shows the permission card and the storage card` (the fake scanner reports denied).
- [ ] **Step 2: Run**, expect FAIL.
- [ ] **Step 3: Implement**; delete `gallery_screen.dart` and its widgets only if nothing else imports them (month cards move to the swipe flow in plan 3; keep `SwipeScreen` entry by month reachable from the review card).
- [ ] **Step 4: Run**, expect PASS; full suite passes.
- [ ] **Step 5: Commit** `feat: bento home with device storage and category tiles`.

### Task 8: Telas restantes no tema claro e nitidas

**Files:**
- Modify: `lib/screens/duplicates_screen.dart`, `blurry_photos_screen.dart`, `screenshots_screen.dart`, `swipe_screen.dart`, `lib/widgets/*.dart` (colors), grid cells to `AssetThumbnail`, `lib/widgets/image_viewer.dart` and `media_zoom_page.dart` (screen size times dpr instead of 1200/4000), `lib/widgets/media_card.dart` (drop the 50x50 first load)
- Test: `test/theme/no_hardcoded_colors_test.dart`

- [ ] **Step 1: Write the failing test** `no screen or widget uses raw colors`: read every file under `lib/screens` and `lib/widgets` and assert none matches `RegExp(r'Color\(0x')` nor `0xFF6C5CE7` nor `0xFF0f0f1a`; `lib/theme` is the only allowed place.
- [ ] **Step 2: Run**, expect FAIL with the list of files.
- [ ] **Step 3: Restyle** each screen to light (`AppColors.background`, white cards, orange actions, system font) and switch grids to `AssetThumbnail` with prefetch of the next row.
- [ ] **Step 4: Run** the test and full suite, expect PASS.
- [ ] **Step 5: Commit** per screen group, e.g. `style: light theme for cleanup screens`, `style: light theme for swipe flow`.

### Task 9: Traducao de todas as telas

**Files:**
- Modify: `lib/l10n/app_pt.arb`, `app_en.arb`, `app_es.arb`, every screen and widget with visible text, `lib/models/media_item.dart` (`Sem titulo`, `Data desconhecida` become callers' l10n)
- Test: `test/l10n/no_hardcoded_text_test.dart`

- [ ] **Step 1: Write the failing test** `no visible Portuguese literals left`: scan `lib/screens`, `lib/widgets`, `lib/models` for string literals with Portuguese accents or the words `Apagar`, `Manter`, `fotos`, `Cancelar`, outside `lib/l10n`; expect none.
- [ ] **Step 2: Run**, expect FAIL with the list.
- [ ] **Step 3: Move** every text to the ARB files in pt, en, es; plurals with `=1`/`other`; dates with `DateFormat` and the current locale; `flutter gen-l10n`.
- [ ] **Step 4: Run** both l10n tests and the full suite, expect PASS.
- [ ] **Step 5: Commit** `feat: translate every screen to pt en es`.

### Task 10: Conferencia no iPhone (controlador)

- [ ] Install a release build on the owners' iPhone over Wi-Fi.
- [ ] Check with the owners: the opening matches option C with no orange flash; the home matches option 1; the storage numbers match Settings > General > iPhone Storage within 1 GB; covers are sharp on first show; second opening shows numbers at once; the phone does not heat during the scan; every screen is light; switching the iPhone to English and Spanish shows no Portuguese.
- [ ] Record results in the ledger; failures become fix tasks before merge.
