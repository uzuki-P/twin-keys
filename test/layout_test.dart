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
      final original = KeyLayout.standard('My layout', false);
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
