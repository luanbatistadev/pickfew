# Pickfew 1: fundação e duplicadas de verdade. Plano de implementação

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** O app passa a se chamar Pickfew, com o ícone e a abertura novos, ganha tradução com teste de chave faltando, e a tela de duplicadas passa a mostrar só cópias reais, detectadas pelo conteúdo da foto.

**Architecture:** Funções puras de hash (dHash de 64 bits) e agrupamento ficam num arquivo próprio, testadas sem aparelho. Um cache SQLite em arquivo separado guarda o hash por foto e data de modificação, com modo em memória se o banco falhar (mesmo padrão do commit 958bda2). O `DuplicateDetectorService` mantém a interface atual (`detectDuplicatesStream`, `DuplicateGroup`, `DuplicateScanProgress`, `ScanPhase`) para a tela não mudar de contrato.

**Tech Stack:** Flutter (Dart ^3.9), photo_manager ^3.6, image ^4.7, sqflite (+ sqflite_common_ffi nos testes), flutter_localizations + gen-l10n, flutter_launcher_icons, flutter_native_splash.

**Spec:** `docs/superpowers/specs/2026-12-28-pickfew-design.md`

**Plano 1 de 5.** Os próximos: 2 início por categorias + tema claro + análise leve + fotos nítidas; 3 fluxo seguro de apagar + swipe opcional + continuar onde parou; 4 Live Photo e compressão de vídeo; 5 assinatura (RevenueCat) + notificações.

## Global Constraints

- Nome exibido: `Pickfew`. Bundle id e applicationId: `com.rb.pickfew` (o app ainda nao estava publicado com `com.rb.swipe`).
- Laranja da marca: degradê `#FF9A2E` para `#FF5A00`; cor sólida de referência `#FF6A00`.
- Idiomas: `pt` (modelo), `en`, `es`. Todo texto novo vai nos três `.arb`; acesso por `context.l10n.<chave>`.
- Sem comentários no código. Sem métodos privados que retornam Widget. Imports: dart, package, relativos.
- Nunca baixar foto do iCloud para calcular hash: sem miniatura local, pula a foto.
- Duplicada exata = distância de Hamming do dHash `<= 2` e mesma proporção (largura/altura com diferença menor que 1%).
- Commits sem acento, sem `git add -A`, `git commit` como comando separado, sem Co-Authored-By.

## Review Focus

- Galeria com dezenas de milhares de fotos: o agrupamento não pode ser quadrático; esperado terminar em poucos segundos para 50 mil hashes (teste de desempenho na Task 2).
- Banco de hashes corrompido ou disco cheio: o app continua e calcula em memória (teste na Task 3).
- Foto só no iCloud (sem miniatura local): pulada, sem erro e sem download (teste na Task 4 com fonte falsa que devolve null).
- Foto editada depois de ter hash salvo: data de modificação diferente invalida o cache (teste na Task 3).
- Duas fotos parecidas mas não iguais (mesma cena, enquadramento diferente): não podem virar duplicadas (teste na Task 2 com distância 10).

---

### Task 1: Nome, ícone e abertura Pickfew

**Files:**
- Create: `assets/brand/pickfew_icon_1024.png` (cópia de `rb-swipe-brand/kept-icon-1024.png`)
- Create: `assets/brand/pickfew_foreground.png` (só a pilha branca, fundo transparente, 1024 px, pilha ocupando os 66% centrais)
- Create: `assets/brand/pickfew_splash.png` (só a pilha branca, fundo transparente, 512 px)
- Modify: `pubspec.yaml` (seções `flutter_launcher_icons`, `flutter_native_splash`, `description`)
- Modify: `ios/Runner/Info.plist:7-16` (`CFBundleDisplayName` e `CFBundleName` = `Pickfew`)
- Modify: `android/app/src/main/AndroidManifest.xml:18` (`android:label="Pickfew"`)

- [ ] **Step 1: Gerar os PNGs transparentes** a partir de `rb-swipe-brand/kept-icon.svg`, removendo o `<rect>` de fundo. Render com Chrome headless e `--default-background-color=00000000`. Conferir com `sips -g hasAlpha` que os dois têm alfa e que o ícone 1024 não tem.
- [ ] **Step 2: Configurar** `flutter_launcher_icons`: `image_path: assets/brand/pickfew_icon_1024.png`, `adaptive_icon_background: "#FF6A00"`, `adaptive_icon_foreground: assets/brand/pickfew_foreground.png`, `remove_alpha_ios: true`. `flutter_native_splash`: `color: "#FF6A00"`, `image: assets/brand/pickfew_splash.png`, mesmo para `android_12`. `description: "Pickfew - Libere espaco sem perder suas memorias"`.
- [ ] **Step 3: Rodar** `dart run flutter_launcher_icons` e `dart run flutter_native_splash:create`. Esperado: sem erro, `ios/Runner/Assets.xcassets/AppIcon.appiconset` atualizado.
- [ ] **Step 4: Trocar o nome** no Info.plist e no AndroidManifest.
- [ ] **Step 5: Verificar** `flutter analyze` sem erro novo e `flutter test` verde.
- [ ] **Step 6: Commit** só dos arquivos acima e dos gerados pelos dois comandos (listar com `git status` e adicionar um por um). Mensagem: `feat: rebrand app to Pickfew with new icon and splash`.

