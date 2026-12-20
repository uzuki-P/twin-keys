import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'custom_layout.dart';

enum Appearance { auto, light, dark }

enum KeyboardTheme { flat, neon, pastel, retro, monochrome, gaming }

enum SoundProfile {
  classic('Classic', 'Crisp minimal tap'),
  holyPanda('Holy Panda', 'Deep tactile thock'),
  inkBlack('Ink Black', 'Deep muted bassy linear'),
  alpaca('Alpaca', 'Silky marbly linear'),
  nkCream('NK Cream', 'Smooth POM creamy thock'),
  topre('Topre', 'Cushioned electro-capacitive thock'),
  reaper('Leobog Reaper', 'Deep modern marbly thock'),
  creamy('Creamy', 'Warm modded creamy board'),
  creamTravel('Cream Travel', 'Rounded warm creamy press'),
  oreo('Oreo', 'Punchy mid-low thock'),
  pop('Pop', 'Poppy tactile snap'),
  soft('Soft', 'Light dampened PBT linear');

  const SoundProfile(this.label, this.characteristic);
  final String label;
  final String characteristic;
}

enum HotkeyModifier {
  ctrl('Ctrl', 2),
  alt('Alt', 1),
  shift('Shift', 4),
  win('Win', 8);

  const HotkeyModifier(this.label, this.flag);
  final String label;
  final int flag;
}

class Options {
  Set<HotkeyModifier> hotkeyModifiers = const {
    HotkeyModifier.ctrl,
    HotkeyModifier.alt,
    HotkeyModifier.shift,
  };
  String get shortcutLabel => shortcut == 0
      ? 'Off'
      : [
          for (final m in HotkeyModifier.values)
            if (hotkeyModifiers.contains(m)) m.label,
          String.fromCharCode(shortcut),
        ].join(' + ');

  Appearance appearance = Appearance.auto;
  KeyboardTheme keyboardTheme = KeyboardTheme.flat;
  bool rawModifiers = false;
  bool popups = true;
  double strength = 35, volume = 100;
  double opacity = 100, padding = 2, unit = 54, delay = 420, interval = 65;
  double keyWidth = 0.0;
  final maxPanelWidths = [0.0, 0.0];
  bool keepAudioActive = false;
  bool sound = false, vibration = false;
  SoundProfile soundProfile = SoundProfile.classic;
  final layouts = <KeyLayout>[];
  int selectedLayout = -1;
  KeyLayout? get layout => selectedLayout < 0 ? null : layouts[selectedLayout];

  int shortcut = 75;
  final positions = [const Offset(0, 1), const Offset(1, 1)];

  String uniqueName(String base) {
    var name = base;
    var index = 2;
    while (layouts.any((layout) => layout.name == name)) {
      name = '${base.substring(0, base.length.clamp(0, 30))} ${index++}';
    }
    return name;
  }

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
      o.rawModifiers = m['rawModifiers'] == true || m['modifierMode'] == 'hold';
      o.popups = m['popups'] != false;
      o.appearance = Appearance.values.firstWhere(
        (a) => a.name == m['theme'],
        orElse: () => Appearance.auto,
      );
      o.keyboardTheme = KeyboardTheme.values.firstWhere(
        (theme) => theme.name == m['keyboardTheme'],
        orElse: () => KeyboardTheme.flat,
      );
      o.opacity = read('opacity', 100, 0, 100);
      o.padding = read('padding', 2, 0, 8);
      o.unit = read('unit', 54, 34, 90);
      o.keyWidth = read('keyWidth', 0, 0, 90);
      if (o.keyWidth > 0 && o.keyWidth < 30) o.keyWidth = 30;
      o.delay = read('delay', 420, 150, 1000);
      o.interval = read('interval', 65, 25, 300);
      final sharedWidth = m.containsKey('maxWidth')
          ? read('maxWidth', 0, 0, 1200)
          : 0.0;
      for (int i = 0; i < 2; i++) {
        o.maxPanelWidths[i] = m.containsKey('maxWidth$i')
            ? read('maxWidth$i', 0, 0, 1200)
            : sharedWidth;
      }
      o.shortcut = read('shortcut', 75, 0, 90).round();
      if (o.shortcut < 65) o.shortcut = 0;
      final saved = m['modifiers'];
      if (saved is List) {
        final parsed = HotkeyModifier.values
            .where((v) => saved.contains(v.name))
            .toSet();
        if (parsed.length >= 2) o.hotkeyModifiers = parsed;
      } else if (o.shortcut != 0 && o.shortcut != 75) {
        o.hotkeyModifiers = const {HotkeyModifier.ctrl, HotkeyModifier.alt};
      }
      if (m['layouts'] case final List savedLayouts) {
        for (final (index, data) in savedLayouts.indexed) {
          try {
            final layout = KeyLayout.parse(data);
            if (m['selectedLayout'] == index) {
              o.selectedLayout = o.layouts.length;
            }
            o.layouts.add(layout);
          } on FormatException {
            continue;
          }
        }
      }
      if (m['uniform'] == true) {
        if (o.layout == null) {
          final legacy = KeyLayout.standard(o.uniqueName('1U'));
          legacy.panels[1].last = 'Space Alt Ctrl ← ↓ →'.split(' ');
          o.selectedLayout = o.layouts.length;
          o.layouts.add(legacy);
        }
        for (final layout in o.layouts) {
          for (final side in layout.widths) {
            for (final row in side) {
              row.fillRange(0, row.length, 1.0);
            }
          }
        }
      }
      o.keepAudioActive = m['keepAudioActive'] == true;
      o.sound = m['sound'] == true;
      const legacySounds = {
        'thock': SoundProfile.oreo,
        'pastel': SoundProfile.alpaca,
        'neon': SoundProfile.reaper,
        'monochrome': SoundProfile.inkBlack,
        'retro': SoundProfile.topre,
        'gaming': SoundProfile.holyPanda,
        'clacky': SoundProfile.pop,
      };
      o.soundProfile = SoundProfile.values.firstWhere(
        (profile) => profile.name == m['soundProfile'],
        orElse: () => legacySounds[m['soundProfile']] ?? SoundProfile.classic,
      );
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
    'rawModifiers': rawModifiers,
    'popups': popups,
    'theme': appearance.name,
    'keyboardTheme': keyboardTheme.name,
    'opacity': opacity,
    'padding': padding,
    'unit': unit,
    'keyWidth': keyWidth,
    'delay': delay,
    'interval': interval,
    for (int i = 0; i < 2; i++) 'maxWidth$i': maxPanelWidths[i],
    'layouts': layouts,
    'selectedLayout': selectedLayout,
    'keepAudioActive': keepAudioActive,
    'sound': sound,
    'soundProfile': soundProfile.name,
    'vibration': vibration,
    'shortcut': shortcut,
    'modifiers': hotkeyModifiers.map((v) => v.name).toList(),
    for (int i = 0; i < 2; i++) ...{
      'x$i': positions[i].dx,
      'y$i': positions[i].dy,
    },
  });
}
