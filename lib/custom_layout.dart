import 'dart:convert';
import 'dart:io';

import 'layout.dart';

final availableKeys = [
  for (int i = 65; i <= 90; i++) String.fromCharCode(i),
  ...'1234567890'.split(''),
  'Fn',
  ...codes.keys,
  ...chords.keys,
  for (int i = 1; i <= 12; i++) 'F$i',
];

typedef KeySlot = (int, int, int);

class KeyLayout {
  KeyLayout(this.name, this.panels)
    : widths = [
        for (final side in panels)
          [
            for (final row in side)
              List<double?>.filled(row.length, null, growable: true),
          ],
      ];
  final String name;
  final List<List<List<String>>> panels;
  final List<List<List<double?>>> widths;
  static const minWidth = .75;
  static const maxWidth = 3.0;
  static const maxRowUnits = 9.0;

  factory KeyLayout.standard(String name) => KeyLayout(name, [
    for (final side in rows) [for (final row in side) row.split(' ')],
  ]);

  KeyLayout copy(String title) {
    final result = KeyLayout(title, [
      for (final panel in panels)
        [
          for (final row in panel) [...row],
        ],
    ]);
    for (final (i, side) in widths.indexed) {
      for (final (r, row) in side.indexed) {
        result.widths[i][r] = [...row];
      }
    }
    return result;
  }

  double limit(int side, int row, int column) {
    final values = widths[side][row];
    double space = maxRowUnits;
    for (final (index, value) in values.indexed) {
      if (index != column) space -= value ?? minWidth;
    }
    return space.clamp(0.0, maxWidth);
  }

  double? widthAt(KeySlot slot) => widths[slot.$1][slot.$2][slot.$3];

  double groupLimit(Set<KeySlot> selection) {
    var maximum = maxWidth;
    for (final (side, row) in selection.map((s) => (s.$1, s.$2)).toSet()) {
      double available = maxRowUnits;
      var count = 0;
      for (final (k, width) in widths[side][row].indexed) {
        if (selection.contains((side, row, k))) {
          count++;
        } else {
          available -= width ?? minWidth;
        }
      }
      final limit = (available * 4 / count).floor() / 4;
      if (limit < maximum) maximum = limit;
    }
    return maximum;
  }

  bool canSwap(KeySlot a, KeySlot b) {
    if (a == b ||
        a.$3 >= panels[a.$1][a.$2].length ||
        b.$3 >= panels[b.$1][b.$2].length) {
      return false;
    }
    if (a.$1 == b.$1 && a.$2 == b.$2) return true;
    return (widthAt(a) ?? minWidth) <= limit(b.$1, b.$2, b.$3) &&
        (widthAt(b) ?? minWidth) <= limit(a.$1, a.$2, a.$3);
  }

  void swap(KeySlot a, KeySlot b) {
    if (!canSwap(a, b)) return;
    void exchange<T>(List<List<List<T>>> values) {
      final first = values[a.$1][a.$2], second = values[b.$1][b.$2];
      final temp = first[a.$3];
      first[a.$3] = second[b.$3];
      second[b.$3] = temp;
    }

    exchange(panels);
    exchange(widths);
  }

  Map<String, Object> toJson() => {
    'version': 2,
    'name': name,
    'panels': panels,
    'widths': widths,
  };

  factory KeyLayout.parse(Object? data) {
    const invalid = FormatException('Invalid Twin Keys layout');
    if (data is! Map || !const {1, 2}.contains(data['version'])) throw invalid;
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
    final layout = KeyLayout(name.trim(), panels);
    if (data['version'] == 1) return layout;
    final widths = data['widths'];
    if (widths is! List || widths.length != 2) throw invalid;
    for (final (i, side) in widths.indexed) {
      if (side is! List || side.length != 5) throw invalid;
      for (final (r, row) in side.indexed) {
        if (row is! List || row.length != panels[i][r].length) throw invalid;
        for (final (k, value) in row.indexed) {
          if (value == null) continue;
          if (value is! num ||
              value < minWidth ||
              value > layout.limit(i, r, k) ||
              value % .25 != 0) {
            throw invalid;
          }
          layout.widths[i][r][k] = value.toDouble();
        }
      }
    }
    return layout;
  }

  static KeyLayout read(File file) {
    if (file.lengthSync() > 65536) throw const FormatException();
    return KeyLayout.parse(jsonDecode(file.readAsStringSync()));
  }

  void write(File file) => file.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(toJson()),
  );
}

List<double> rowWidths(
  int side,
  List<String> row,
  List<String> standard,
  List<double?>? overrides, {
  double? targetUnits,
}) {
  final widths = overrides?.toList() ?? List<double?>.filled(row.length, null);
  final auto = [
    for (int k = 0; k < row.length; k++)
      if (widths[k] == null) k,
  ];
  var remaining =
      (targetUnits ?? (side == 0 ? 7.0 : 9.0)) -
      widths.whereType<double>().fold<double>(0, (a, b) => a + b);
  // Anchor the right edge of the arrow cluster while leaving room for every key.
  if (side == 1 && row.length == standard.length) {
    for (int k = row.length - 1; k >= 0; k--) {
      final key = row[k];
      if (widths[k] != null ||
          key != standard[k] ||
          !const {'←', '↑', '↓', '→', 'Shift', 'Ctrl'}.contains(key)) {
        continue;
      }
      if (remaining - units(key) < (auto.length - 1) * KeyLayout.minWidth) {
        continue;
      }
      widths[k] = units(key);
      remaining -= units(key);
      auto.remove(k);
    }
  }
  // Allocate narrow keys first so the larger ones absorb any minimum-width adjustment.
  auto.sort((a, b) => units(row[a]).compareTo(units(row[b])));
  var weight = auto.fold<double>(0, (sum, k) => sum + units(row[k]));
  for (final k in auto) {
    final share = remaining * units(row[k]) / weight;
    widths[k] = share < KeyLayout.minWidth ? KeyLayout.minWidth : share;
    remaining -= widths[k]!;
    weight -= units(row[k]);
  }
  return widths.cast<double>();
}

double panelWidthUnits(int side, KeyLayout? layout) {
  final standard = [for (final row in rows[side]) row.split(' ')];
  final keys = layout?.panels[side] ?? standard;
  var widest = 0.0;
  for (int r = 0; r < keys.length; r++) {
    final total = rowWidths(
      side,
      keys[r],
      standard[r],
      layout?.widths[side][r],
    ).fold<double>(0, (a, b) => a + b);
    if (total > widest) widest = total;
  }
  return widest < 1 ? 1 : widest;
}

double minPanelWidthUnits(int side, KeyLayout? layout) {
  final standard = [for (final row in rows[side]) row.split(' ')];
  final keys = layout?.panels[side] ?? standard;
  var widest = 0.0;
  for (int r = 0; r < keys.length; r++) {
    final overrides = layout?.widths[side][r];
    var total = 0.0;
    for (int k = 0; k < keys[r].length; k++) {
      final w = overrides != null && k < overrides.length ? overrides[k] : null;
      total += w ?? KeyLayout.minWidth;
    }
    if (total > widest) widest = total;
  }
  return widest < 1 ? 1 : widest;
}
