import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:photo_manager/photo_manager.dart';
import 'package:pickfew/models/media_item.dart';
import 'package:pickfew/widgets/image_viewer.dart';

void main() {
  final bytes = img.encodePng(img.Image(width: 40, height: 80));

  Future<void> pumpPage(
    WidgetTester tester,
    String id,
    Future<Uint8List?> Function() sharp,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FullImagePage(
            item: MediaItem.fromAsset(
              AssetEntity(id: id, typeInt: 1, width: 40, height: 80),
            ),
            loader: (_, _, _, _) async => (bytes: bytes, degraded: true),
            sharpLoader: (_, _, _, _) => sharp(),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('local image fills the width while the sharp one loads', (
    tester,
  ) async {
    final sharp = Completer<Uint8List?>();
    await pumpPage(tester, 'fill-1', () => sharp.future);

    expect(tester.getSize(find.byType(Image)).width, 390);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    sharp.complete(null);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('sharp image replaces the local one', (tester) async {
    final sharpBytes = img.encodePng(img.Image(width: 400, height: 800));
    await pumpPage(tester, 'fill-2', () async => sharpBytes);
    await tester.pump();

    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as MemoryImage).bytes, sharpBytes);
    expect(tester.getSize(find.byType(Image)).width, 390);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
