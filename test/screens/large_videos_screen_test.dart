import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:photo_manager/photo_manager.dart';

import 'package:swipe/l10n/app_localizations.dart';
import 'package:swipe/models/media_item.dart';
import 'package:swipe/screens/large_video_viewer.dart';
import 'package:swipe/screens/large_videos_screen.dart';
import 'package:swipe/services/category_scanner.dart';
import 'package:swipe/services/kept_media_service.dart';
import 'package:swipe/widgets/delete_confirm_dialog.dart';

const _mb = 1024 * 1024;

MediaItem _video(String id, int seconds) => MediaItem.fromAsset(
  AssetEntity(id: id, typeInt: 2, width: 1920, height: 1080, duration: seconds),
);

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('pt'),
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: home,
);

Finder _circleOf(String duration) => find.descendant(
  of: find.ancestor(
    of: find.text(duration),
    matching: find.byType(LargeVideoCell),
  ),
  matching: find.byType(Icon),
);

Finder _circleAt(int index) => find.descendant(
  of: find.byType(LargeVideoCell).at(index),
  matching: find.byType(Icon),
);

Future<void> _pump(
  WidgetTester tester,
  List<MediaItem> items,
  Map<String, int> sizes, {
  Stream<List<SizedMedia>> Function()? load,
  ValueChanged<Set<String>>? onDeleted,
}) async {
  await tester.pumpWidget(
    _app(
      LargeVideosScreen(
        onDeleted: onDeleted,
        load:
            load ??
            () => Stream.value([
              for (final item in items)
                (item: item, bytes: sizes[item.asset.id] ?? 0, cloudBytes: 0),
            ]),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows duration and size and starts with nothing selected', (
    tester,
  ) async {
    await _pump(
      tester,
      [_video('a', 65), _video('b', 3725)],
      {'a': 150 * _mb, 'b': 2048 * _mb},
    );

    expect(find.text('01:05'), findsOneWidget);
    expect(find.text('62:05'), findsOneWidget);
    expect(find.text('150.0 MB'), findsOneWidget);
    expect(find.text('2.0 GB'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle), findsNothing);
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNull);
  });

  testWidgets('selection updates the bottom button label', (tester) async {
    await _pump(
      tester,
      [_video('a', 65), _video('b', 90)],
      {'a': 150 * _mb, 'b': 250 * _mb},
    );

    await tester.tap(_circleOf('01:05'));
    await tester.pump();
    expect(find.text('1 vídeo, 150.0 MB'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNotNull,
    );

    await tester.tap(_circleOf('01:30'));
    await tester.pump();
    expect(find.text('2 vídeos, 400.0 MB'), findsOneWidget);

    await tester.tap(_circleAt(1));
    await tester.pump();
    expect(find.text('1 vídeo, 150.0 MB'), findsOneWidget);
  });

  testWidgets('with nothing selected the button asks to select videos', (
    tester,
  ) async {
    await _pump(
      tester,
      [_video('a', 28), _video('b', 28)],
      {'a': 150 * _mb, 'b': 250 * _mb},
    );

    expect(find.text('Selecione vídeos'), findsOneWidget);
    expect(find.textContaining('0 B'), findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );

    await tester.tap(_circleAt(0));
    await tester.pump();
    await tester.tap(_circleAt(0));
    await tester.pump();

    expect(find.text('Selecione vídeos'), findsOneWidget);
    expect(find.textContaining('vídeo,'), findsNothing);
  });

  testWidgets('duration and size fit the tile at 360 pt and text scale 1.3', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _pump(
      tester,
      [for (var i = 0; i < 3; i++) _video('v$i', 28)],
      {for (var i = 0; i < 3; i++) 'v$i': (137.5 * _mb).round()},
    );

    expect(tester.takeException(), isNull);
    final cell = tester.getRect(find.byType(LargeVideoCell).first);
    for (final text in ['00:28', '137.5 MB']) {
      final label = find.text(text).first;
      expect(
        tester.renderObject<RenderParagraph>(label).didExceedMaxLines,
        isFalse,
      );
      final rect = tester.getRect(label);
      expect(rect.left, greaterThanOrEqualTo(cell.left));
      expect(rect.right, lessThanOrEqualTo(cell.right));
      expect(rect.bottom, lessThanOrEqualTo(cell.bottom));
    }
  });

  testWidgets('empty list shows allClean', (tester) async {
    await _pump(tester, [], {});
    expect(find.text('Tudo limpo por aqui'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('throwing load shows the empty state', (tester) async {
    await _pump(tester, [], {}, load: () => Stream.error(StateError('x')));
    expect(find.text('Tudo limpo por aqui'), findsOneWidget);
  });

  testWidgets('a slow source shows the first videos without waiting the end', (
    tester,
  ) async {
    final source = StreamController<List<SizedMedia>>();
    addTearDown(source.close);
    await tester.pumpWidget(_app(LargeVideosScreen(load: () => source.stream)));
    source.add([(item: _video('a', 65), bytes: 150 * _mb, cloudBytes: 0)]);
    await tester.pump();

    expect(find.text('01:05'), findsOneWidget);
    expect(find.text('Tudo limpo por aqui'), findsNothing);
  });

  testWidgets('size and selection count the iCloud part too', (tester) async {
    await _pump(
      tester,
      [],
      {},
      load: () => Stream.value([
        (item: _video('a', 65), bytes: 50 * _mb, cloudBytes: 100 * _mb),
      ]),
    );

    expect(find.text('150.0 MB'), findsOneWidget);
    await tester.tap(_circleOf('01:05'));
    await tester.pump();
    expect(find.text('1 vídeo, 150.0 MB'), findsOneWidget);
  });

  testWidgets('missing size hides the size badge', (tester) async {
    await _pump(tester, [_video('a', 65)], {});
    expect(find.text('0 B'), findsNothing);
  });

  testWidgets('no overflow at 360 px wide', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _pump(
      tester,
      [for (var i = 0; i < 9; i++) _video('v$i', 3725)],
      {for (var i = 0; i < 9; i++) 'v$i': 2048 * _mb},
    );
    await tester.tap(_circleAt(0));
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('a partial delete drops only the deleted videos', (tester) async {
    const channel = MethodChannel('com.fluttercandies/photo_manager');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => call.method == 'deleteWithIds' ? ['a'] : null,
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    Set<String>? forgotten;
    await _pump(
      tester,
      [_video('a', 65), _video('b', 90)],
      {'a': 150 * _mb, 'b': 250 * _mb},
      onDeleted: (ids) => forgotten = ids,
    );

    await tester.tap(_circleOf('01:05'));
    await tester.tap(_circleOf('01:30'));
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apagar'));
    await tester.pumpAndSettle();

    expect(forgotten, {'a'});
    expect(find.text('01:05'), findsNothing);
    expect(find.text('01:30'), findsOneWidget);
  });

  group('viewer', () {
    const device = MethodChannel('pickfew/device');
    const photos = MethodChannel('com.fluttercandies/photo_manager');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final deviceCalls = <MethodCall>[];
    final deleteCalls = <Object?>[];

    setUp(() {
      KeptMediaService.resetInstance();
      deviceCalls.clear();
      deleteCalls.clear();
      messenger.setMockMethodCallHandler(device, (call) async {
        deviceCalls.add(call);
        if (call.method == 'playableVideo') {
          throw PlatformException(code: 'unavailable');
        }
        return null;
      });
      messenger.setMockMethodCallHandler(photos, (call) async {
        if (call.method != 'deleteWithIds') return null;
        deleteCalls.add(call.arguments);
        return ['a'];
      });
    });

    tearDown(() {
      messenger.setMockMethodCallHandler(device, null);
      messenger.setMockMethodCallHandler(photos, null);
      KeptMediaService.resetInstance();
    });

    Future<void> pumpTwo(
      WidgetTester tester, {
      ValueChanged<Set<String>>? onDeleted,
    }) => _pump(
      tester,
      [_video('a', 65), _video('b', 90)],
      {'a': 150 * _mb, 'b': 250 * _mb},
      onDeleted: onDeleted,
    );

    testWidgets('tapping a tile opens the viewer on that video', (
      tester,
    ) async {
      await pumpTwo(tester);

      await tester.tap(find.text('01:30'));
      await tester.pumpAndSettle();

      expect(find.byType(LargeVideoViewer), findsOneWidget);
      expect(find.text('01:30 · 250.0 MB'), findsOneWidget);
      expect(find.text('Selecione vídeos'), findsNothing);
      final request = deviceCalls.lastWhere((c) => c.method == 'playableVideo');
      expect(request.arguments, {'id': 'b', 'allowNetwork': true});
      expect(find.text('Não deu para carregar o vídeo'), findsOneWidget);
      expect(find.text('Tentar novamente'), findsOneWidget);
    });

    testWidgets('swiping moves to the next video and loads only that one', (
      tester,
    ) async {
      await pumpTwo(tester);
      await tester.tap(find.text('01:05'));
      await tester.pumpAndSettle();

      await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
      await tester.pumpAndSettle();

      expect(find.text('01:30 · 250.0 MB'), findsOneWidget);
      expect(
        [
          for (final call in deviceCalls)
            if (call.method == 'playableVideo') (call.arguments as Map)['id'],
        ],
        ['a', 'b'],
      );
    });

    testWidgets('the circle toggles selection without opening the viewer', (
      tester,
    ) async {
      await pumpTwo(tester);

      await tester.tap(_circleOf('01:05'));
      await tester.pumpAndSettle();

      expect(find.byType(LargeVideoViewer), findsNothing);
      expect(find.byIcon(Icons.check_circle), findsOneWidget);
      expect(find.text('1 vídeo, 150.0 MB'), findsOneWidget);
      final circle = find.ancestor(
        of: _circleOf('01:05'),
        matching: find.byWidgetPredicate(
          (w) => w is SizedBox && w.width == 44 && w.height == 44,
        ),
      );
      expect(tester.getSize(circle), const Size(44, 44));

      await tester.longPress(find.text('01:30'));
      await tester.pumpAndSettle();
      expect(find.byType(LargeVideoViewer), findsNothing);
      expect(find.text('2 vídeos, 400.0 MB'), findsOneWidget);
    });

    testWidgets('Manter keeps the video, drops it and shows the next', (
      tester,
    ) async {
      await pumpTwo(tester);
      await tester.tap(find.text('01:05'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Manter'));
      await tester.pumpAndSettle();

      expect(KeptMediaService().isKept('a'), isTrue);
      expect(find.text('01:30 · 250.0 MB'), findsOneWidget);

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();
      expect(find.byType(LargeVideoViewer), findsNothing);
      expect(find.text('01:05'), findsNothing);
      expect(find.text('01:30'), findsOneWidget);
    });

    testWidgets('Apagar runs the delete flow and advances', (tester) async {
      Set<String>? forgotten;
      await pumpTwo(tester, onDeleted: (ids) => forgotten = ids);
      await tester.tap(find.text('01:05'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Apagar'));
      await tester.pumpAndSettle();
      expect(find.byType(DeleteConfirmDialog), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(DeleteConfirmDialog),
          matching: find.text('Apagar'),
        ),
      );
      await tester.pumpAndSettle();

      expect(deleteCalls, hasLength(1));
      expect(forgotten, {'a'});
      expect(find.byType(LargeVideoViewer), findsOneWidget);
      expect(find.text('01:30 · 250.0 MB'), findsOneWidget);
    });

    testWidgets('the viewer closes when its last video is gone', (
      tester,
    ) async {
      await _pump(tester, [_video('a', 65)], {'a': 150 * _mb});
      await tester.tap(find.text('01:05'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Manter'));
      await tester.pumpAndSettle();

      expect(find.byType(LargeVideoViewer), findsNothing);
      expect(find.text('Tudo limpo por aqui'), findsOneWidget);
    });

    testWidgets('leaving while loading cancels the request', (tester) async {
      final pending = Completer<String?>();
      messenger.setMockMethodCallHandler(device, (call) async {
        deviceCalls.add(call);
        return call.method == 'playableVideo' ? pending.future : null;
      });
      await pumpTwo(tester);
      await tester.tap(find.text('01:05'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      await tester.tap(find.byType(CloseButton));
      await tester.pumpAndSettle();

      final cancel = deviceCalls.where((c) => c.method == 'cancelPlayableVideo');
      expect(cancel.single.arguments, 'a');
      pending.complete(null);
    });
  });
}
