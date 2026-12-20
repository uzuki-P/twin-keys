import 'dart:convert';
import 'dart:io';
import 'dart:ui';

enum Appearance { auto, light, dark }

class Options {
  Appearance appearance = Appearance.auto;
  bool popups = true;
  double strength = 35, volume = 100;
  double opacity = 100, padding = 2, unit = 54, delay = 420, interval = 65;
  bool uniform = false, sound = false, vibration = false;
  int shortcut = 75;
  final positions = [const Offset(0, 1), const Offset(1, 1)];

  static File? get file {
    final dir = Platform.environment['LOCALAPPDATA'];
    return dir == null ? null : File('$dir/TwinKeys/settings.json');
  }

  static Options load([String? snapshot]) {
    final o = Options();
    try {
      final m = jsonDecode(snapshot ?? file?.readAsStringSync() ?? '{}') as Map;
      double read(String name, double fallback, double min, double max) =>
          (m[name] as num? ?? fallback).clamp(min, max).toDouble();
      o.volume = read('volume', 100, 0, 100);
      o.strength = read('strength', 35, 1, 100);
      o.popups = m['popups'] != false;
      o.appearance = Appearance.values.firstWhere(
        (a) => a.name == m['theme'],
        orElse: () => Appearance.auto,
      );
      o.opacity = read('opacity', 100, 0, 100);
      o.padding = read('padding', 2, 0, 8);
      o.unit = read('unit', 54, 34, 90);
      o.delay = read('delay', 420, 150, 1000);
      o.interval = read('interval', 65, 25, 300);
      o.shortcut = read('shortcut', 75, 0, 90).round();
      if (o.shortcut < 65) o.shortcut = 0;
      o.uniform = m['uniform'] == true;
      o.sound = m['sound'] == true;
      o.vibration = m['vibration'] == true;
      for (int i = 0; i < 2; i++) {
        o.positions[i] = Offset(
          read('x$i', i.toDouble(), 0, 1),
          read('y$i', 1, 0, 1),
        );
      }
    } catch (_) {
      return Options();
    }
    return o;
  }

  void save() {
    final target = file;
    if (target == null) return;
    target.parent.createSync(recursive: true);
    target.writeAsStringSync(snapshot());
  }

  String snapshot() => jsonEncode({
    'volume': volume,
    'strength': strength,
    'popups': popups,
    'theme': appearance.name,
    'opacity': opacity,
    'padding': padding,
    'unit': unit,
    'delay': delay,
    'interval': interval,
    'uniform': uniform,
    'sound': sound,
    'vibration': vibration,
    'shortcut': shortcut,
    for (int i = 0; i < 2; i++) ...{
      'x$i': positions[i].dx,
      'y$i': positions[i].dy,
    },
  });
}
