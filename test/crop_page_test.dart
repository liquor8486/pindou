import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:pindou/src/features/crop/crop_page.dart';

void main() {
  testWidgets('crop decode fallback is themed rather than a white blank', (
    tester,
  ) async {
    final source = img.Image(width: 12, height: 12);
    img.fill(source, color: img.ColorRgb8(237, 95, 76));
    final bytes = Uint8List.fromList(img.encodePng(source));
    await tester.pumpWidget(MaterialApp(home: CropPage(imageBytes: bytes)));
    await tester.pump();

    expect(find.byType(Image), findsOneWidget);
    final spinner = find.byType(CircularProgressIndicator);
    if (spinner.evaluate().isNotEmpty) {
      final background = tester.widget<ColoredBox>(
        find.ancestor(of: spinner, matching: find.byType(ColoredBox)).first,
      );
      expect(background.color, isNot(Colors.white));
    }
  });

  testWidgets('range starts at full image and supports free aspect resizing', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final source = img.Image(width: 240, height: 160);
    img.fill(source, color: img.ColorRgb8(47, 139, 91));
    final bytes = Uint8List.fromList(img.encodePng(source));
    Uint8List? croppedBytes;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                croppedBytes = await Navigator.of(context).push<Uint8List>(
                  MaterialPageRoute(
                    builder: (_) => CropPage(imageBytes: bytes),
                  ),
                );
              },
              child: const Text('打开裁剪'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开裁剪'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    expect(find.byType(Slider), findsNothing);
    expect(find.byKey(const Key('crop-handle-tl')), findsOneWidget);
    expect(find.byKey(const Key('crop-handle-br')), findsOneWidget);
    final initial = tester.getRect(find.byKey(const Key('crop-selection')));
    expect(initial.width / initial.height, closeTo(1.5, .02));

    await tester.drag(
      find.byKey(const Key('crop-handle-l')),
      const Offset(70, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final adjusted = tester.getRect(find.byKey(const Key('crop-selection')));
    expect(adjusted.width, lessThan(initial.width));
    expect(adjusted.width / adjusted.height, isNot(closeTo(1.5, .02)));

    await tester.tap(find.text('使用此裁剪'));
    await tester.runAsync(() async {
      for (var attempt = 0; attempt < 500 && croppedBytes == null; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();
    expect(croppedBytes, isNotNull);
    final cropped = img.decodeImage(croppedBytes!)!;
    expect(cropped.width, lessThan(240));
    expect(cropped.height, 160);
    expect(cropped.width, isNot(cropped.height));
  });

  testWidgets('large image defaults to the full original rectangular bounds', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(900, 1500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final source = img.Image(width: 2600, height: 1800);
    img.fill(source, color: img.ColorRgb8(180, 90, 35));
    final bytes = Uint8List.fromList(img.encodePng(source));
    final previewProvider = ResizeImage(
      MemoryImage(bytes),
      width: 2048,
      height: 2048,
      policy: ResizeImagePolicy.fit,
    );
    Uint8List? croppedBytes;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                croppedBytes = await Navigator.of(context).push<Uint8List>(
                  MaterialPageRoute(
                    builder: (_) => CropPage(
                      imageBytes: bytes,
                      imageProvider: previewProvider,
                    ),
                  ),
                );
              },
              child: const Text('打开裁剪'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开裁剪'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();

    final imageWidget = tester.widget<Image>(
      find.byKey(const Key('crop-source-image')),
    );
    final widgetProvider = imageWidget.image as ResizeImage;
    expect(widgetProvider.width, 2048);
    expect(widgetProvider.height, 2048);
    expect(widgetProvider.policy, ResizeImagePolicy.fit);
    expect(widgetProvider.allowUpscaling, isFalse);
    expect((widgetProvider.imageProvider as MemoryImage).bytes, same(bytes));
    await tester.tap(find.text('使用此裁剪'));
    await tester.runAsync(() async {
      for (var attempt = 0; attempt < 500 && croppedBytes == null; attempt++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
    });
    await tester.pump();
    expect(croppedBytes, isNotNull);
    final fullResolutionCrop = img.decodeImage(croppedBytes!)!;
    expect(fullResolutionCrop.width, 2600);
    expect(fullResolutionCrop.height, 1800);
  });
}