### Task 2: Hash de imagem e agrupamento de duplicadas

**Files:**
- Create: `lib/services/image_hash.dart`
- Test: `test/services/image_hash_test.dart`
- Delete: `test/services/duplicate_detector_service_test.dart` (testa funções copiadas no próprio teste, não o código do app)

**Interfaces:**
- Produces:
  - `int differenceHash(img.Image image)`: redimensiona para 9x8 em cinza, bit = pixel da esquerda > pixel da direita, 64 bits.
  - `int? differenceHashFromBytes(Uint8List encoded)`: decodifica com `img.decodeImage`; `null` se não decodificar.
  - `int hammingDistance(int a, int b)`
  - `class HashedPhoto { final String id; final int hash; final int width; final int height; }`
  - `List<List<String>> groupDuplicates(List<HashedPhoto> photos, {int maxDistance = 2})`: grupos com 2 ou mais ids.

- [ ] **Step 1: Escrever os testes que falham**

```dart
test('mesma imagem reencodada tem distancia ate 2', () {
  final base = img.Image(width: 64, height: 64);
  img.fillCircle(base, x: 20, y: 30, radius: 15, color: img.ColorRgb8(200, 80, 20));
  final copy = img.decodeJpg(img.encodeJpg(base, quality: 60))!;
  expect(hammingDistance(differenceHash(base), differenceHash(copy)), lessThanOrEqualTo(2));
});

test('imagens diferentes tem distancia maior que 10', () { /* círculo à esquerda vs à direita */ });

test('hammingDistance conta bits', () {
  expect(hammingDistance(0, 0), 0);
  expect(hammingDistance(0, 0xF), 4);
  expect(hammingDistance(-1, 0), 64);
});

test('agrupa iguais, separa parecidas e proporcao diferente', () {
  final groups = groupDuplicates([
    HashedPhoto(id: 'a', hash: 0x0F0F, width: 4000, height: 3000),
    HashedPhoto(id: 'b', hash: 0x0F0E, width: 4000, height: 3000),
    HashedPhoto(id: 'c', hash: 0x0F0F ^ 0x3FF, width: 4000, height: 3000),
    HashedPhoto(id: 'd', hash: 0x0F0F, width: 3000, height: 3000),
  ]);
  expect(groups, [['a', 'b']]);
});

test('50 mil hashes agrupam em menos de 3 segundos', () { /* hashes aleatórios com Random(1), Stopwatch */ });
```

- [ ] **Step 2: Rodar** `flutter test test/services/image_hash_test.dart`. Esperado: FAIL, arquivo não existe.
- [ ] **Step 3: Implementar** em `lib/services/image_hash.dart`. Agrupamento sem comparar todos com todos: dividir os 64 bits em 4 blocos de 16; para distância `<= 3`, duas fotos iguais compartilham pelo menos um bloco idêntico (princípio da casa dos pombos). Indexar cada foto pelos 4 blocos, comparar só dentro do mesmo balde, unir com union-find, filtrar pela proporção. Ordem dos grupos e dos ids: a de entrada.
- [ ] **Step 4: Rodar** de novo. Esperado: PASS.
- [ ] **Step 5: Commit** `feat: add content based photo hash and duplicate grouping`.

### Task 3: Cache de hashes

**Files:**
- Create: `lib/services/photo_hash_cache.dart`
- Test: `test/services/photo_hash_cache_test.dart`

**Interfaces:**
- Produces: `class PhotoHashCache` com
  - `Future<void> init()` (banco `photo_hashes.db`, tabela `photo_hash(asset_id TEXT PRIMARY KEY, modified INTEGER NOT NULL, hash INTEGER NOT NULL)`)
  - `Future<void> initWithDatabase(Database database)` (para testes)
  - `int? hashFor(String assetId, int modifiedMillis)`: só devolve se `modified` bater.
  - `Future<void> saveAll(Map<String, ({int modified, int hash})> entries)` em batch.
  - Se abrir ou gravar falhar: segue em memória, sem lançar erro (igual a `KeptMediaService` depois do 958bda2).

- [ ] **Step 1: Testes que falham** (com `sqflite_common_ffi`, como em `kept_media_service_test.dart`): salva e lê; `hashFor` com `modified` diferente devolve `null`; com banco fechado antes do `initWithDatabase`, `saveAll` não lança e `hashFor` devolve o valor da memória.
- [ ] **Step 2: Rodar** `flutter test test/services/photo_hash_cache_test.dart`. Esperado: FAIL.
- [ ] **Step 3: Implementar.**
- [ ] **Step 4: Rodar.** Esperado: PASS.
- [ ] **Step 5: Commit** `feat: cache photo hashes per asset and modification date`.

### Task 4: Detector de duplicadas pelo conteúdo

**Files:**
- Modify: `lib/services/duplicate_detector_service.dart` (reescrever a parte interna; manter as classes públicas)
- Create: `lib/services/photo_source.dart`
- Test: `test/services/duplicate_detector_service_test.dart` (novo arquivo, mesmo nome do apagado)

