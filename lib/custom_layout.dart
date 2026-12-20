import 'dart:convert';
import 'dart:io';

import 'layout.dart';

final availableKeys = [
  for (int i = 65; i <= 90; i++) String.fromCharCode(i),
  ...'1234567890'.split(''),
  'Fn',
  ...codes.keys,
  for (int i = 1; i <= 12; i++) 'F$i',
];

class KeyLayout {
  KeyLayout(this.name, this.panels);
  final String name;
  final List<List<List<String>>> panels;

  factory KeyLayout.standard(String name, bool uniform) => KeyLayout(name, [
    for (final side in [0, 1])
      [for (final row in panelRows(side, uniform)) row.split(' ')],
  ]);

  KeyLayout copy(String title) => KeyLayout(title, [
    for (final panel in panels)
      [
        for (final row in panel) [...row],
      ],
  ]);

  Map<String, Object> toJson() => {
    'version': 1,
    'name': name,
    'panels': panels,
  };

  factory KeyLayout.parse(Object? data) {
    const invalid = FormatException('Invalid Twin Keys layout');
    if (data is! Map || data['version'] != 1) throw invalid;
    final name = data['name'];
    final sides = data['panels'];
    if (name is! String ||
        name.trim().isEmpty ||
        name.length > 40 ||
        name.contains(
          RegExp(
            r'[\x00-\x1f\x7f-\x9f\u061c\u200e\u200f\u2028-\u202e\u2066-\u2069]',
          ),
        ) ||
        sides is! List ||
        sides.length != 2) {
      throw invalid;
    }
    final panels = <List<List<String>>>[];
    for (final side in sides) {
      if (side is! List || side.length != 5) throw invalid;
      final rows = <List<String>>[];
      for (final row in side) {
        if (row is! List ||
            row.isEmpty ||
            row.length > (panels.isEmpty ? 7 : 9) ||
            !row.every(availableKeys.contains)) {
          throw invalid;
        }
        rows.add(List<String>.from(row));
      }
      panels.add(rows);
    }
    return KeyLayout(name.trim(), panels);
  }

  static KeyLayout read(File file) {
    if (file.lengthSync() > 65536) throw const FormatException();
    return KeyLayout.parse(jsonDecode(file.readAsStringSync()));
  }

  void write(File file) => file.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(toJson()),
  );
}
