// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:road_pro/hold_to_talk.dart';

void main() {
  testWidgets('Press, release, cancellation and timeout close the microphone', (tester) async {
    final calls = <bool>[];
    const key = ValueKey('talk');
    Widget screen(bool enabled) => MaterialApp(home: Center(child: RoadProHoldToTalk(
      enabled: enabled, onHold: calls.add,
      child: const SizedBox(key: key, width: 100, height: 100),
    )));
    await tester.pumpWidget(screen(true));
    final center = tester.getCenter(find.byKey(key));
    final first = await tester.startGesture(center);
    expect(calls, [true]);
    await first.up();
    expect(calls, [true, false]);
    final second = await tester.startGesture(center);
    await second.cancel();
    expect(calls, [true, false, true, false]);
    final third = await tester.startGesture(center);
    await tester.pump(const Duration(seconds: 45));
    expect(calls, [true, false, true, false, true, false]);
    await third.up();
    final fourth = await tester.startGesture(center);
    await tester.pumpWidget(screen(false));
    expect(calls, [true, false, true, false, true, false, true, false]);
    await fourth.up();
    await tester.tap(find.byKey(key));
    expect(calls.length, 8);
  });
}
