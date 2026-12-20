import 'dart:typed_data';
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'custom_layout.dart';
import 'layout.dart';
import 'options.dart';

part 'layout_editor.dart';

const bridge = MethodChannel('twin');
void main(List<String> args) => runApp(
  TwinKeys(options: Options.load(), preview: args.contains('--preview')),
);

class TwinKeys extends StatelessWidget {
  final Options options;
  final bool preview;
  const TwinKeys({super.key, required this.options, this.preview = false});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Board(options, preview),
  );
}

class Board extends StatefulWidget {
  final Options options;
  final bool preview;
  const Board(this.options, this.preview, {super.key});
  @override
  State<Board> createState() => _BoardState();
}

class _BoardState extends State<Board> {
  Options? snapshot;
  String? lastPreview;
  Options get o => snapshot ?? widget.options;
  bool light = false;
  Color get base => light ? const Color(0xffe4e9f1) : const Color(0xff14171f);
  Color get mint => light ? const Color(0xff00695e) : const Color(0xff6cead4);
  Color get lilac => light ? const Color(0xff6641af) : const Color(0xffc4aeff);
  Color get themePrimary => switch (o.keyboardTheme) {
    KeyboardTheme.neon => const Color(0xff00f5d4),
    KeyboardTheme.pastel => const Color(0xffe88cff),
    KeyboardTheme.retro => const Color(0xffe08a4b),
    KeyboardTheme.monochrome => light ? const Color(0xff52606d) : const Color(0xffd8dee9),
    KeyboardTheme.gaming => const Color(0xffff3d81),
  };
  Color get themeSecondary => switch (o.keyboardTheme) {
    KeyboardTheme.neon => const Color(0xff7b61ff),
    KeyboardTheme.pastel => const Color(0xff8ed6ff),
    KeyboardTheme.retro => const Color(0xff3f7cac),
    KeyboardTheme.monochrome => light ? const Color(0xff7b8794) : const Color(0xff9aa5b1),
    KeyboardTheme.gaming => const Color(0xff7c4dff),
  };
  Color get themedPanel => switch (o.keyboardTheme) {
    KeyboardTheme.neon => const Color(0xff101827),
    KeyboardTheme.pastel => light ? const Color(0xfffff5fb) : const Color(0xff292238),
    KeyboardTheme.retro => light ? const Color(0xffffe9c7) : const Color(0xff30241f),
    KeyboardTheme.monochrome => base,
    KeyboardTheme.gaming => const Color(0xff171522),
  };
  Color get themedKey => switch (o.keyboardTheme) {
    KeyboardTheme.neon => const Color(0xff202b3c),
    KeyboardTheme.pastel => light ? const Color(0xffffe4f2) : const Color(0xff40334f),
    KeyboardTheme.retro => light ? const Color(0xffffd6a5) : const Color(0xff4c352c),
    KeyboardTheme.monochrome => light ? Colors.white : const Color(0xff363d4b),
    KeyboardTheme.gaming => const Color(0xff29213b),
  };
  Color get themedSpecial => switch (o.keyboardTheme) {
    KeyboardTheme.neon => const Color(0xff293d62),
    KeyboardTheme.pastel => light ? const Color(0xffd8f3ff) : const Color(0xff4c4564),
    KeyboardTheme.retro => light ? const Color(0xffc5dedd) : const Color(0xff31525b),
    KeyboardTheme.monochrome => light ? const Color(0xffced7e4) : const Color(0xff272c38),
    KeyboardTheme.gaming => const Color(0xff34264c),
  };
  BorderRadius get themedKeyRadius => switch (o.keyboardTheme) {
    KeyboardTheme.neon => BorderRadius.circular(6),
    KeyboardTheme.pastel => BorderRadius.circular(12),
    KeyboardTheme.retro => BorderRadius.circular(3),
    KeyboardTheme.monochrome => BorderRadius.circular(8),
    KeyboardTheme.gaming => BorderRadius.circular(4),
  };
  double get themedBorderWidth => switch (o.keyboardTheme) {
    KeyboardTheme.neon => 1.5,
    KeyboardTheme.pastel => 1.25,
    KeyboardTheme.retro => 1.75,
    KeyboardTheme.monochrome => 1,
    KeyboardTheme.gaming => 1.5,
  };
  Gradient? themedKeyGradient({required bool main, required bool special}) {
    if (main) return null;
    return switch (o.keyboardTheme) {
      KeyboardTheme.neon => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [special ? const Color(0xff344d78) : const Color(0xff283850), const Color(0xff151d2d)],
      ),
      KeyboardTheme.pastel => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [special ? const Color(0xffd9f3f2) : const Color(0xffffd7ea), const Color(0xffc8b9ec)],
      ),
      KeyboardTheme.retro => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [special ? const Color(0xffc5dedd) : const Color(0xffffe7b8), special ? const Color(0xff6d9a99) : const Color(0xffd9b98b)],
      ),
      KeyboardTheme.monochrome => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [special ? const Color(0xfff4f0e6) : const Color(0xff5a6372), special ? const Color(0xffc9cdd3) : const Color(0xff262b34)],
      ),
      KeyboardTheme.gaming => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [special ? const Color(0xff4a3764) : const Color(0xff3b2d55), const Color(0xff201a30)],
      ),
    };
  }
  final previews = <int, ({Rect rect, String label, Color color})>{};
  final dismissals = <int, Timer>{};
  void clearPreviews() {
    for (final timer in dismissals.values) {
      timer.cancel();
    }
    dismissals.clear();
    previews.clear();
  }

  bool editing = false, caps = false;
  bool choosingShortcut = false;
  Set<HotkeyModifier> draft = {};
  String? shortcutError;
  bool shortcutUnavailable = false;
  bool? startWithWindows;
  bool startupBlocked = false, trayStartup = false;
  final grabs = <int, Offset>{};
  bool startupBusy = false, startupError = false;

  Future<void> updateStartup([Object? enabled]) async {
    if (startupBusy) return;
    setState(() => startupBusy = true);
    final state = await bridge.invokeMethod<Object>(
      'startWithWindows',
      enabled,
    );
    if (!mounted) return;
    setState(() {
      startupBusy = false;
      startupError = state == null;
      if (state != null) {
        startupBlocked = state == 'blocked';
        trayStartup = state == 'tray';
        startWithWindows = state == true || trayStartup;
      }
    });
  }

  static const inputError = 'Windows blocked input.';
  static const saveError = 'Could not save settings.';
  String? warning;
  final layouts = _Layouts();
  void refreshLayouts(VoidCallback action) => setState(action);
  final nativeHolds = <int>{};
  final soundVariation = Random();
  final latched = <String>{};
  final pointers = <int, String>{};
  final repeats = <int, Timer>{};
  final used = <int>{};
  Set<String> get active => {
    ...latched,
    ...pointers.values.where(modifiers.contains),
  };
  List<int>? previous;
  @override
  void initState() {
    super.initState();
    bridge.setMethodCallHandler((call) async {
      if (call.method == 'preview') {
        setState(() => snapshot = Options.load(call.arguments as String));
        return;
      }
      if (call.method == 'done') {
        if (editing) settings();
        return;
      }
      if (call.method == 'caps') {
        setState(() => caps = call.arguments as bool);
        return;
      }
      cancel();
      if (call.method == 'settings') {
        if (!widget.preview) updateStartup();
        setState(() => editing = true);
      }
    });
    if (widget.preview) {
      editing = true;
      bridge.invokeMethod('previewReady');
    } else {
      updateStartup();
      shortcut(o.shortcut, o.hotkeyModifiers, startup: true);
    }
  }

  Future<void> shortcut(
    int k,
    Set<HotkeyModifier> selected, {
    bool startup = false,
  }) async {
    if (selected.length < 2) return;
    final mask = selected.fold<int>(0, (bits, m) => bits | m.flag);
    final ok = await bridge.invokeMethod<bool>(
      'shortcut',
      Int32List.fromList([k, mask]),
    );
    if (!mounted) return;
    setState(() {
      if (ok == true) {
        shortcutUnavailable = false;
        o.shortcut = k;
        o.hotkeyModifiers = selected;
        shortcutError = null;
        choosingShortcut = false;
        warning = null;
      } else {
        if (startup) shortcutUnavailable = true;
        draft = selected;
        choosingShortcut = true;
        shortcutError = startup
            ? '${o.shortcutLabel} is unavailable. Your shortcut is still saved.'
            : 'Shortcut unavailable. Try another combination.';
        editing = true;
      }
    });
  }

  void save() {
    try {
      o.save();
      if (warning == saveError) setState(() => warning = null);
    } on FileSystemException {
      setState(() => warning = saveError);
    }
  }

  Future<void> syncHolds() async {
    final keys = <String>{
      for (final id in nativeHolds)
        if (pointers[id] != null) pointers[id]!,
    };
    final ok = await bridge.invokeMethod<bool>(
      'hold',
      Int32List.fromList(keys.map(vk).toList()),
    );
    if (mounted && ok == false) setState(() => warning = inputError);
  }

  void clearHolds() {
    latched.clear();
    if (nativeHolds.isEmpty) return;
    nativeHolds.clear();
    syncHolds();
  }

  void cancel() {
    grabs.clear();
    clearPreviews();
    for (final t in repeats.values) {
      t.cancel();
    }
    repeats.clear();
    clearHolds();
    pointers.clear();
    used.clear();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    clearHolds();
    clearPreviews();
    bridge.setMethodCallHandler(null);
    for (final t in repeats.values) {
      t.cancel();
    }
    super.dispose();
  }

  Future<void> emit(
    List<int> chord, {
    bool vibrationOnly = false,
    bool soundOnly = false,
  }) async {
    final ok = await bridge.invokeMethod<bool>(
      'press',
      Int32List.fromList([
        o.sound && !vibrationOnly ? o.volume.round() : 0,
        o.vibration && !soundOnly ? o.strength.round() : 0,
        o.soundProfile.index,
        soundVariation.nextInt(9) - 4,
        ...chord,
      ]),
    );
    if (!mounted || chord.isEmpty) return;
    if (ok == false) {
      setState(() => warning = inputError);
    } else if (warning == inputError) {
      setState(() => warning = null);
    }
  }

  void down(int id, String key) {
    setState(() => pointers[id] = key);
    if (modifiers.contains(key)) {
      if (o.rawModifiers && key != 'Fn') {
        nativeHolds.add(id);
        syncHolds();
      }
      if (o.sound || o.vibration) emit([]);
      return;
    }
    final sticky = {...latched};
    latched.clear();
    String send() {
      final mods = {...sticky};
      for (final e in pointers.entries) {
        if (modifiers.contains(e.value)) {
          used.add(e.key);
          mods.add(e.value);
        }
      }
      final target = mods.contains('Fn') ? functions[key] ?? key : key;
      emit([
        for (final m in mods)
          if (m != 'Fn') vk(m),
        vk(target),
      ]);
      return target;
    }

    final target = send();
    if ({'Caps', 'Esc', 'PrtSc', 'Ins'}.contains(target)) return;
    repeats[id] = Timer(Duration(milliseconds: o.delay.round()), () {
      send();
      repeats[id] = Timer.periodic(
        Duration(milliseconds: o.interval.round()),
        (_) => send(),
      );
    });
  }

  void up(int id, {bool cancelled = false}) {
    repeats.remove(id)?.cancel();
    if (cancelled) {
      previews.remove(id);
    } else if (previews.containsKey(id)) {
      dismissals[id] = Timer(const Duration(milliseconds: 115), () {
        dismissals.remove(id);
        setState(() => previews.remove(id));
      });
    }
    setState(() {
      final key = pointers.remove(id);
      final held = nativeHolds.remove(id);
      if (key != null &&
          modifiers.contains(key) &&
          !used.remove(id) &&
          !held &&
          !cancelled) {
        if (!latched.remove(key)) {
          latched.add(key);
        } else if (key == 'Win') {
          emit([vk(key)]);
        }
      }
      if (held) syncHolds();
    });
  }

  void settings() {
    if (widget.preview) {
      bridge.invokeMethod('done');
      return;
    }
    if (layouts.open) return;
    cancel();
    choosingShortcut = false;
    setState(() => editing = !editing);
    if (editing) updateStartup();
    if (!editing) save();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.preview && snapshot == null) return const SizedBox.shrink();
    light = switch (o.appearance) {
      Appearance.auto =>
        MediaQuery.platformBrightnessOf(context) == Brightness.light,
      Appearance.light => true,
      Appearance.dark => false,
    };
    final screen = MediaQuery.sizeOf(context);
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final panelCap = [
      for (int i = 0; i < 2; i++)
        o.maxPanelWidths[i] > 0
            ? (o.maxPanelWidths[i] - 16) / (7 + i * 2)
            : double.infinity,
    ];
    final unit = min(
      min(o.unit, panelCap.reduce(min)),
      min((screen.width - 56) / 16, (screen.height - (editing ? 284 : 74)) / 5),
    ).clamp(1.0, 90.0);
    final area = Offset.zero & screen;
    final rects = [
      for (int i = 0; i < 2; i++)
        Rect.fromLTWH(
          8 + o.positions[i].dx * (area.width - 32 - unit * (7 + i * 2)),
          8 + o.positions[i].dy * (area.height - 70 - unit * 5),
          unit * (7 + i * 2) + 16,
          unit * 5 + 54,
        ),
    ];
    if (rects.first.overlaps(rects.last)) {
      rects[0] = rects.first.shift(Offset(8 - rects.first.left, 0));
      rects[1] = rects.last.shift(Offset(area.width - 8 - rects.last.right, 0));
    }
    final height = min(
      524.0,
      max(198.0, area.height - rects.first.height - 32),
    );
    final card = Rect.fromLTWH(
      (area.width - min(462.0, area.width)) / 2,
      8,
      min(462, area.width),
      height,
    );
    if (editing) {
      for (var i = 0; i < 2; i++) {
        final r = rects[i];
        rects[i] = r.shift(
          Offset(
            i == 0 ? 8 - r.left : area.width - 8 - r.right,
            area.bottom - 8 - r.bottom,
          ),
        );
      }
    }
    final controls = editing && !widget.preview;
    final separate = controls && !layouts.open && o.opacity < 100;
    final visible = layouts.open || !controls || o.opacity == 100;
    final nextPreview = separate ? o.snapshot() : null;
    if (lastPreview != nextPreview) {
      lastPreview = nextPreview;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && nextPreview == lastPreview) {
          bridge.invokeMethod('preview', nextPreview);
        }
      });
    }
    final regions = [
      if (controls) card,
      if (visible) ...rects,
      for (final bubble in previews.values) bubble.rect,
    ];
    final frame = [
      // Windows skips hit testing for layered windows at alpha zero.
      controls ? 255 : max(1, (o.opacity * 2.55).round()),
      (32 * ratio).round(),
      for (final r in regions)
        for (final n in [r.left, r.top, r.right, r.bottom]) (n * ratio).round(),
    ];
    if (!listEquals(previous, frame)) {
      previous = frame;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(previous, frame)) {
          bridge.invokeMethod('frame', Int32List.fromList(frame));
        }
      });
    }
    return Theme(
      data: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: mint,
          brightness: light ? Brightness.light : Brightness.dark,
        ),
        fontFamily: 'Segoe UI',
      ),
      child: Material(
        color: base,
        child: Stack(
          children: [
            if (controls) Positioned.fromRect(rect: card, child: preferences()),
            if (visible)
              for (int i = 0; i < 2; i++)
                Positioned.fromRect(
                  rect: rects[i],
                  child: panel(i, unit, rects[i].topLeft, (target) {
                    if (editing) return;
                    final r = rects[i];
                    final dx = max(1.0, area.width - r.width - 16);
                    final dy = max(1.0, area.height - r.height - 16);

                    final next = Offset(
                      ((target.dx - 8) / dx).clamp(0, 1),
                      ((target.dy - 8) / dy).clamp(0, 1),
                    );
                    if (!r
                        .shift(
                          Offset(8 + next.dx * dx, 8 + next.dy * dy) -
                              r.topLeft,
                        )
                        .overlaps(rects[1 - i])) {
                      setState(() {
                        final other = rects[1 - i];
                        o.positions[1 - i] = Offset(
                          (other.left - 8) / (area.width - other.width - 16),
                          (other.top - 8) / dy,
                        );
                        o.positions[i] = next;
                      });
                    }
                  }),
                ),
            for (final bubble in previews.values)
              Positioned.fromRect(
                rect: bubble.rect,
                child: IgnorePointer(
                  child: Material(
                    elevation: 5,
                    color: bubble.color,
                    borderRadius: BorderRadius.circular(16),
                    child: Center(
                      child: Text(
                        bubble.label,
                        style: TextStyle(
                          color: base,
                          fontWeight: FontWeight.w600,
                          fontSize: 31,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget panel(int i, double unit, Offset origin, ValueChanged<Offset> move) {
    final accent = i == 0 ? themePrimary : themeSecondary;
    final standard = [for (final row in rows[i]) row.split(' ')];
    final layout = layouts.draft ?? o.layout;
    final keys = layout?.panels[i] ?? standard;
    Widget keyRow(int r, List<String> row) {
      final widths = rowWidths(i, row, standard[r], layout?.widths[i][r]);
      return SizedBox(
        height: unit,
        child: Row(
          mainAxisAlignment: i == 0
              ? MainAxisAlignment.start
              : MainAxisAlignment.end,
          children: [
            for (final (k, key) in row.indexed)
              SizedBox(
                width: unit * widths[k],
                child: customCap(i, r, k, key, accent, unit, widths[k]),
              ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: themedPanel,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 12),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        child: Column(
          children: [
            SizedBox(
              height: 46,
              child: Row(
              children: [
                IconButton(
                  onPressed: settings,
                  tooltip: 'Settings',
                  icon: Icon(Icons.tune_rounded, color: accent, size: 21),
                ),
                if (!editing)
                  Semantics(
                    toggled: o.rawModifiers,
                    child: IconButton(
                      tooltip: 'Raw modifiers',
                      style: IconButton.styleFrom(
                        backgroundColor: o.rawModifiers ? accent : null,
                        foregroundColor: o.rawModifiers ? base : null,
                        padding: const EdgeInsets.all(3),
                      ),
                      onPressed: () {
                        cancel();
                        setState(() => o.rawModifiers = !o.rawModifiers);
                        save();
                      },
                      icon: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.touch_app_outlined, size: 17),
                            Text(
                              'Raw',
                              style: TextStyle(
                                color: o.rawModifiers ? base : null,
                                fontSize: 11,
                                height: 1.1,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: editing
                        ? null
                        : (e) => grabs[e.pointer] = e.position - origin,
                    onPointerMove: (e) {
                      final grab = grabs[e.pointer];
                      if (grab != null) move(e.position - grab);
                    },
                    onPointerUp: (e) {
                      if (grabs.remove(e.pointer) != null) save();
                    },
                    onPointerCancel: (e) => grabs.remove(e.pointer),
                    child: Center(
                      child: warning != null
                          ? Text(
                              warning!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            )
                          : Container(
                              width: 48,
                              height: 5,
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: .65),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Hide',
                  onPressed: () => bridge.invokeMethod('hide'),
                  icon: const Icon(Icons.keyboard_hide_outlined, size: 21),
                ),
              ],
            ),
          ),
            for (final (r, row) in keys.indexed) keyRow(r, row),
          ],
        ),
      ),
    );
  }

  Widget cap(String key, Color accent, double unit) {
    final mods = active;
    final on =
        pointers.containsValue(key) ||
        latched.contains(key) ||
        key == 'Caps' && caps;
    final fn = mods.contains('Fn') ? functions[key] : null;
    final shifted = mods.contains('Shift');
    final label =
        fn ??
        (symbols.containsKey(key)
            ? (shifted ? symbols[key]! : key)
            : key.length == 1 && shifted == caps
            ? key.toLowerCase()
            : key);
    final main = key == 'Space' || key == 'Enter';
    const icons = {
      'Back': Icons.backspace_outlined,
      'Win': Icons.window_rounded,
      'Space': Icons.space_bar_rounded,
      'Enter': Icons.keyboard_return_rounded,
      '←': Icons.arrow_back,
      '→': Icons.arrow_forward,
      '↑': Icons.arrow_upward,
      '↓': Icons.arrow_downward,
    };
    final darkLabel = switch (o.keyboardTheme) {
      KeyboardTheme.pastel || KeyboardTheme.retro => true,
      KeyboardTheme.monochrome => main || key.length > 1,
      _ => false,
    };
    final ink = on
        ? (darkLabel ? const Color(0xff17202b) : base)
        : main
        ? (darkLabel ? const Color(0xff17202b) : accent)
        : (darkLabel ? const Color(0xff1b1d24) : Colors.white);
    return Builder(
      builder: (keyContext) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) {
          if (layouts.open) return;
          if (o.popups &&
              key.length == 1 &&
              !icons.containsKey(key) &&
              fn == null) {
            final keyBox = keyContext.findRenderObject()! as RenderBox;
            final origin = keyBox.localToGlobal(Offset.zero);
            final size = MediaQuery.sizeOf(context);
            final x = (origin.dx + keyBox.size.width / 2 - 27).clamp(
              0.0,
              size.width - 54,
            );
            final y = origin.dy >= 66 ? origin.dy - 66 : origin.dy + unit + 2;
            previews[e.pointer] = (
              rect: Rect.fromLTWH(x, y, 54, 62),
              label: label,
              color: accent,
            );
          }
          down(e.pointer, key);
        },
        onPointerUp: (e) => up(e.pointer),
        onPointerCancel: (e) => up(e.pointer, cancelled: true),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 65),
          margin: EdgeInsets.all(min(unit * .17, o.padding)),
          decoration: BoxDecoration(
            color: on
                ? accent
                : main
                ? Color.alphaBlend(accent.withValues(alpha: .18), themedPanel)
                : key.length > 1
                ? themedSpecial
                : themedKey,
            borderRadius: themedKeyRadius,
            border: Border.all(
              color: on ? themePrimary : themeSecondary.withValues(alpha: .16),
              width: on ? 2 : themedBorderWidth,
            ),
            gradient: on
                ? null
                : themedKeyGradient(
                    main: main,
                    special: key.length > 1,
                  ),
            boxShadow: [
              if (o.keyboardTheme == KeyboardTheme.neon && !on)
                BoxShadow(color: accent.withValues(alpha: .32), blurRadius: 8),
              if (o.keyboardTheme == KeyboardTheme.neon && !on)
                const BoxShadow(color: Color(0x5500f5d4), blurRadius: 1, spreadRadius: 1),
              if (o.keyboardTheme == KeyboardTheme.pastel && !on)
                const BoxShadow(color: Color(0x40f6a6d7), blurRadius: 8, offset: Offset(0, 3)),
              if (o.keyboardTheme == KeyboardTheme.retro && !on)
                const BoxShadow(color: Color(0x66000000), blurRadius: 2, offset: Offset(0, 3)),
              if (o.keyboardTheme == KeyboardTheme.retro && !on)
                const BoxShadow(color: Color(0x55fff0d0), blurRadius: 1, spreadRadius: -1, offset: Offset(0, -1)),
              if (o.keyboardTheme == KeyboardTheme.monochrome && !on)
                const BoxShadow(color: Color(0x55000000), blurRadius: 2, offset: Offset(0, 2)),
              if (o.keyboardTheme == KeyboardTheme.gaming && !on)
                BoxShadow(color: themePrimary.withValues(alpha: .34), blurRadius: 9),
              if (o.keyboardTheme == KeyboardTheme.gaming && !on)
                const BoxShadow(color: Color(0x557c4dff), blurRadius: 1, spreadRadius: 1),
            ],
          ),
          padding: const EdgeInsets.all(3),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: icons.containsKey(label)
                  ? Icon(icons[label], size: 21, color: ink)
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (fn == null && symbols.containsKey(key))
                          Text(
                            shifted ? key : symbols[key]!,
                            style: TextStyle(
                              color: ink.withValues(alpha: .7),
                              height: 1,
                              fontSize: 12,
                            ),
                          ),
                        Text(
                          label,
                          style: TextStyle(
                            color: ink,
                            fontSize: label.length > 1 ? 14 : 19,
                            fontWeight: FontWeight.w500,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget preferences() {
    Widget slider(
      String name,
      double value,
      double low,
      double high,
      String suffix,
      ValueChanged<double> change, {
      VoidCallback? onEnd,
    }) => SizedBox(
      height: 48,
      child: Row(
        children: [
          SizedBox(width: 108, child: Text(name)),
          Expanded(
            child: Slider(
              value: value,
              min: low,
              max: high,
              onChanged: (v) => setState(() => change(v.roundToDouble())),
              onChangeEnd: onEnd == null ? null : (_) => onEnd(),
            ),
          ),
          SizedBox(
            width: 62,
            child: Text(
              '${value.round()}$suffix',
              textAlign: TextAlign.end,
              style: TextStyle(color: mint),
            ),
          ),
        ],
      ),
    );
    Widget toggle(String name, bool enabled, ValueChanged<bool> change) =>
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text(name, style: const TextStyle(fontSize: 15)),
            value: enabled,
            onChanged: (v) => setState(() => change(v)),
          ),
        );
    if (layouts.open) return layoutEditor();
    if (choosingShortcut) {
      return Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  onPressed: () => setState(() => choosingShortcut = false),
                  icon: const Icon(Icons.arrow_back),
                ),
                const Expanded(
                  child: Text(
                    'Toggle shortcut',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                key: const ValueKey('shortcut-picker'),
                padding: const EdgeInsets.only(top: 8),
                children: [
                  SegmentedButton<HotkeyModifier>(
                    showSelectedIcon: false,
                    multiSelectionEnabled: true,
                    segments: [
                      for (final m in HotkeyModifier.values)
                        ButtonSegment(value: m, label: Text(m.label)),
                    ],
                    selected: draft,
                    onSelectionChanged: (next) => setState(() {
                      if (next.length < 2) {
                        shortcutError = 'Keep at least two modifiers selected.';
                        return;
                      }
                      draft = next;
                      shortcutError = null;
                    }),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    shortcutError ??
                        'Select at least two modifiers, then tap a letter.',
                    style: TextStyle(
                      color: shortcutError == null
                          ? mint
                          : Theme.of(context).colorScheme.error,
                    ),
                  ),
                  if (shortcutUnavailable)
                    TextButton(
                      onPressed: () => shortcut(o.shortcut, o.hotkeyModifiers),
                      child: const Text('Retry'),
                    ),
                  const SizedBox(height: 12),
                  GridView.count(
                    primary: false,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    crossAxisCount: 7,
                    mainAxisSpacing: 6,
                    crossAxisSpacing: 6,
                    children: [
                      for (int k = 65; k <= 90; k++)
                        FilledButton.tonal(
                          style: FilledButton.styleFrom(
                            padding: EdgeInsets.zero,
                            backgroundColor: k == o.shortcut ? mint : null,
                            foregroundColor: k == o.shortcut ? base : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () => shortcut(k, draft),
                          child: Text(String.fromCharCode(k)),
                        ),
                    ],
                  ),
                  TextButton(
                    onPressed: () => shortcut(0, o.hotkeyModifiers),
                    child: const Text('Turn shortcut off'),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.keyboard_rounded, color: mint),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  'Twin Keys',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600),
                ),
              ),
              TextButton.icon(
                label: const Text('Layouts'),
                icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
                onPressed: () {
                  cancel();
                  setState(() => layouts.open = true);
                },
              ),
              const SizedBox(width: 6),
              FilledButton(onPressed: settings, child: const Text('Done')),
            ],
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                if (warning != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      warning!,
                      style: const TextStyle(color: Colors.orange),
                    ),
                  ),
                SegmentedButton<Appearance>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: Appearance.auto, label: Text('Auto')),
                    ButtonSegment(
                      value: Appearance.light,
                      label: Text('Light'),
                    ),
                    ButtonSegment(value: Appearance.dark, label: Text('Dark')),
                  ],
                  selected: {o.appearance},
                  onSelectionChanged: (v) =>
                      setState(() => o.appearance = v.single),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Keyboard theme',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final theme in KeyboardTheme.values)
                      ChoiceChip(
                        label: Text(
                          theme.name[0].toUpperCase() + theme.name.substring(1),
                        ),
                        selected: o.keyboardTheme == theme,
                        onSelected: (_) => setState(() => o.keyboardTheme = theme),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                slider('Opacity', o.opacity, 0, 100, '%', (v) => o.opacity = v),
                if (o.opacity == 0)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Keys still respond at 0%. Right-click the tray icon to show Settings.',
                      style: TextStyle(color: mint),
                    ),
                  ),
                slider('Key size', o.unit, 34, 90, ' px', (v) => o.unit = v),
                slider(
                  'Key padding',
                  o.padding,
                  0,
                  8,
                  ' px',
                  (v) => o.padding = v,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Maximum keyboard width',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                for (int side = 0; side < 2; side++) ...[
                  Row(
                    children: [
                      SizedBox(
                        width: 92,
                        child: Text(side == 0 ? 'Left' : 'Right'),
                      ),
                      Expanded(
                        child: Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: [
                            for (final width in [0.0, 360.0, 420.0, 480.0, 540.0, 600.0])
                              ChoiceChip(
                                label: Text(width == 0 ? 'Auto' : '${width.round()}'),
                                selected: o.maxPanelWidths[side] == width,
                                onSelected: (_) => setState(
                                  () => o.maxPanelWidths[side] = width,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (side == 0) const SizedBox(height: 8),
                ],
                const Divider(height: 24),
                slider(
                  'Hold delay',
                  o.delay,
                  150,
                  1000,
                  ' ms',
                  (v) => o.delay = v,
                ),
                slider(
                  'Repeat every',
                  o.interval,
                  25,
                  300,
                  ' ms',
                  (v) => o.interval = v,
                ),
                const Divider(height: 24),
                toggle('Key popups', o.popups, (v) => o.popups = v),
                toggle('Key sound', o.sound, (v) => o.sound = v),
                if (o.sound)
                  ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Sound profile',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final profile in SoundProfile.values)
                          ChoiceChip(
                            label: Text(
                              profile.name[0].toUpperCase() +
                                  profile.name.substring(1),
                            ),
                            selected: o.soundProfile == profile,
                            onSelected: (_) => setState(
                              () => o.soundProfile = profile,
                            ),
                          ),
                      ],
                    ),
                    slider(
                      'Volume',
                      o.volume,
                      0,
                      100,
                      '%',
                      (v) => o.volume = v,
                      onEnd: () => emit([], soundOnly: true),
                    ),
                  ],
                toggle('Controller vibration', o.vibration, (v) {
                  o.vibration = v;
                  if (v) emit([], vibrationOnly: true);
                }),
                if (o.vibration)
                  slider(
                    'Strength',
                    o.strength,
                    1,
                    100,
                    '%',
                    (v) => o.strength = v,
                    onEnd: () => emit([], vibrationOnly: true),
                  ),
                const Divider(height: 24),
                if (startupBlocked)
                  const Text(
                    'Start with Windows is disabled. Enable Twin Keys in Windows Settings > Apps > Startup.',
                  )
                else
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    title: const Text(
                      'Start with Windows',
                      style: TextStyle(fontSize: 15),
                    ),
                    subtitle: startupError
                        ? const Text(
                            'Could not access Windows startup settings.',
                          )
                        : null,
                    value: startWithWindows ?? false,
                    onChanged: startupBusy || startWithWindows == null
                        ? null
                        : updateStartup,
                  ),
                if (startWithWindows == true)
                  SwitchListTile(
                    contentPadding: const EdgeInsets.only(left: 20),
                    dense: true,
                    title: const Text(
                      'Start minimized to tray',
                      style: TextStyle(fontSize: 15),
                    ),
                    value: trayStartup,
                    onChanged: startupBusy
                        ? null
                        : (v) => updateStartup(v ? 'tray' : true),
                  ),
                if (startupError || startupBlocked)
                  Wrap(
                    children: [
                      TextButton(
                        onPressed: startupBusy ? null : () => updateStartup(),
                        child: Text(startupError ? 'Retry' : 'Check again'),
                      ),
                      if (startupBlocked)
                        TextButton(
                          onPressed: startupBusy
                              ? null
                              : () => updateStartup(false),
                          child: const Text('Remove startup entry'),
                        ),
                    ],
                  ),
                if (shortcutUnavailable)
                  Text(
                    'Saved shortcut unavailable',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const SizedBox(
                      height: 48,
                      child: Align(widthFactor: 1, child: Text('Show or hide')),
                    ),
                    TextButton.icon(
                      onPressed: () => setState(() {
                        draft = o.hotkeyModifiers;
                        shortcutError = null;
                        choosingShortcut = true;
                      }),
                      icon: const Icon(Icons.keyboard_rounded),
                      label: Text(o.shortcutLabel),
                    ),
                  ],
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: () => setState(() {
                        o.positions[0] = const Offset(0, 1);
                        o.positions[1] = const Offset(1, 1);
                      }),
                      icon: const Icon(Icons.restore),
                      label: const Text('Reset positions'),
                    ),
                    TextButton(
                      onPressed: () {
                        save();
                        bridge.invokeMethod('exit');
                      },
                      child: const Text('Exit Twin Keys'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
