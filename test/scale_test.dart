import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_keys/main.dart';
import 'package:twin_keys/options.dart';

void main() {
  testWidgets('Wrapped feedback labels stay within their toggle rows', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(bridge, (call) async => true);
    final options = Options();
    await tester.pumpWidget(TwinKeys(options: options));
    await tester.tap(find.byTooltip('Settings').first);
    await tester.pumpAndSettle();
    final label = find.text('Controller vibration');
    await tester.scrollUntilVisible(label, 160);
    await tester.pumpAndSettle();
    final row = find.ancestor(of: label, matching: find.byType(SwitchListTile));
    expect(
      tester.getRect(label).bottom,
      lessThanOrEqualTo(tester.getRect(row).bottom),
    );
    await tester.scrollUntilVisible(find.text(options.shortcutLabel), 120);
    await tester.pumpAndSettle();
    await tester.tap(find.text(options.shortcutLabel));
    await tester.pumpAndSettle();
    expect(find.byType(SegmentedButton<HotkeyModifier>), findsOneWidget);
  });
}
