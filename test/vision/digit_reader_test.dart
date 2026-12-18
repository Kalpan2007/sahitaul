// TESTING §4.2 on labelled photos in test/fixtures/displays/
// (`<source>_<value>_<unit>_<number>.jpg`, e.g. real_1.100_kg_03.jpg).
// Each photo should be framed like the camera guide box: the display
// filling most of the picture. Skipped while the folder does not exist.
//
// Targets: real photos ≥ 90% exact, confidently wrong ≤ 2%;
// synthetic photos ≥ 98% exact.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/vision/digit_reader.dart';
import 'package:sahitaul/vision/reader/display_reader.dart';

final _name = RegExp(r'^(real|synth)_([0-9.]+)_(g|kg)_\w+\.(jpe?g|png)$');

Future<GrayImage> _decode(File f) async {
  final codec = await ui.instantiateImageCodec(await f.readAsBytes());
  final frame = await codec.getNextFrame();
  final img = frame.image;
  final data = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  final rgba = data!.buffer.asUint8List();
  final gray = Uint8List(img.width * img.height);
  for (var i = 0; i < gray.length; i++) {
    final r = rgba[i * 4], g = rgba[i * 4 + 1], b = rgba[i * 4 + 2];
    gray[i] = (0.299 * r + 0.587 * g + 0.114 * b).round();
  }
  return GrayImage(img.width, img.height, gray);
}

void main() {
  final dir = Directory('test/fixtures/displays');
  final files = dir.existsSync()
      ? (dir.listSync().whereType<File>().toList()
          ..sort((a, b) => a.path.compareTo(b.path)))
      : <File>[];

  for (final source in ['real', 'synth']) {
    final set = files
        .where((f) => _name.firstMatch(f.uri.pathSegments.last)?[1] == source)
        .toList();
    testWidgets(
      '$source photos meet the TESTING §4.2 targets',
      (tester) async {
        var right = 0, confidentWrong = 0;
        final rows = <String>[];
        await tester.runAsync(() async {
          for (final f in set) {
            final m = _name.firstMatch(f.uri.pathSegments.last)!;
            final kg = m[3] == 'kg';
            final value = double.parse(m[2]!);
            final want = kg ? value * 1000 : value;
            final got = readDisplay(await _decode(f), kgDisplay: kg);
            if (got.grams != null && (got.grams! - want).abs() < 0.05) {
              right++;
            } else {
              if (got.grams != null) confidentWrong++;
              rows.add(
                '${f.uri.pathSegments.last.padRight(28)} want ${m[2]} '
                'read ${got.text ?? '-'} '
                '${got.grams == null ? 'unsure (${got.note})' : 'WRONG'}',
              );
            }
          }
        });
        final n = set.length;
        // ignore: avoid_print
        print(
          '$source: $right/$n exact '
          '(${(100 * right / n).toStringAsFixed(1)}%), '
          '$confidentWrong confidently wrong',
        );
        for (final r in rows) {
          // ignore: avoid_print
          print('  $r');
        }
        expect(right / n, greaterThanOrEqualTo(source == 'real' ? 0.9 : 0.98));
        expect(confidentWrong / n, lessThanOrEqualTo(0.02));
      },
      // No $source photos in test/fixtures/displays yet (TESTING §4.1).
      skip: set.isEmpty,
    );
  }
}
