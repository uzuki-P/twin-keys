import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_keys/main.dart';
import 'package:twin_keys/options.dart';

void main() {
  final sent = <List<int>>[];
  setUp(() {
    sent.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(bridge, (call) async {
          if (call.method == 'press') sent.add(List<int>.from(call.arguments));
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
    final options = Options()..uniform = true;
    await tester.pumpWidget(TwinKeys(options: options));
    final left = find.text('a'), right = find.text('p');
    final start = tester.getCenter(left), fixed = tester.getCenter(right);
    final drag =
        tester.getCenter(find.byTooltip('Settings').first) +
        const Offset(96, 0);
    final pointer = await tester.startGesture(drag);
    await pointer.moveBy(const Offset(0, -40));
    await pointer.moveBy(const Offset(0, -80));
    await tester.pump();
    expect(tester.getCenter(left).dy, lessThan(start.dy));
    expect(tester.getCenter(right), fixed);
    await pointer.cancel();
    Size size(Finder child) => tester.getSize(
      find.ancestor(of: child, matching: find.byType(AnimatedContainer)).first,
    );
    expect(size(left), size(find.byIcon(Icons.space_bar_rounded).first));
    await tester.tap(find.byTooltip('Settings').last);
    await tester.pumpAndSettle();
    expect(find.text('Opacity'), findsOneWidget);
  });
}
