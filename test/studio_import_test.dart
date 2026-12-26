import 'package:flutter_test/flutter_test.dart';
import 'package:pindou/src/domain/bead_color.dart';
import 'package:pindou/src/domain/chart_import.dart';
import 'package:pindou/src/domain/pattern_exporter.dart';
import 'package:pindou/src/domain/pattern_sheet.dart';
import 'package:pindou/src/services/image_link_import.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'reads a rectangular labelled chart without recolouring its holes or text',
    () async {
      final palette = await BeadPalette.load(),
          a = palette.colors[5],
          b = palette.colors[90];
      final cells = [
        for (int i = 0; i < 35; i++)
          i % 4 == 0
              ? null
              : i % 3 == 0
              ? a
              : b,
      ];
      final original = PatternSheet(
        width: 7,
        height: 5,
        cells: cells,
        palette: [a, b],
      );
      final restored = recognizeChart(
        PatternExporter.render(original),
        palette,
      );
      expect((restored.width, restored.height), (7, 5));
      expect(restored.cells, cells);
    },
  );
  test('extracts public share URLs and relative preview images; rejects a file path', () {
    expect(sharedImageUri('分享 https://example.com/n/1 来看看').path, '/n/1');
    expect(
      sharedPageImage(
        '<meta content="/a.jpg?v=1&amp;a=2" property="og:image">',
        Uri.parse('https://example.com/n/1'),
      ).toString(),
      'https://example.com/a.jpg?v=1&a=2',
    );
    expect(() => sharedImageUri('file:///x'), throwsFormatException);
  });
}