**Interfaces:**
- Consumes: `differenceHashFromBytes`, `groupDuplicates`, `HashedPhoto` (Task 2); `PhotoHashCache` (Task 3); `KeptMediaService.isKept`.
- Produces:
  - `abstract class PhotoSource { Future<int> count(); Future<List<AssetEntity>> range(int start, int end); Future<Uint8List?> localThumbnail(AssetEntity asset); }`
  - `class DevicePhotoSource implements PhotoSource` (photo_manager, álbum "todas", só imagens). `localThumbnail` pede 64x64 sem acesso à rede; foto só no iCloud devolve `null`.
  - `DuplicateDetectorService({PhotoSource? source, PhotoHashCache? cache})`
  - `MediaItem chooseKeeper(List<MediaItem> items)`: favorita primeiro, depois mais pixels, depois maior arquivo.
  - `DuplicateGroup.items` com o mantido na posição 0 (o atalho "selecionar todas menos a primeira" da tela passa a marcar só as cópias). `totalSize` real, somando `fileSizeAsync`.
  - Remove `_maxAssetsToScan` e a regra de tamanho+10 segundos.

- [ ] **Step 1: Testes que falham** com `PhotoSource` falso:
  - duas fotos com miniaturas iguais e uma diferente: um grupo com as duas iguais.
  - foto com `localThumbnail` `null`: nunca aparece e o stream termina com `isComplete`.
  - foto marcada como mantida (`isKept`): ignorada.
  - `chooseKeeper`: favorita vence maior resolução; sem favorita, vence mais pixels.
  - segunda varredura usa o cache: `localThumbnail` não é chamado para foto já calculada com o mesmo `modified`.
- [ ] **Step 2: Rodar** `flutter test test/services/duplicate_detector_service_test.dart`. Esperado: FAIL.
- [ ] **Step 3: Implementar.** Lotes de 100 fotos; para as sem cache, buscar miniaturas e calcular os hashes num isolate (`compute`) por lote; salvar no cache; pausa de 30 ms entre lotes. Emitir `ScanPhase.loading` durante a leitura, `ScanPhase.hashing` durante o cálculo, e os grupos (`newGroup`) só depois do agrupamento final.
- [ ] **Step 4: Rodar** todos os testes: `flutter test`. Esperado: PASS.
- [ ] **Step 5: Commit** `fix: detect duplicate photos by content instead of size and time`.

### Task 5: Tradução com teste de chave faltando

**Files:**
- Modify: `pubspec.yaml` (`flutter_localizations: sdk: flutter`, `intl: any`, `flutter: generate: true`)
- Create: `l10n.yaml` (`arb-dir: lib/l10n`, `template-arb-file: app_pt.arb`, `output-localization-file: app_localizations.dart`)
- Create: `lib/l10n/app_pt.arb`, `lib/l10n/app_en.arb`, `lib/l10n/app_es.arb`
- Create: `lib/l10n/l10n_extension.dart` (`extension L10nContext on BuildContext { AppLocalizations get l10n => AppLocalizations.of(this)!; }`)
- Modify: `lib/main.dart` (`localizationsDelegates`, `supportedLocales`, `title: 'Pickfew'`)
- Modify: `lib/screens/duplicates_screen.dart` (todos os textos visíveis passam para `context.l10n`)
- Test: `test/l10n/arb_keys_test.dart`

- [ ] **Step 1: Teste que falha**

```dart
test('todos os idiomas tem as mesmas chaves do pt', () {
  final template = _keys('lib/l10n/app_pt.arb');
  for (final locale in ['en', 'es']) {
    expect(_keys('lib/l10n/app_$locale.arb'), template, reason: 'faltando em $locale');
  }
});
```
`_keys` lê o JSON e devolve as chaves que não começam com `@`, como `Set<String>`.
- [ ] **Step 2: Rodar** `flutter test test/l10n/arb_keys_test.dart`. Esperado: FAIL, arquivos não existem.
- [ ] **Step 3: Criar os `.arb`** com `appTitle` (`Pickfew` nos três) e uma chave por texto da tela de duplicadas (título, fases da varredura, botões, estado vazio, tamanho liberável com placeholder). Rodar `flutter gen-l10n`. Ligar no `main.dart` e trocar os textos da tela.
- [ ] **Step 4: Verificar** `flutter test` e `flutter analyze` sem erro novo.
- [ ] **Step 5: Commit** `feat: add pt en es localization with missing key test`.

### Task 6: Conferência no iPhone

- [ ] **Step 1:** `flutter run --release -d <iPhone>` e abrir Duplicadas numa galeria real. Esperado: grupos só com cópias reais, a primeira foto do grupo não marcada e as outras marcadas pelo atalho, nenhuma foto do iCloud baixada (sem barra de download no Fotos), celular sem esquentar.
- [ ] **Step 2:** Abrir de novo a tela. Esperado: termina bem mais rápido (cache).
- [ ] **Step 3:** Mandar prints aos donos antes de abrir o PR.
