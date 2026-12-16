import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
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

  testWidgets(
    'crop zoom stays bounded and corner drags keep the image visible',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final source = img.Image(width: 240, height: 160);
      img.fill(source, color: img.ColorRgb8(47, 139, 91));
      final bytes = Uint8List.fromList(img.encodePng(source));
      await tester.pumpWidget(MaterialApp(home: CropPage(imageBytes: bytes)));
      await tester.pump();

      expect(find.text('1.0×'), findsOneWidget);
      final viewportCenter = tester.getCenter(
        find.byKey(const Key('crop-viewport')),
      );
      final firstPointer = await tester.startGesture(
        viewportCenter - const Offset(20, 0),
        pointer: 21,
      );
      final secondPointer = await tester.startGesture(
        viewportCenter + const Offset(20, 0),
        pointer: 22,
      );
      await firstPointer.moveBy(const Offset(-180, 0));
      await secondPointer.moveBy(const Offset(180, 0));
      await tester.pump();
      await firstPointer.up();
      await secondPointer.up();
      await tester.pump();
      for (var attempt = 0; attempt < 4; attempt++) {
        final center = tester.getCenter(find.byKey(const Key('crop-viewport')));
        final pointerA = await tester.startGesture(
          center - const Offset(20, 0),
          pointer: 31 + attempt * 2,
        );
        final pointerB = await tester.startGesture(
          center + const Offset(20, 0),
          pointer: 32 + attempt * 2,
        );
        await pointerA.moveBy(const Offset(-180, 0));
        await pointerB.moveBy(const Offset(180, 0));
        await tester.pump();
        await pointerA.up();
        await pointerB.up();
        await tester.pump();
      }
      expect(find.text('5.0×'), findsOneWidget);
      expect(find.byKey(const Key('crop-source-image')), findsOneWidget);

      final zoomSlider = find.byKey(const Key('crop-image-zoom'));
      await tester.ensureVisible(zoomSlider);
      final sliderRect = tester.getRect(zoomSlider);
      await tester.tapAt(Offset(sliderRect.left + 12, sliderRect.center.dy));
      await tester.pump();
      expect(find.text('1.0×'), findsOneWidget);
      final updatedSliderRect = tester.getRect(zoomSlider);
      await tester.tapAt(
        Offset(updatedSliderRect.right - 12, updatedSliderRect.center.dy),
      );
      await tester.pump();
      expect(find.text('5.0×'), findsOneWidget);
      expect(find.byKey(const Key('crop-source-image')), findsOneWidget);

      final maxZoomCenter = tester.getCenter(
        find.byKey(const Key('crop-viewport')),
      );
      final maxPointerA = await tester.startGesture(
        maxZoomCenter - const Offset(80, 0),
        pointer: 51,
      );
      final maxPointerB = await tester.startGesture(
        maxZoomCenter + const Offset(80, 0),
        pointer: 52,
      );
      await maxPointerA.moveBy(const Offset(-200, 0));
      await maxPointerB.moveBy(const Offset(200, 0));
      await tester.pump();
      await maxPointerA.up();
      await maxPointerB.up();
      await tester.pump();
      expect(find.text('5.0×'), findsOneWidget);
      expect(find.byKey(const Key('crop-source-image')), findsOneWidget);

      final viewport = tester.getRect(find.byKey(const Key('crop-viewport')));
      for (final delta in <Offset>[
        const Offset(-350, -260),
        const Offset(350, -260),
        const Offset(350, 260),
        const Offset(-350, 260),
      ]) {
        await tester.dragFrom(
          tester.getCenter(find.byKey(const Key('crop-selection'))),
          delta,
        );
        await tester.pump();
        final crop = tester.getRect(find.byKey(const Key('crop-selection')));
        expect(crop.left, greaterThanOrEqualTo(viewport.left - .1));
        expect(crop.top, greaterThanOrEqualTo(viewport.top - .1));
        expect(crop.right, lessThanOrEqualTo(viewport.right + .1));
        expect(crop.bottom, lessThanOrEqualTo(viewport.bottom + .1));
        expect(find.byKey(const Key('crop-source-image')), findsOneWidget);
      }
    },
  );

  testWidgets(
    'large crop preview is downsampled while crop source stays intact',
    (tester) async {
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
        for (
          var attempt = 0;
          attempt < 500 && croppedBytes == null;
          attempt++
        ) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      });
      await tester.pump();
      expect(croppedBytes, isNotNull);
      final fullResolutionCrop = img.decodeImage(croppedBytes!)!;
      expect(fullResolutionCrop.width, greaterThan(1000));
      expect(fullResolutionCrop.width, fullResolutionCrop.height);
    },
  );
}
