import 'dart:typed_data';
import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart';
import 'custom_layout.dart';
import 'keycap_3d.dart';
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
    KeyboardTheme.flat => mint,
    KeyboardTheme.neon => const Color(0xff00f5d4),
    KeyboardTheme.pastel => const Color(0xffe88cff),
    KeyboardTheme.retro => const Color(0xffe08a4b),
    KeyboardTheme.monochrome => light ? const Color(0xff52606d) : const Color(0xffd8dee9),
    KeyboardTheme.gaming => const Color(0xffff3d81),
  };
  Color get themeSecondary => switch (o.keyboardTheme) {
    KeyboardTheme.flat => lilac,
    KeyboardTheme.neon => const Color(0xff7b61ff),
    KeyboardTheme.pastel => const Color(0xff8ed6ff),
    KeyboardTheme.retro => const Color(0xff3f7cac),
    KeyboardTheme.monochrome => light ? const Color(0xff7b8794) : const Color(0xff9aa5b1),
    KeyboardTheme.gaming => const Color(0xff7c4dff),
  };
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
  int? resizingPanel;
  double resizeStartX = 0, resizeStartWidth = 0;
  bool startupBusy = false, startupError = false;
  bool showFineTuning = false;
  String? appVersion;

  Future<void> loadVersion() async {
    try {
      final value = await bridge.invokeMethod<Object>('version');
      if (mounted && value is String && value.isNotEmpty) {
        setState(() => appVersion = value);
      }
    } catch (_) {}
  }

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
  String? lastPopups;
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
      bridge.invokeMethod('keepAudioActive', o.keepAudioActive);
      loadVersion();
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
    resizingPanel = null;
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

  void triggerChord(List<String> keys) {
    if (latched.isNotEmpty || nativeHolds.isNotEmpty) {
      setState(clearHolds);
    }
    emit([for (final k in keys) vk(k)]);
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
      final chord = chords[target];
      if (chord != null) {
        emit([for (final k in chord) vk(k)]);
      } else {
        emit([
          for (final m in mods)
            if (m != 'Fn') vk(m),
          vk(target),
        ]);
      }
      return target;
    }

    final target = send();
    if ({'Caps', 'Esc', 'PrtSc', 'Ins'}.contains(target) ||
        chords.containsKey(target)) {
      return;
    }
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
    final activeLayout = layouts.draft ?? o.layout;
    final panelUnits = [
      for (int i = 0; i < 2; i++) panelWidthUnits(i, activeLayout),
    ];
    final minUnits = [
      for (int i = 0; i < 2; i++) minPanelWidthUnits(i, activeLayout),
    ];
    final totalUnits = panelUnits[0] + panelUnits[1];
    final totalMinUnits = minUnits[0] + minUnits[1];
    final hasCustomWidth = o.keyWidth > 0 || o.maxPanelWidths.any((w) => w > 0);
    final maxHeightUnit = (screen.height - (editing ? 284 : 74)) / 5;
    final unit = min(
      o.unit,
      hasCustomWidth
          ? maxHeightUnit
          : min((screen.width - 56) / totalUnits, maxHeightUnit),
    ).clamp(1.0, 90.0);
    final maxTotalWidth = max(240.0, screen.width - 24);
    final maxUnitX = max(1.0, (maxTotalWidth - 32) / totalMinUnits);
    final unitX = min(o.keyWidth > 0 ? o.keyWidth : unit, maxUnitX);
    final minPanelWidths = [
      for (int i = 0; i < 2; i++) max(120.0, unitX * minUnits[i] + 16),
    ];
    final rawWidths = [
      for (int i = 0; i < 2; i++)
        o.maxPanelWidths[i] > 0
            ? max(minPanelWidths[i], o.maxPanelWidths[i])
            : max(minPanelWidths[i], unitX * panelUnits[i] + 16),
    ];
    final totalWidth = rawWidths[0] + rawWidths[1];
    final panelWidths = totalWidth > maxTotalWidth
        ? [
            for (int i = 0; i < 2; i++)
              max(
                minPanelWidths[i],
                rawWidths[i] * (maxTotalWidth / totalWidth),
              ),
          ]
        : rawWidths;
    final rowTargetUnits = [
      for (int i = 0; i < 2; i++) (panelWidths[i] - 16) / unitX,
    ];
    final area = Offset.zero & screen;
    final rects = [
      for (int i = 0; i < 2; i++)
        Rect.fromLTWH(
          8 + o.positions[i].dx * max(0.0, area.width - 16 - panelWidths[i]),
          8 + o.positions[i].dy * (area.height - 70 - unit * 5),
          panelWidths[i],
          unit * 5 + 54,
        ),
    ];
    if (rects.first.overlaps(rects.last)) {
      rects[0] = rects.first.shift(Offset(8 - rects.first.left, 0));
      rects[1] = rects.last.shift(Offset(area.width - 8 - rects.last.right, 0));
    }
    final height = min(
      524.0,
      max(
        198.0,
        area.height - max(rects.first.height, rects.last.height) - 32,
      ),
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
    final nativePopups = !controls && o.opacity < 100;
    final popupPayload = nativePopups
        ? [
            for (final bubble in previews.values)
              [
                (bubble.rect.left * ratio).round(),
                (bubble.rect.top * ratio).round(),
                (bubble.rect.right * ratio).round(),
                (bubble.rect.bottom * ratio).round(),
                bubble.color.toARGB32(),
                base.toARGB32(),
                (16 * ratio).round(),
                (31 * ratio).round(),
                bubble.label,
              ],
          ]
        : const <List<Object>>[];
    final popupKey = popupPayload.isEmpty ? '' : popupPayload.toString();
    if (lastPopups != popupKey) {
      lastPopups = popupKey;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && lastPopups == popupKey) {
          bridge.invokeMethod('popups', popupPayload);
        }
      });
    }
    final regions = [
      if (controls) card,
      if (visible) ...rects,
      if (!nativePopups)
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
        child: Builder(
          builder: (context) => Stack(
            children: [
              if (controls)
                Positioned.fromRect(rect: card, child: preferences(context)),
            if (visible)
              for (int i = 0; i < 2; i++)
                Positioned.fromRect(
                  rect: rects[i],
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      panel(
                        i,
                        unit,
                        unitX,
                        rowTargetUnits[i],
                        rects[i].topLeft,
                        (target) {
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
                              final otherDx = max(
                                1.0,
                                area.width - other.width - 16,
                              );
                              final otherDy = max(
                                1.0,
                                area.height - other.height - 16,
                              );
                              o.positions[1 - i] = Offset(
                                (other.left - 8) / otherDx,
                                (other.top - 8) / otherDy,
                              );
                              o.positions[i] = next;
                            });
                          }
                        },
                      ),
                      if (editing && !layouts.open)
                        Positioned(
                          top: 0,
                          bottom: 0,
                          right: i == 0 ? 0 : null,
                          left: i == 1 ? 0 : null,
                          width: 16,
                          child: MouseRegion(
                            cursor: SystemMouseCursors.resizeLeftRight,
                            child: Listener(
                              key: ValueKey('panel-resize-$i'),
                              behavior: HitTestBehavior.opaque,
                              onPointerDown: (e) {
                                resizingPanel = i;
                                resizeStartX = e.position.dx;
                                resizeStartWidth = panelWidths[i];
                              },
                              onPointerMove: (e) {
                                if (resizingPanel != i) return;
                                final delta = i == 0
                                    ? e.position.dx - resizeStartX
                                    : resizeStartX - e.position.dx;
                                final maxAllowed = max(
                                  minPanelWidths[i],
                                  maxTotalWidth - panelWidths[1 - i],
                                );
                                setState(
                                  () => o.maxPanelWidths[i] =
                                      (resizeStartWidth + delta)
                                          .clamp(minPanelWidths[i], maxAllowed)
                                          .roundToDouble(),
                                );
                              },
                              onPointerUp: (_) {
                                if (resizingPanel != i) return;
                                resizingPanel = null;
                                save();
                              },
                              onPointerCancel: (_) {
                                if (resizingPanel == i) resizingPanel = null;
                              },
                              child: Center(
                                child: Container(
                                  width: 5,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF2979FF),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            if (!nativePopups)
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
      ),
    );
  }

  Widget panel(
    int i,
    double unit,
    double unitX,
    double? targetUnits,
    Offset origin,
    ValueChanged<Offset> move,
  ) {
    final accent = i == 0 ? themePrimary : themeSecondary;
    final style = BoardThemeStyle.forTheme(o.keyboardTheme, i);
    final standard = [for (final row in rows[i]) row.split(' ')];
    final layout = layouts.draft ?? o.layout;
    final keys = layout?.panels[i] ?? standard;
    Widget keyRow(int r, List<String> row) {
      final widths = rowWidths(
        i,
        row,
        standard[r],
        layout?.widths[i][r],
        targetUnits: targetUnits,
      );
      return SizedBox(
        height: unit,
        child: Row(
          mainAxisAlignment: i == 0
              ? MainAxisAlignment.start
              : MainAxisAlignment.end,
          children: [
            for (final (k, key) in row.indexed)
              SizedBox(
                width: unitX * widths[k],
                child: customCap(
                  i,
                  r,
                  k,
                  key,
                  accent,
                  unit,
                  unitX,
                  widths[k],
                  rowLength: row.length,
                ),
              ),
          ],
        ),
      );
    }

    const editBorder = Color(0xFF2979FF);
    if (o.keyboardTheme == KeyboardTheme.flat) {
      return Container(
        key: ValueKey('panel-frame-$i'),
        foregroundDecoration: editing
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: editBorder, width: 3.5),
              )
            : null,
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
                  if (!editing) ...[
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
                    IconButton(
                      tooltip: 'Clipboard (Win + V)',
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => triggerChord(chords['Clip']!),
                      icon: const Icon(Icons.content_paste_rounded, size: 19),
                    ),
                    IconButton(
                      tooltip: 'Emoji (Win + .)',
                      padding: const EdgeInsets.all(4),
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => triggerChord(chords['Emoji']!),
                      icon: const Icon(Icons.emoji_emotions_outlined, size: 19),
                    ),
                  ],
                  Expanded(
                    child: Listener(
                      key: ValueKey('panel-drag-$i'),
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
      );
    }

    return Container(
      key: ValueKey('panel-frame-$i'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [style.outerTop, style.outerBottom],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: editing ? editBorder : style.outerBorder.withValues(alpha: .72),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .58),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: (editing ? editBorder : style.accentGlow).withValues(
              alpha: editing ? .45 : .22,
            ),
            blurRadius: 14,
            spreadRadius: -2,
          ),
        ],
      ),
      foregroundDecoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: editing
              ? editBorder
              : style.outerHighlight.withValues(alpha: .32),
          width: editing ? 3.5 : 1,
        ),
      ),
      padding: const EdgeInsets.fromLTRB(3.5, 0, 3.5, 3.5),
      child: Column(
        children: [
          SizedBox(
            height: 41,
            child: Row(
              children: [
                IconButton(
                  onPressed: settings,
                  tooltip: 'Settings',
                  icon: Icon(
                    Icons.tune_rounded,
                    color: style.headerIcon,
                    size: 20,
                  ),
                ),
                if (!editing) ...[
                  Semantics(
                    toggled: o.rawModifiers,
                    child: IconButton(
                      tooltip: 'Raw modifiers',
                      style: IconButton.styleFrom(
                        backgroundColor: o.rawModifiers ? accent : null,
                        foregroundColor: o.rawModifiers
                            ? base
                            : style.headerIcon.withValues(alpha: .85),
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
                            const Icon(Icons.touch_app_outlined, size: 16),
                            Text(
                              'Raw',
                              style: TextStyle(
                                color: o.rawModifiers
                                    ? base
                                    : style.headerIcon.withValues(alpha: .85),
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
                  IconButton(
                    tooltip: 'Clipboard (Win + V)',
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => triggerChord(chords['Clip']!),
                    icon: Icon(
                      Icons.content_paste_rounded,
                      color: style.headerIcon.withValues(alpha: .85),
                      size: 19,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Emoji (Win + .)',
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(
                      minWidth: 34,
                      minHeight: 34,
                    ),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => triggerChord(chords['Emoji']!),
                    icon: Icon(
                      Icons.emoji_emotions_outlined,
                      color: style.headerIcon.withValues(alpha: .85),
                      size: 19,
                    ),
                  ),
                ],
                Expanded(
                  child: Listener(
                    key: ValueKey('panel-drag-$i'),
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
                              style: TextStyle(color: style.headerIcon),
                            )
                          : Container(
                              width: 48,
                              height: 5,
                              decoration: BoxDecoration(
                                color: style.handleColor.withValues(alpha: .78),
                                borderRadius: BorderRadius.circular(5),
                                boxShadow: [
                                  BoxShadow(
                                    color: style.accentGlow.withValues(
                                      alpha: .35,
                                    ),
                                    blurRadius: 6,
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Hide',
                  onPressed: () => bridge.invokeMethod('hide'),
                  icon: Icon(
                    Icons.keyboard_hide_outlined,
                    color: style.headerIcon.withValues(alpha: .85),
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: style.deckColor,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: style.deckBorder, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .45),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            padding: const EdgeInsets.all(2),
            child: Column(
              children: [for (final (r, row) in keys.indexed) keyRow(r, row)],
            ),
          ),
        ],
      ),
    );
  }

  Widget cap(
    String key,
    Color accent,
    double unit, {
    int side = 0,
    int row = 0,
    int column = 0,
    int rowLength = 7,
  }) {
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
    const icons = {
      'Back': Icons.backspace_outlined,
      'Win': Icons.window_rounded,
      'Space': Icons.space_bar_rounded,
      'Enter': Icons.keyboard_return_rounded,
      'Clip': Icons.content_paste_rounded,
      'Emoji': Icons.emoji_emotions_outlined,
      '←': Icons.arrow_back,
      '→': Icons.arrow_forward,
      '↑': Icons.arrow_upward,
      '↓': Icons.arrow_downward,
    };
    final isFlat = o.keyboardTheme == KeyboardTheme.flat;
    final main = key == 'Space' || key == 'Enter';
    final palette = isFlat
        ? null
        : KeycapPalette.resolve(
            theme: o.keyboardTheme,
            keyName: key,
            side: side,
            row: row,
            column: column,
            rowLength: rowLength,
          );
    final ink = isFlat
        ? (on
              ? base
              : main
              ? accent
              : light
              ? const Color(0xff182231)
              : Colors.white)
        : (on ? palette!.pressedText : palette!.textColor);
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
        child: isFlat
            ? AnimatedContainer(
                duration: const Duration(milliseconds: 65),
                margin: EdgeInsets.all(min(unit * .17, o.padding)),
                decoration: BoxDecoration(
                  color: on
                      ? accent
                      : main
                      ? Color.alphaBlend(accent.withValues(alpha: .18), base)
                      : key.length > 1
                      ? light
                            ? const Color(0xffced7e4)
                            : const Color(0xff272c38)
                      : light
                      ? Colors.white
                      : const Color(0xff363d4b),
                  borderRadius: BorderRadius.circular(8),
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
              )
            : Keycap3D(
                palette: palette!,
                pressed: on,
                unit: unit,
                margin: o.padding,
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: icons.containsKey(label)
                        ? Icon(icons[label], size: 20, color: ink)
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (fn == null && symbols.containsKey(key))
                                Text(
                                  shifted ? key : symbols[key]!,
                                  style: TextStyle(
                                    color: ink.withValues(alpha: .72),
                                    height: 1,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              Text(
                                label,
                                style: TextStyle(
                                  color: ink,
                                  fontSize: label.length > 1 ? 13.5 : 18,
                                  fontWeight: FontWeight.w600,
                                  height: 1.1,
                                  shadows: o.keyboardTheme == KeyboardTheme.neon &&
                                          !on
                                      ? [
                                          Shadow(
                                            color: palette.glowColor.withValues(
                                              alpha: .55,
                                            ),
                                            blurRadius: 6,
                                          ),
                                        ]
                                      : null,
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

  Widget preferences(BuildContext context) {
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
    Widget toggle(
      String name,
      bool enabled,
      ValueChanged<bool> change, {
      String? description,
    }) => ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(name, style: const TextStyle(fontSize: 15)),
        subtitle: description == null ? null : Text(description),
        value: enabled,
        onChanged: (v) => setState(() => change(v)),
      ),
    );
    if (layouts.open) return layoutEditor(context);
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
    final scheme = Theme.of(context).colorScheme;
    final cardBg = light
        ? Colors.white.withValues(alpha: .72)
        : Colors.white.withValues(alpha: .06);
    final cardBorder = light
        ? Colors.black.withValues(alpha: .08)
        : Colors.white.withValues(alpha: .12);
    final insetBg = light
        ? Colors.black.withValues(alpha: .035)
        : Colors.black.withValues(alpha: .26);

    Widget sectionCard({
      required IconData icon,
      required String title,
      required List<Widget> children,
    }) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: mint),
              const SizedBox(width: 7),
              Text(
                title.toUpperCase(),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: .8,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );

    String widthSummary() {
      final l = o.maxPanelWidths[0];
      final r = o.maxPanelWidths[1];
      if (l == 0 && r == 0) return 'Width Auto';
      final ls = l == 0 ? 'Auto' : '${l.round()}';
      final rs = r == 0 ? 'Auto' : '${r.round()}';
      return 'Width $ls / $rs';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.keyboard_rounded, color: mint),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Twin Keys',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                      ),
                    ),
                    if (appVersion != null)
                      Text(
                        'v$appVersion',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                          height: 1.2,
                        ),
                      ),
                  ],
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
              padding: const EdgeInsets.only(bottom: 4),
              children: [
                if (warning != null)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.orange.withValues(alpha: .12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: Colors.orange.withValues(alpha: .35),
                      ),
                    ),
                    child: Text(
                      warning!,
                      style: const TextStyle(color: Colors.orange),
                    ),
                  ),
                sectionCard(
                  icon: Icons.palette_outlined,
                  title: 'Appearance',
                  children: [
                    SegmentedButton<Appearance>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: Appearance.auto,
                          label: Text('Auto'),
                        ),
                        ButtonSegment(
                          value: Appearance.light,
                          label: Text('Light'),
                        ),
                        ButtonSegment(
                          value: Appearance.dark,
                          label: Text('Dark'),
                        ),
                      ],
                      selected: {o.appearance},
                      onSelectionChanged: (v) =>
                          setState(() => o.appearance = v.single),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Keyboard theme',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final theme in KeyboardTheme.values)
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            label: Text(
                              theme.name[0].toUpperCase() +
                                  theme.name.substring(1),
                            ),
                            selected: o.keyboardTheme == theme,
                            onSelected: (_) =>
                                setState(() => o.keyboardTheme = theme),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    slider(
                      'Opacity',
                      o.opacity,
                      0,
                      100,
                      '%',
                      (v) => o.opacity = v,
                    ),
                    if (o.opacity == 0)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          'Keys still respond at 0%. Right-click the tray icon to show Settings.',
                          style: TextStyle(fontSize: 12.5, color: mint),
                        ),
                      ),
                  ],
                ),
                sectionCard(
                  icon: Icons.straighten_rounded,
                  title: 'Size & Typing',
                  children: [
                    slider(
                      o.keyWidth > 0 || o.maxPanelWidths.any((w) => w > 0)
                          ? 'Key height'
                          : 'Key size',
                      o.unit,
                      34,
                      90,
                      ' px',
                      (v) => o.unit = v,
                    ),
                    const SizedBox(height: 2),
                    Material(
                      color: insetBg,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () =>
                            setState(() => showFineTuning = !showFineTuning),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Fine-tune width, padding & repeat',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Padding ${o.padding.round()} px · ${widthSummary()} · Repeat ${o.delay.round()} / ${o.interval.round()} ms',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              AnimatedRotation(
                                turns: showFineTuning ? 0.5 : 0,
                                duration: const Duration(milliseconds: 160),
                                child: Icon(
                                  Icons.expand_more_rounded,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    AnimatedCrossFade(
                      duration: const Duration(milliseconds: 180),
                      crossFadeState: showFineTuning
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      firstChild: const SizedBox.shrink(),
                      secondChild: Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: 48,
                              child: Row(
                                children: [
                                  const SizedBox(
                                    width: 108,
                                    child: Text('1U key width'),
                                  ),
                                  Expanded(
                                    child: Slider(
                                      value: (o.keyWidth > 0
                                              ? o.keyWidth
                                              : o.unit)
                                          .clamp(30, 90),
                                      min: 30,
                                      max: 90,
                                      onChanged: (v) => setState(
                                        () => o.keyWidth = v.roundToDouble(),
                                      ),
                                    ),
                                  ),
                                  if (o.keyWidth > 0)
                                    IconButton(
                                      tooltip: 'Reset 1U width to Auto',
                                      visualDensity: VisualDensity.compact,
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 28,
                                        minHeight: 28,
                                      ),
                                      icon: const Icon(
                                        Icons.refresh_rounded,
                                        size: 16,
                                      ),
                                      onPressed: () =>
                                          setState(() => o.keyWidth = 0),
                                    ),
                                  SizedBox(
                                    width: 52,
                                    child: Text(
                                      o.keyWidth > 0
                                          ? '${o.keyWidth.round()} px'
                                          : 'Auto',
                                      textAlign: TextAlign.end,
                                      style: TextStyle(color: mint),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            slider(
                              'Key padding',
                              o.padding,
                              0,
                              8,
                              ' px',
                              (v) => o.padding = v,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Text(
                                  'Keyboard width',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Drag panel edge to resize',
                                    textAlign: TextAlign.end,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            for (int side = 0; side < 2; side++) ...[
                              Row(
                                children: [
                                  SizedBox(
                                    width: 64,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          side == 0 ? 'Left' : 'Right',
                                          style: const TextStyle(fontSize: 13),
                                        ),
                                        if (o.maxPanelWidths[side] > 0 &&
                                            !const {
                                              360,
                                              420,
                                              480,
                                              540,
                                              600,
                                            }.contains(
                                              o.maxPanelWidths[side].round(),
                                            ))
                                          Text(
                                            '${o.maxPanelWidths[side].round()} px',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: mint,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  Expanded(
                                    child: Wrap(
                                      spacing: 5,
                                      runSpacing: 5,
                                      children: [
                                        for (final width in [
                                          0.0,
                                          360.0,
                                          420.0,
                                          480.0,
                                          540.0,
                                          600.0,
                                        ])
                                          ChoiceChip(
                                            visualDensity:
                                                VisualDensity.compact,
                                            label: Text(
                                              width == 0
                                                  ? 'Auto'
                                                  : '${width.round()}',
                                            ),
                                            selected:
                                                o.maxPanelWidths[side] == width,
                                            onSelected: (_) => setState(
                                              () => o.maxPanelWidths[side] =
                                                  width,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (side == 0) const SizedBox(height: 8),
                            ],
                            const SizedBox(height: 6),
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
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                sectionCard(
                  icon: Icons.graphic_eq_rounded,
                  title: 'Feedback',
                  children: [
                    toggle('Key popups', o.popups, (v) => o.popups = v),
                    toggle('Key sound', o.sound, (v) => o.sound = v),
                    if (o.sound)
                      Container(
                        margin: const EdgeInsets.only(top: 4, bottom: 6),
                        padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
                        decoration: BoxDecoration(
                          color: insetBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Sound profile',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final profile in SoundProfile.values)
                                  Tooltip(
                                    message: profile.characteristic,
                                    child: ChoiceChip(
                                      visualDensity: VisualDensity.compact,
                                      label: Text(profile.label),
                                      selected: o.soundProfile == profile,
                                      onSelected: (_) {
                                        setState(
                                          () => o.soundProfile = profile,
                                        );
                                        emit([], soundOnly: true);
                                      },
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${o.soundProfile.label}: ${o.soundProfile.characteristic}',
                              style: TextStyle(
                                fontSize: 12,
                                color: scheme.onSurfaceVariant,
                              ),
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
                        ),
                      ),
                    toggle(
                      'Keep Bluetooth audio active',
                      o.keepAudioActive,
                      (v) {
                        o.keepAudioActive = v;
                        bridge.invokeMethod('keepAudioActive', v);
                      },
                      description:
                          'Plays silence while the keyboard is shown. This can reduce the delay after your PC goes quiet and keep key sounds as consistent as when music is playing.',
                    ),
                    toggle('Controller vibration', o.vibration, (v) {
                      o.vibration = v;
                      if (v) emit([], vibrationOnly: true);
                    }),
                    if (o.vibration)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: insetBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: slider(
                          'Strength',
                          o.strength,
                          1,
                          100,
                          '%',
                          (v) => o.strength = v,
                          onEnd: () => emit([], vibrationOnly: true),
                        ),
                      ),
                  ],
                ),
                sectionCard(
                  icon: Icons.tune_rounded,
                  title: 'System',
                  children: [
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
                        contentPadding: const EdgeInsets.only(left: 16),
                        dense: true,
                        title: const Text(
                          'Start minimized to tray',
                          style: TextStyle(fontSize: 14.5),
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
                            onPressed: startupBusy
                                ? null
                                : () => updateStartup(),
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
                        style: TextStyle(color: scheme.error),
                      ),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const SizedBox(
                          height: 44,
                          child: Align(
                            widthFactor: 1,
                            child: Text('Show or hide'),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => setState(() {
                            draft = o.hotkeyModifiers;
                            shortcutError = null;
                            choosingShortcut = true;
                          }),
                          icon: const Icon(Icons.keyboard_rounded, size: 18),
                          label: Text(o.shortcutLabel),
                        ),
                      ],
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
                      icon: const Icon(Icons.restore, size: 18),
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
