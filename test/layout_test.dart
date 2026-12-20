import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_keys/main.dart';
import 'package:twin_keys/custom_layout.dart';
import 'package:twin_keys/options.dart';

void main() {
  test(
    'Validate layout file before applying unsupported keys and oversized rows',
    () {
      final original = KeyLayout.standard('My layout');
      for (final name in ['a\u202eb', 'a\x7fb', 'a\u2066b']) {
        expect(
          () => KeyLayout.parse(original.copy(name).toJson()),
          throwsFormatException,
        );
      }
      final changed = original.copy('Other');
      changed.panels.first.first[0] = 'F13';
      expect(() => KeyLayout.parse(changed.toJson()), throwsFormatException);
      expect(original.panels.first.first.first, 'Esc');
      changed.panels.first.first[0] = 'Esc';
      changed.panels.first.first.add('F2');
      expect(() => KeyLayout.parse(changed.toJson()), throwsFormatException);
      changed.panels.first.first.clear();
      expect(() => KeyLayout.parse(changed.toJson()), throwsFormatException);
      expect(() => KeyLayout.parse({'version': 3}), throwsFormatException);
    },
  );

  test('Migration avoids duplicate 1U names', () {
    final o = Options()..layouts.add(KeyLayout.standard('1U'));
    final migrated = Options.load(
      o.snapshot().replaceFirst('{', '{"uniform":true,'),
    );
    expect(migrated.layout!.name, '1U 2');
  });

  test('Legacy layouts and width constraints', () {
    final layout = KeyLayout.standard('Test');
    final old = layout.toJson()
      ..remove('widths')
      ..['version'] = 1;
    expect(KeyLayout.parse(old).widths[0][0].first, isNull);
    final copy = layout.copy('Copy');
    for (final width in [.5, 1.1, 3.25, double.infinity]) {
      copy.widths[0][0][0] = width;
      expect(() => KeyLayout.parse(copy.toJson()), throwsFormatException);
    }
    expect(layout.widths[0][0].first, isNull);
    final migrated = Options.load('{"uniform":true}');
    expect(Options.load(migrated.snapshot()).layout!.widths[1][4].last, 1);
    expect(migrated.snapshot(), isNot(contains('uniform')));
  });

  test(
    'Shared widths respect each row and impossible swaps leave the layout intact',
    () {
      final l = KeyLayout.standard('Demo');
      l.widths[0][1][0] = 3;
      expect(l.groupLimit({(0, 1, 1), (0, 1, 2), (1, 4, 1)}), 1.75);
      // 5 x 1.25U keys on left still leave up to 2.75U for modifier keys.
      final customLeft = KeyLayout.standard('Custom Left');
      for (int r = 1; r <= 3; r++) {
        for (int k = 1; k < customLeft.panels[0][r].length; k++) {
          customLeft.widths[0][r][k] = 1.25;
        }
      }
      expect(
        customLeft.groupLimit({(0, 1, 0), (0, 2, 0), (0, 3, 0)}),
        2.75,
      );
      expect(l.canSwap((0, 1, 0), (1, 1, 0)), isTrue);
      l.widths[1][1][1] = 1;
      expect(l.canSwap((0, 1, 0), (1, 1, 0)), isFalse);
      l.swap((0, 1, 0), (1, 1, 0));
      expect(l.panels[0][1].first, 'Tab');
      expect(l.canSwap((0, 1, 0), (0, 1, 1)), isTrue);
    },
  );

  testWidgets(
    'Drag across panels and resize multiple keys with grip and slider',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 752);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final o = Options();
      final events = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(bridge, (call) async {
            if (['press', 'hold'].contains(call.method)) {
              events.add(call.method);
            }
            return true;
          });
      await tester.pumpWidget(TwinKeys(options: o));
      Finder key(String s) => find.byKey(ValueKey(s));
      Future<void> tap(Finder f) async {
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap(find.byTooltip('Settings').first);
      await tap(find.text('Layouts'));
      await tap(find.text('New'));
      final q = key('slot-0-1-1'), y = key('slot-1-1-0');
      final unit = tester.getSize(q).height;
      final space = key('slot-1-4-0');
      await tap(space);
      expect(tester.getSize(space).width, closeTo(3.75 * unit, .1));
      await tester.drag(key('resize-1-4-0'), Offset(-unit * .5, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(space).width, closeTo(3.75 * unit, .1));
      expect(find.text('Auto'), findsOneWidget);
      await tap(key('slot-0-1-0'));
      final grip = await tester.startGesture(
        tester.getCenter(key('resize-0-1-0')),
      );
      await grip.moveBy(const Offset(25, 0));
      await tester.pump();
      expect(find.text('Auto'), findsNothing);
      await grip.moveBy(const Offset(-25, 0));
      await grip.up();
      await tester.pumpAndSettle();
      expect(find.text('Auto'), findsOneWidget);
      await tap(q);
      await tester.drag(key('resize-0-1-1'), Offset(unit * .5, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(q).width, closeTo(1.5 * unit, .1));
      await tester.drag(q, tester.getCenter(y) - tester.getCenter(q));
      await tester.pumpAndSettle();
      expect(find.descendant(of: y, matching: find.text('q')), findsOneWidget);
      expect(tester.getSize(y).width, closeTo(1.5 * unit, .1));
      await tap(find.text('Select'));
      await tap(q);
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('Mixed'), findsOneWidget);
      final mixedGrip = await tester.startGesture(
        tester.getCenter(key("resize-1-1-0")),
      );
      await mixedGrip.moveBy(const Offset(-35, 0));
      await tester.pump();
      await mixedGrip.cancel();
      await tester.pumpAndSettle();
      expect(find.text("Mixed"), findsOneWidget);
      await tap(find.byType(Slider));
      expect(tester.getSize(y).width, tester.getSize(q).width);
      await tester.drag(key('resize-1-1-0'), Offset(-unit * 2, 0));
      await tester.pumpAndSettle();
      expect(tester.getSize(y).width, closeTo(3 * unit, .1));
      expect(tester.getSize(q).width, closeTo(3 * unit, .1));
      await tap(find.text('Clear'));
      await tap(find.text('Save'));
      final saved = Options.load(o.snapshot()).layout!;
      expect(saved.panels[0][1][1], 'Y');
      expect(saved.widths[0][1][1], 3);
      expect(saved.widths[1][1][0], 3);
      expect(events, isEmpty);
    },
  );
  testWidgets('Edit keys, export, import and switch to the standard layout', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 752);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final temp = Directory.systemTemp.createTempSync('tk-layout');
    final file = File('${temp.path}/layout.json');
    addTearDown(() => temp.deleteSync(recursive: true));
    final sent = <List<int>>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(bridge, (call) async {
          if (call.method == 'layoutFile') return file.path;
          if (call.method == 'press') sent.add(List<int>.from(call.arguments));
          return true;
        });
    final options = Options()..opacity = 32;
    await tester.pumpWidget(TwinKeys(options: options));
    Future<void> tap(Finder finder) async {
      if (finder.hitTestable().evaluate().isEmpty) {
        await tester.ensureVisible(finder);
      }
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tap(find.byTooltip('Settings').first);
    await tap(find.text('Layouts'));
    await tap(find.text('New'));
    await tap(find.byKey(const ValueKey('slot-0-1-1')));
    final slot = find.byKey(const ValueKey('slot-0-1-1'));
    final unit = tester.getSize(slot).height;
    await tap(find.byType(Slider));
    expect(tester.getSize(slot).width, closeTo(unit * 1.75, .01));
    await tap(find.byTooltip('Reset width to Auto'));
    expect(find.text('Auto'), findsOneWidget);
    await tap(find.byType(Slider));
    await tap(find.byKey(const ValueKey('choose-A')));
    await tap(find.text('Insert'));
    await tap(find.byKey(const ValueKey('choose-B')));
    await tap(find.text('Save'));
    expect(options.layout!.panels[0][1], ['Tab', 'A', 'B', 'W', 'E', 'R', 'T']);
    expect(sent, isEmpty);
    await tap(find.text('Export'));
    expect(KeyLayout.read(file).panels, options.layout!.panels);
    await tap(find.text('Import'));
    expect(options.layouts.length, 2);
    expect(options.layout!.name, 'Custom 2');
    final saved = Options.load(options.snapshot());
    expect(saved.layout!.widths[0][1][1], 1.75);
    expect(saved.layout!.widths[0][1][2], isNull);
    expect(saved.layout!.panels, options.layout!.panels);
    file.writeAsStringSync('{"bad":true}');
    await tap(find.text('Import'));
    expect(options.layouts.length, 2);
    expect(find.textContaining('Invalid layout'), findsOneWidget);
    await tap(find.text('Standard'));
    expect(options.layout, isNull);
    await tap(find.byTooltip('Back to settings'));
    await tap(find.text('Done'));
    expect(find.text('q'), findsOneWidget);
  });
}
