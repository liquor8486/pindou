import 'dart:convert';

import 'package:flutter/services.dart';

class BeadColor {
  const BeadColor({
    required this.code,
    required this.series,
    required this.hex,
    required this.red,
    required this.green,
    required this.blue,
  });

  final String code;
  final String series;
  final String hex;
  final int red;
  final int green;
  final int blue;

  Color get color => Color.fromARGB(255, red, green, blue);

  factory BeadColor.fromJson(Map<String, dynamic> json) {
    final rgb = (json['rgb'] as List<dynamic>).cast<int>();
    return BeadColor(
      code: json['code'] as String,
      series: json['series'] as String,
      hex: json['hex'] as String,
      red: rgb[0],
      green: rgb[1],
      blue: rgb[2],
    );
  }
}

class BeadPalette {
  BeadPalette(this.colors);

  final List<BeadColor> colors;

  static Future<BeadPalette> load() async {
    final source = await rootBundle.loadString('assets/data/mard-221.json');
    final json = jsonDecode(source) as Map<String, dynamic>;
    final colors = (json['colors'] as List<dynamic>)
        .map((item) => BeadColor.fromJson(item as Map<String, dynamic>))
        .toList(growable: false);
    if (colors.length != 221) {
      throw const FormatException('MARD 色卡应包含 221 种颜色');
    }
    return BeadPalette(colors);
  }
}
