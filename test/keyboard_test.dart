import 'package:twin_keys/custom_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_keys/keycap_3d.dart';
import 'package:twin_keys/main.dart';
import 'package:twin_keys/options.dart';

void main() {
  final previews = <String?>[];
  final popupEvents = <List<Object?>>[];
  final audioSettings = <bool>[];
  final frames = <List<int>>[];
  final holds = <List<int>>[];
  final sent = <List<int>>[];
  final rawSent = <List<int>>[];
  final shortcuts = <List<int>>[];
  bool allowShortcut = true;
  bool allowPress = true;
  bool tray = false;
  bool startup = false, allowStartup = true, blocked = false;
  setUp(() {
    shortcuts.clear();
    tray = false;
    startup = false;
    allowStartup = true;
    blocked = false;
    allowShortcut = true;
    allowPress = true;
    holds.clear();
    sent.clear();
    rawSent.clear();
    audioSettings.clear();
    frames.clear();
    previews.clear();
    popupEvents.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(bridge, (call) async {
          if (call.method == 'version') return '0.1.29+29';
          if (call.method == 'startWithWindows') {
            if (!allowStartup) return null;
            if (call.arguments != null) {
              tray = call.arguments == 'tray';
              startup = tray || call.arguments == true;
            }
            if (tray) return 'tray';
            if (blocked && startup) return 'blocked';
            return startup;
          }
          if (call.method == 'shortcut') {
            shortcuts.add(List<int>.from(call.arguments));
            return allowShortcut;
          }
          if (call.method == 'preview') {
            previews.add(call.arguments as String?);
          }
          if (call.method == 'popups') {
            popupEvents.add(List<Object?>.from(call.arguments as List));
          }
          if (call.method == 'keepAudioActive') {
            audioSettings.add(call.arguments as bool);
          }
          if (call.method == 'frame') {
            frames.add(List<int>.from(call.arguments));
          }
          if (call.method == 'hold') holds.add(List<int>.from(call.arguments));
          if (call.method == 'press') {
            final args = List<int>.from(call.arguments);
            expect(args.length, greaterThanOrEqualTo(4));
            expect(args[2], inInclusiveRange(0, SoundProfile.values.length - 1));
            expect(args[3], inInclusiveRange(-4, 4));
            rawSent.add(args);
            sent.add([args[0], args[1], ...args.sublist(4)]);
            return allowPress;
          }
          return true;
        });
  });
  testWidgets(
    'Shift crosses the split, repeat stops on release and Fn sends F12',
    (tester) async {
      await tester.pumpWidget(TwinKeys(options: Options()));
      await tester.tap(find.text('Shift').first);
      await tester.pump();
      final touch = await tester.startGesture(tester.getCenter(find.text('P')));
      expect(sent, [
        [0, 0, 16, 80],
      ]);
      await tester.pump(const Duration(milliseconds: 419));
      expect(sent.length, 1);
      await tester.pump(const Duration(milliseconds: 66));
      expect(sent.length, 3);
      await touch.up();
      await tester.pump(const Duration(seconds: 1));
      expect(sent.length, 3);
      await tester.tap(find.text('Fn'));
      await tester.pump();
      await tester.tap(find.text('F12'));
      expect(sent.last, [0, 0, 123]);
    },
  );
  testWidgets('Panels move independently and 1U makes Space letter-sized', (
    tester,
  ) async {
    final options = Options.load('{"uniform":true}');
    await tester.pumpWidget(TwinKeys(options: options));
    final left = find.text('a'), right = find.text('p');
    final start = tester.getCenter(left), fixed = tester.getCenter(right);
    final drag = tester.getCenter(find.byKey(const ValueKey('panel-drag-0')));
    final pointer = await tester.startGesture(drag);
    await pointer.moveBy(const Offset(0, -40));
    await pointer.moveBy(const Offset(0, -80));
    await tester.pump();
    expect(tester.getCenter(left).dy, closeTo(start.dy - 120, .01));
    expect(tester.getCenter(right), fixed);
    await pointer.cancel();
    Size size(Finder child) => tester.getSize(
      find
          .ancestor(
            of: child,
            matching: find.byWidgetPredicate(
              (w) => w is Keycap3D || w is AnimatedContainer,
            ),
          )
          .first,
    );
    expect(size(left), size(find.byIcon(Icons.space_bar_rounded).first));
    await tester.tap(find.byTooltip('Settings').last);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Opacity'), 100);
    expect(find.text('Opacity'), findsOneWidget);
  });

  testWidgets('Growing keys keeps both panels reachable', (tester) async {
    final options = Options()..unit = 34;
    options.positions[0] = const Offset(.2, 1);
    options.positions[1] = const Offset(.8, 1);
    await tester.pumpWidget(TwinKeys(options: options));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    options.unit = 90;
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(
      tester.getCenter(find.text('5')).dx,
      lessThan(tester.getCenter(find.text('6')).dx),
    );
  });
  testWidgets('Releasing a held Shift changes subsequent repeats', (
    tester,
  ) async {
    await tester.pumpWidget(TwinKeys(options: Options()));
    final shift = await tester.startGesture(
      tester.getCenter(find.text('Shift').first),
      pointer: 21,
    );
    final key = await tester.startGesture(
      tester.getCenter(find.text('h')),
      pointer: 22,
    );
    await shift.up();
    await tester.pump(const Duration(milliseconds: 430));
    await key.up();
    expect(sent, [
      [0, 0, 16, 72],
      [0, 0, 72],
    ]);
  });

  testWidgets(
    'Zero opacity keeps both panels interactive and Settings visible',
    (tester) async {
      final options = Options()
        ..opacity = 0
        ..vibration = true
        ..sound = true
        ..interval = 100
        ..delay = 250;
      await tester.pumpWidget(TwinKeys(options: options));
      expect(frames.last.first, 1);
      expect(frames.last.length, 10);
      final touch = await tester.startGesture(tester.getCenter(find.text('a')));
      await tester.pump(const Duration(milliseconds: 349));
      expect(sent, [
        [100, 35, 65],
        [100, 35, 65],
      ]);
      await tester.pump(const Duration(milliseconds: 1));
      expect(sent.length, 3);
      await touch.cancel();
      await tester.pump(const Duration(milliseconds: 500));
      expect(sent.length, 3);
      await tester.tap(find.byTooltip('Settings').first);
      await tester.pumpAndSettle();
      expect(frames.last.first, 255);
      await tester.scrollUntilVisible(find.text('0%'), 100);
      expect(find.text('0%'), findsOneWidget);
      expect(Options.load(previews.last).opacity, 0);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(frames.last.first, 1);
      expect(frames.last.length, 10);
      expect(options.opacity, 0);
    },
  );

  testWidgets(
    'Blocked Caps preserves labels and successful typing clears warnings',
    (tester) async {
      await tester.pumpWidget(TwinKeys(options: Options()));
      allowPress = false;
      await tester.tap(find.text('Caps'));
      await tester.pumpAndSettle();
      expect(find.text('Windows blocked input.'), findsNWidgets(2));
      shortcuts.clear();
      allowShortcut = true;
      allowPress = true;
      await tester.tap(find.text('a'));
      await tester.pumpAndSettle();
      expect(find.text('Windows blocked input.'), findsNothing);
    },
  );
  testWidgets('All shortcut choices fit inside Settings at full HD', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final options = Options()..shortcut = 0;
    await tester.pumpWidget(TwinKeys(options: options));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Off'), 150);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Off'));
    await tester.pumpAndSettle();
    final f = frames.last;
    final card = Rect.fromLTRB(
      f[2].toDouble(),
      f[3].toDouble(),
      f[4].toDouble(),
      f[5].toDouble(),
    );
    for (final label in ['A', 'Z', 'Turn shortcut off']) {
      expect(card.contains(tester.getCenter(find.text(label))), isTrue);
    }
    await tester.tap(find.text('Z'));
    await tester.pumpAndSettle();
    expect(options.shortcut, 90);
  });

  testWidgets('Bluetooth audio stays independent of key sounds', (tester) async {
    final options = Options.load('{}');
    await tester.pumpWidget(TwinKeys(options: options));
    expect(audioSettings, [false]);
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    final toggle = find.text('Keep Bluetooth audio active');
    await tester.scrollUntilVisible(toggle, 120);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(audioSettings, [false, true]);
    expect(options.sound, isFalse);
    final restored = Options.load(options.snapshot());
    expect(restored.keepAudioActive, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(TwinKeys(options: restored));
    expect(audioSettings, [false, true, true]);
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(toggle, 120);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(audioSettings.last, isFalse);
  });

  testWidgets('Live settings keep both halves visible with aligned arrows', (
    tester,
  ) async {
    await tester.pumpWidget(TwinKeys(options: Options()));
    final up = tester.getCenter(find.byIcon(Icons.arrow_upward));
    final down = tester.getCenter(find.byIcon(Icons.arrow_downward));
    expect(up.dx, closeTo(down.dx, 0.1));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    expect(find.text('a'), findsOneWidget);
    expect(find.text('p'), findsOneWidget);
    expect(frames.last.length, 14);
  });

  testWidgets('Character popup survives quick taps, then clears', (
    tester,
  ) async {
    final o = Options();
    await tester.pumpWidget(TwinKeys(options: o));
    await tester.tap(find.text('a'));
    await tester.pump();
    expect(find.text('a'), findsNWidgets(2));
    await tester.pump(const Duration(milliseconds: 135));
    expect(find.text('a'), findsOneWidget);
    o.popups = false;
    await tester.tap(find.text('a'));
    await tester.pump();
    expect(find.text('a'), findsOneWidget);
  });
  testWidgets('Appearance changes live, strength reaches the Windows channel', (
    tester,
  ) async {
    final o = Options()
      ..vibration = true
      ..strength = 80;
    await tester.pumpWidget(TwinKeys(options: o));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    for (final name in ['Dark', 'Light', 'Auto']) {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
      expect(o.appearance.name, name.toLowerCase());
      expect(
        Theme.of(tester.element(find.text('p'))).brightness,
        name == 'Dark' ? Brightness.dark : Brightness.light,
      );
    }
    await tester.tap(find.text('p'));
    expect(sent.last, [0, 80, 80]);
    await tester.pumpAndSettle();
  });

  testWidgets(
    '1U arrows and maximum size stay clear of settings on handheld displays',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final o = Options.load('{"uniform":true}')..unit = 90;
      await tester.pumpWidget(TwinKeys(options: o));
      await tester.tap(find.byTooltip('Settings').first);
      for (final size in [
        const Size(1280, 672),
        const Size(853, 432),
        const Size(1920, 1080),
      ]) {
        tester.view.physicalSize = size;
        await tester.pumpAndSettle();
        final frame = frames.last;
        expect(frame[5], lessThan(frame[7]));
        expect(
          tester.getCenter(find.byIcon(Icons.arrow_upward)).dx,
          closeTo(tester.getCenter(find.byIcon(Icons.arrow_downward)).dx, 0.1),
        );
        expect(tester.getCenter(find.text('p')).dy, lessThan(size.height));
      }
    },
  );

  testWidgets('Wide Shift preserves letter proportions beside the arrows', (
    tester,
  ) async {
    await tester.pumpWidget(TwinKeys(options: Options()));
    double width(Finder label) => tester
        .getSize(
          find
              .ancestor(
                of: label,
                matching: find.byWidgetPredicate(
                  (w) => w is Keycap3D || w is AnimatedContainer,
                ),
              )
              .first,
        )
        .width;
    expect(
      width(find.text('Shift').last),
      closeTo(width(find.text('Shift').first), .1),
    );
    expect(
      width(find.text('n')),
      lessThanOrEqualTo(1.2 * width(find.text('y')) + .1),
    );
    expect(width(find.text('/')), closeTo(width(find.text('n')), .1));
  });
  testWidgets('Vibration samples stay silent while regular keys still click', (
    tester,
  ) async {
    final options = Options()..sound = true;
    await tester.pumpWidget(TwinKeys(options: options));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Controller vibration'), 120);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Controller vibration'));
    await tester.pumpAndSettle();
    expect(sent.last, [0, 35]);
    await tester.scrollUntilVisible(find.text('Strength'), 70);
    await tester.tap(find.byType(Slider).last);
    await tester.pumpAndSettle();
    expect(sent.length, 2);
    expect(sent.last, [0, options.strength.round()]);
    await tester.tap(find.text('a'));
    expect(sent.last, [100, options.strength.round(), 65]);
    await tester.pumpAndSettle();
  });

  testWidgets(
    'Partial opacity keeps the controls opaque and sends a separate preview',
    (tester) async {
      final o = Options()
        ..opacity = 32
        ..volume = 42;
      await tester.pumpWidget(TwinKeys(options: o));
      expect(frames.last.first, 82);
      await tester.tap(find.byTooltip('Settings').first);
      await tester.pumpAndSettle();
      expect(frames.last.length, 6);
      expect(frames.last.first, 255);
      expect(Options.load(previews.last).opacity, 32);
      expect(Options.load(previews.last).volume, 42);
      expect(
        tester.getTopLeft(find.byType(SegmentedButton<Appearance>)).dy -
            tester.getBottomLeft(find.byType(FilledButton)).dy,
        greaterThanOrEqualTo(10),
      );
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(previews.last, isNull);
      expect(frames.last.first, 82);
    },
  );
  testWidgets(
    'Volume changes only key audio, and the sample does not vibrate',
    (tester) async {
      final o = Options()
        ..volume = 24
        ..sound = true
        ..vibration = true;
      await tester.pumpWidget(TwinKeys(options: o));
      await tester.tap(find.text('a'));
      expect(sent.last, [24, 35, 65]);
      await tester.tap(find.byTooltip('Settings').first);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text('Volume'), 90);
      await tester.pumpAndSettle();
      final row = find
          .ancestor(of: find.text('Volume'), matching: find.byType(Row))
          .first;
      final slider = find.descendant(of: row, matching: find.byType(Slider));
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();
      await tester.tap(slider);
      await tester.pumpAndSettle();
      expect(sent.last, [50, 0]);
      await tester.tap(find.text('p'));
      expect(sent.last, [50, 35, 80]);
      await tester.pumpAndSettle();
    },
  );

  test(
    'Default shortcut migrates while custom letters and Off survive upgrades',
    () {
      expect(Options().shortcutLabel, 'Ctrl + Alt + Shift + K');
      expect(
        Options.load('{"shortcut":75}').shortcutLabel,
        'Ctrl + Alt + Shift + K',
      );
      expect(Options.load('{"shortcut":72}').shortcutLabel, 'Ctrl + Alt + H');
      expect(Options.load('{"shortcut":0}').shortcutLabel, 'Off');
      expect(
        Options.load(
          '{"shortcut":75,"modifiers":["ctrl","ctrl","bad"]}',
        ).hotkeyModifiers.length,
        3,
      );
    },
  );
  testWidgets(
    'Two modifier minimum, conflict rollback, and same letter remapping',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final o = Options();
      await tester.pumpWidget(TwinKeys(options: o));
      expect(shortcuts.single, [75, 7]);
      await tester.tap(find.byTooltip('Settings').first);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(o.shortcutLabel), 150);
      await tester.pumpAndSettle();
      await tester.tap(find.text(o.shortcutLabel));
      await tester.pumpAndSettle();
      Future<void> press(String label) async {
        await tester.tap(find.text(label).first);
        await tester.pumpAndSettle();
      }

      await press('Shift');
      await press('Ctrl');
      expect(
        find.text('Keep at least two modifiers selected.'),
        findsOneWidget,
      );
      allowShortcut = false;
      await press('K');
      expect(shortcuts.last, [75, 3]);
      expect(o.shortcutLabel, 'Ctrl + Alt + Shift + K');
      allowShortcut = true;
      await press('Win');
      await press('K');
      expect(shortcuts.last, [75, 11]);
      expect(Options.load(o.snapshot()).shortcutLabel, 'Ctrl + Alt + Win + K');
    },
  );

  testWidgets(
    'Opening from scrolled settings reveals all modifiers immediately',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 752);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final o = Options();
      await tester.pumpWidget(TwinKeys(options: o));
      await tester.tap(find.byTooltip('Settings').first);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.text(o.shortcutLabel), 150);
      await tester.pumpAndSettle();
      await tester.tap(find.text(o.shortcutLabel));
      await tester.pumpAndSettle();
      final picker = find.byType(SegmentedButton<HotkeyModifier>);
      expect(
        tester.getTopLeft(picker).dy,
        greaterThanOrEqualTo(tester.getTopLeft(find.byType(ListView)).dy),
      );
    },
  );

  testWidgets('Startup conflict preserves saved shortcut and permits retry', (
    tester,
  ) async {
    allowShortcut = false;
    final o = Options.load('{"shortcut":72}');
    await tester.pumpWidget(TwinKeys(options: o));
    await tester.pumpAndSettle();
    expect(Options.load(o.snapshot()).shortcutLabel, 'Ctrl + Alt + H');
    allowShortcut = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(shortcuts, [
      [72, 3],
      [72, 3],
    ]);
    expect(find.text('Retry'), findsNothing);
  });

  testWidgets('Start with Windows reflects the OS and handles denied changes', (
    tester,
  ) async {
    startup = true;
    await tester.pumpWidget(TwinKeys(options: Options()));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    final title = find.text('Start with Windows');
    await tester.scrollUntilVisible(title, 120);
    await tester.pumpAndSettle();
    final tile = find.ancestor(
      of: title,
      matching: find.byType(SwitchListTile),
    );
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(startup, isFalse);
    allowStartup = false;
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(tile).value, isFalse);
    expect(find.textContaining('Could not access'), findsOneWidget);
  });

  testWidgets('Startup read can be retried after transient failure', (
    tester,
  ) async {
    allowStartup = false;
    await tester.pumpWidget(TwinKeys(options: Options()));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    final title = find.text('Start with Windows');
    await tester.scrollUntilVisible(title, 120);
    await tester.pumpAndSettle();
    allowStartup = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(startup, isTrue);
  });

  testWidgets('Windows startup block remains visible until rechecked', (
    tester,
  ) async {
    startup = true;
    blocked = true;
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TwinKeys(options: Options()));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    final check = find.text('Check again');
    await tester.scrollUntilVisible(
      find.textContaining('Start with Windows is disabled'),
      120,
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Start with Windows is disabled'),
      findsOneWidget,
    );
    expect(find.text('Start with Windows'), findsNothing);
    blocked = false;
    await tester.tap(check);
    await tester.pumpAndSettle();
    final tile = find.ancestor(
      of: find.text('Start with Windows'),
      matching: find.byType(SwitchListTile),
    );
    expect(tester.widget<SwitchListTile>(tile).value, isTrue);
  });

  testWidgets(
    'Tray option follows startup and can switch back to visible launch',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(TwinKeys(options: Options()));
      await tester.tap(find.byTooltip('Settings').first);
      await tester.pumpAndSettle();
      final main = find.text('Start with Windows');
      final mode = find.text('Start minimized to tray');
      await tester.scrollUntilVisible(main, 120);
      await tester.pumpAndSettle();
      expect(mode, findsNothing);
      await tester.tap(main);
      await tester.pumpAndSettle();
      await tester.ensureVisible(mode);
      await tester.pumpAndSettle();
      await tester.tap(mode);
      await tester.pumpAndSettle();
      expect(tray, isTrue);
      await tester.tap(mode);
      await tester.pumpAndSettle();
      expect(tray, isFalse);
      expect(startup, isTrue);
    },
  );
  testWidgets(
    'Live 125 and 100 percent transitions preserve drag and clipping',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1020);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final o = Options();
      await tester.pumpWidget(TwinKeys(options: o));
      for (final scale in [1.0, 1.25, 1.0]) {
        tester.view.devicePixelRatio = scale;
        await tester.pumpAndSettle();
        final start = tester.getCenter(
          find.byKey(const ValueKey('panel-drag-0')),
        );
        final pointer = await tester.startGesture(start);
        for (int i = 0; i < 10; i++) {
          await pointer.moveBy(const Offset(4, -3));
        }
        await tester.pump();
        await pointer.up();
        final end = tester.getCenter(
          find.byKey(const ValueKey('panel-drag-0')),
        );
        expect((end - start - const Offset(40, -30)).distance, lessThan(.01));
        expect(frames.last[8], (1920 - 8 * scale).round());
        expect(frames.last[9], (1020 - 8 * scale).round());
        expect(
          frames.last[2],
          (8 * scale +
                  o.positions.first.dx * (1920 - scale * (32 + 7 * o.unit)))
              .round(),
        );
      }
    },
  );

  testWidgets('Raw toggle is shared and sends Ctrl down immediately, then up', (
    tester,
  ) async {
    final o = Options();
    await tester.pumpWidget(TwinKeys(options: o));
    final toggle = find.byTooltip('Raw modifiers');
    expect(toggle, findsNWidgets(2));
    await tester.tap(toggle.last);
    await tester.pumpAndSettle();
    expect(Options.load(o.snapshot()).rawModifiers, isTrue);
    final pointer = await tester.startGesture(
      tester.getCenter(find.text('Ctrl').first),
    );
    expect(holds.single, [17]);
    await tester.pump(const Duration(milliseconds: 500));
    await pointer.up();
    expect(holds.last, isEmpty);
    await tester.tap(find.text('p'));
    expect(sent.last, [0, 0, 80]);
    await tester.tap(toggle.first);
    expect(o.rawModifiers, isFalse);
  });

  testWidgets('Off keeps long taps one-shot without pressing Ctrl in Windows', (
    tester,
  ) async {
    await tester.pumpWidget(TwinKeys(options: Options()));
    await tester.longPress(find.text('Ctrl').first);
    expect(holds, isEmpty);
    await tester.tap(find.text('p'));
    await tester.tap(find.text('p'));
    expect(sent, [
      [0, 0, 17, 80],
      [0, 0, 80],
    ]);
  });

  testWidgets('Raw holds release on cancellation, toggle and Settings', (
    tester,
  ) async {
    final o = Options()..rawModifiers = true;
    await tester.pumpWidget(TwinKeys(options: o));
    final alt = await tester.startGesture(
      tester.getCenter(find.text('Alt').first),
    );
    expect(holds.last, [18]);
    await alt.cancel();
    expect(holds.last, isEmpty);
    final ctrl = await tester.startGesture(
      tester.getCenter(find.text('Ctrl').first),
    );
    expect(holds.last, [17]);
    await tester.tap(find.byTooltip('Raw modifiers').last);
    await tester.pumpAndSettle();
    expect(holds.last, isEmpty);
    await ctrl.up();
    await tester.tap(find.byTooltip('Raw modifiers').first);
    await tester.pumpAndSettle();
    final shift = await tester.startGesture(
      tester.getCenter(find.text('Shift').first),
    );
    expect(holds.last, [16]);
    await tester.tap(find.byTooltip('Settings').last);
    await tester.pumpAndSettle();
    expect(holds.last, isEmpty);
    await shift.up();
  });
  testWidgets('Copying Standard preserves arrow and modifier positions', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 752);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final o = Options();
    await tester.pumpWidget(TwinKeys(options: o));
    Rect r(String t) => t == '↑'
        ? tester.getRect(find.byIcon(Icons.arrow_upward))
        : t == '←'
        ? tester.getRect(find.byIcon(Icons.arrow_back))
        : tester.getRect(find.text(t).last);
    final before = [
      r('↑'),
      r('Shift'),
      r('Ctrl'),
      r('←'),
      tester.getRect(find.byIcon(Icons.arrow_downward)),
    ];
    o.layouts.add(KeyLayout.standard('Custom'));
    o.selectedLayout = 0;
    await tester.pumpWidget(TwinKeys(key: UniqueKey(), options: o));
    await tester.pumpAndSettle();
    final after = [
      r('↑'),
      r('Shift'),
      r('Ctrl'),
      r('←'),
      tester.getRect(find.byIcon(Icons.arrow_downward)),
    ];
    expect(after, before);
  });

  testWidgets(
    'Resizing Space and Q preserves arrow alignment and Tab proportions',
    (tester) async {
      final layout = KeyLayout.standard('Custom');
      layout.widths[1][4][0] = 2.5;
      layout.widths[0][1][1] = 1.25;
      final o = Options()
        ..layouts.add(layout)
        ..selectedLayout = 0;
      await tester.pumpWidget(TwinKeys(options: o));
      expect(
        tester.getCenter(find.byIcon(Icons.arrow_downward)).dx,
        closeTo(tester.getCenter(find.byIcon(Icons.arrow_upward)).dx, .01),
      );
      double width(String t) => tester
          .getSize(
            find
                .ancestor(
                  of: find.text(t),
                  matching: find.byWidgetPredicate(
                    (w) => w is Keycap3D || w is AnimatedContainer,
                  ),
                )
                .first,
          )
          .width;
      expect(width('Tab'), greaterThan(width('w') * 1.4));
    },
  );

  testWidgets('Sound profiles show characteristics, persist, and preview', (
    tester,
  ) async {
    final o = Options()
      ..sound = true
      ..volume = 72
      ..vibration = true;
    await tester.pumpWidget(TwinKeys(options: o));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Sound profile'), 120);
    await tester.pumpAndSettle();
    final reaperChip = find.widgetWithText(ChoiceChip, 'Leobog Reaper').last;
    await tester.scrollUntilVisible(reaperChip, 120);
    await tester.ensureVisible(reaperChip);
    await tester.pumpAndSettle();
    for (final name in ['Holy Panda', 'Ink Black', 'Alpaca', 'Leobog Reaper']) {
      expect(find.text(name), findsWidgets);
    }
    await tester.tap(reaperChip);
    await tester.pumpAndSettle();
    expect(o.soundProfile, SoundProfile.reaper);
    expect(
      find.text('Leobog Reaper: Deep modern marbly thock'),
      findsOneWidget,
    );
    expect(rawSent.last[0], 72);
    expect(rawSent.last[1], 0);
    expect(rawSent.last[2], SoundProfile.reaper.index);
    expect(rawSent.last[3], inInclusiveRange(-4, 4));
    expect(rawSent.last.length, 4);
    expect(Options.load(o.snapshot()).soundProfile, SoundProfile.reaper);
  });

  testWidgets('Keyboard width shares one 1U scale across left and right halves', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 752);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Size keySize(String label) => tester.getSize(
      find
          .ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate(
              (w) => w is Keycap3D || w is AnimatedContainer,
            ),
          )
          .first,
    );

    final baseline = Options();
    await tester.pumpWidget(TwinKeys(options: baseline));
    final leftBefore = keySize('z');
    final rightBefore = keySize('y');
    expect(leftBefore.width, closeTo(rightBefore.width, .1));

    final independent = Options()
      ..keyWidth = 44
      ..maxPanelWidths[0] = 360
      ..maxPanelWidths[1] = 480;
    await tester.pumpWidget(TwinKeys(options: independent));
    final leftPanelIndep = tester.getSize(
      find.byKey(const ValueKey('panel-frame-0')),
    );
    final rightPanelIndep = tester.getSize(
      find.byKey(const ValueKey('panel-frame-1')),
    );
    expect(leftPanelIndep.width, closeTo(360, .1));
    expect(rightPanelIndep.width, closeTo(480, .1));
    expect(keySize('y').height, closeTo(rightBefore.height, .1));

    final fixed420 = Options()
      ..keyWidth = 44
      ..maxPanelWidths[0] = 420
      ..maxPanelWidths[1] = 480;
    final custom = KeyLayout.standard('Custom 1.25U');
    // Left row 2: Caps (Auto) + A S D F G (5 x 1.25U)
    for (int k = 1; k < custom.panels[0][2].length; k++) {
      custom.widths[0][2][k] = 1.25;
    }
    custom.widths[1][2][1] = 1.25; // J on right
    fixed420.layouts.add(custom);
    fixed420.selectedLayout = 0;
    await tester.pumpWidget(TwinKeys(options: fixed420));
    final left125 = keySize('a');
    final right125 = keySize('j');
    final capsAuto = keySize('Caps');
    expect(
      tester.getSize(find.byKey(const ValueKey('panel-frame-0'))).width,
      closeTo(420, .1),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('panel-frame-1'))).width,
      closeTo(480, .1),
    );
    expect(left125.width, closeTo(44 * 1.25, .1));
    expect(right125.width, closeTo(44 * 1.25, .1));
    // Caps (Auto) expands to fill the remaining pixel width of the 420 px panel.
    expect(capsAuto.width, closeTo((420 - 16) - 5 * left125.width, .5));

    // Dragging the left panel edge in editing mode resizes only the left panel.
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const ValueKey('panel-resize-0')), const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(fixed420.maxPanelWidths[0], closeTo(460, 1));
    expect(fixed420.maxPanelWidths[1], closeTo(480, 1));
    expect(keySize('a').width, closeTo(44 * 1.25, .1));
    expect(keySize('j').width, closeTo(44 * 1.25, .1));

    expect(
      Options.load('{"maxWidth0":360,"maxWidth1":480,"keyWidth":46}').keyWidth,
      46,
    );
    expect(
      Options.load('{"maxWidth0":360,"maxWidth1":480}').maxPanelWidths,
      [360.0, 480.0],
    );
    expect(Options.load('{"maxWidth":480}').maxPanelWidths, [480.0, 480.0]);
  });

  testWidgets('Settings fine-tuning uses progressive disclosure with summary', (
    tester,
  ) async {
    final o = Options()..appearance = Appearance.dark;
    await tester.pumpWidget(TwinKeys(options: o));
    BoxDecoration? panelForeground(int side) => tester
        .widget<Container>(find.byKey(ValueKey('panel-frame-$side')))
        .foregroundDecoration as BoxDecoration?;
    expect(panelForeground(0), isNull);
    expect(panelForeground(1), isNull);
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    expect(panelForeground(0)?.border, isNotNull);
    expect(panelForeground(1)?.border, isNotNull);
    expect(find.text('v0.1.29+29'), findsOneWidget);
    final versionColor = tester
        .widget<Text>(find.text('v0.1.29+29'))
        .style!
        .color!;
    // In dark mode, secondary foreground text must stay bright and legible.
    expect(versionColor.computeLuminance(), greaterThan(0.4));
    final disclosure = find.text('Fine-tune width, padding & repeat');
    await tester.scrollUntilVisible(disclosure, 120);
    await tester.ensureVisible(disclosure);
    await tester.pumpAndSettle();
    expect(
      find.text('Padding 2 px · Width Auto · Repeat 420 / 65 ms'),
      findsOneWidget,
    );
    await tester.tap(disclosure);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Keyboard width'), 100);
    expect(find.text('Keyboard width'), findsOneWidget);
    expect(find.text('Hold delay'), findsOneWidget);
    expect(find.text('Key size'), findsOneWidget);
    expect(find.text('Key height'), findsNothing);
    final width540 = find.widgetWithText(ChoiceChip, '540').first;
    await tester.ensureVisible(width540);
    await tester.pumpAndSettle();
    await tester.tap(width540);
    await tester.pumpAndSettle();
    expect(find.text('Key height'), findsOneWidget);
    expect(find.text('Key size'), findsNothing);
    expect(
      find.text('Padding 2 px · Width 540 / Auto · Repeat 420 / 65 ms'),
      findsOneWidget,
    );
    final autoChip = find.widgetWithText(ChoiceChip, 'Auto').first;
    await tester.ensureVisible(autoChip);
    await tester.pumpAndSettle();
    await tester.tap(autoChip);
    await tester.pumpAndSettle();
    expect(find.text('Key size'), findsOneWidget);
    expect(find.text('Key height'), findsNothing);
  });

  testWidgets('Low opacity sends key popups to 100% opaque native overlay', (
    tester,
  ) async {
    final o = Options()..opacity = 25;
    await tester.pumpWidget(TwinKeys(options: o));
    final gesture = await tester.startGesture(tester.getCenter(find.text('a')));
    await tester.pump();
    expect(popupEvents, isNotEmpty);
    final active = popupEvents.last;
    expect(active, hasLength(1));
    final bubble = active.first as List;
    expect(bubble[8], 'a');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 150));
    expect(popupEvents.last, isEmpty);
  });

  testWidgets(
    'Clipboard and Emoji shortcuts sit beside Raw and send Win+V and Win+.',
    (tester) async {
      tester.view.physicalSize = const Size(853, 432);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final o = Options();
      await tester.pumpWidget(TwinKeys(options: o));
      final raw = find.byTooltip('Raw modifiers');
      final clip = find.byTooltip('Clipboard (Win + V)');
      final emoji = find.byTooltip('Emoji (Win + .)');
      final drag = find.byKey(const ValueKey('panel-drag-0'));
      expect(clip, findsNWidgets(2));
      expect(emoji, findsNWidgets(2));
      expect(
        tester.getCenter(clip.first).dx,
        greaterThan(tester.getCenter(raw.first).dx),
      );
      expect(
        tester.getCenter(emoji.first).dx,
        greaterThan(tester.getCenter(clip.first).dx),
      );
      expect(
        tester.getCenter(drag).dx,
        greaterThan(tester.getCenter(emoji.first).dx),
      );

      // Latching Shift before tapping Clipboard should clear Shift and send clean Win+V.
      await tester.tap(find.text('Shift').first);
      await tester.pump();
      await tester.tap(clip.first);
      await tester.pump();
      expect(sent.last, [0, 0, 91, 86]);

      // Tapping Emoji sends Win+.
      await tester.tap(emoji.last);
      await tester.pump();
      expect(sent.last, [0, 0, 91, 190]);

      // Raw held modifier is released before emitting Clipboard/Emoji.
      await tester.tap(raw.first);
      await tester.pumpAndSettle();
      final ctrl = await tester.startGesture(
        tester.getCenter(find.text('Ctrl').first),
      );
      expect(holds.last, [17]);
      await tester.tap(emoji.first);
      await tester.pump();
      expect(holds.last, isEmpty);
      expect(sent.last, [0, 0, 91, 190]);
      await ctrl.up();

      // Hidden while editing settings.
      await tester.tap(find.byTooltip('Settings').first);
      await tester.pumpAndSettle();
      expect(clip, findsNothing);
      expect(emoji, findsNothing);
    },
  );

  testWidgets(
    'Fn+V, Fn+. and custom Clip/Emoji keys emit chords without repeating',
    (tester) async {
      final layout = KeyLayout.standard('Quick');
      layout.panels[0][0][0] = 'Clip';
      layout.panels[1][0][0] = 'Emoji';
      final parsed = KeyLayout.parse(layout.toJson());
      expect(parsed.panels[0][0][0], 'Clip');
      expect(parsed.panels[1][0][0], 'Emoji');

      final o = Options()
        ..layouts.add(parsed)
        ..selectedLayout = 0;
      await tester.pumpWidget(TwinKeys(options: o));

      // Tap custom Clip key and hold past repeat delay: should emit once.
      final clipKey = find.byIcon(Icons.content_paste_rounded).at(1);
      final holdClip = await tester.startGesture(tester.getCenter(clipKey));
      await tester.pump(const Duration(milliseconds: 600));
      await holdClip.up();
      expect(sent, [
        [0, 0, 91, 86],
      ]);

      // Tap custom Emoji key.
      sent.clear();
      await tester.tap(find.byIcon(Icons.emoji_emotions_outlined).last);
      await tester.pump();
      expect(sent, [
        [0, 0, 91, 190],
      ]);

      // Fn + V -> Clipboard, Fn + . -> Emoji.
      sent.clear();
      await tester.tap(find.text('Fn'));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.content_paste_rounded).at(2));
      await tester.pump();
      expect(sent.last, [0, 0, 91, 86]);

      await tester.tap(find.text('Fn'));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.emoji_emotions_outlined).last);
      await tester.pump();
      expect(sent.last, [0, 0, 91, 190]);
    },
  );
}
