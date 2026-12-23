// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import 'flywheel_test_support.dart';

Widget _rtlApp({ValueChanged<int>? onItemTap}) => MaterialApp(
  home: Directionality(
    textDirection: TextDirection.rtl,
    child: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: FlywheelCarousel<String>(
          items: testItems,
          onItemTap: onItemTap,
          itemBuilder: (context, item, selected) => Center(child: Text(item)),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('R1: in RTL later items sit on the left and follow the finger', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(_rtlApp());
    expect(tester.getCenter(find.text('B')).dx, lessThan(tester.getCenter(find.text('A')).dx));

    final gesture = await tester.startGesture(tester.getCenter(find.text('A')));
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    final before = tester.getCenter(find.text('A')).dx;
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    expect(tester.getCenter(find.text('A')).dx, greaterThan(before));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('R1: RTL hit-testing matches what is painted', (tester) async {
    usePhoneSurface(tester);
    final taps = <int>[];
    await tester.pumpWidget(_rtlApp(onItemTap: taps.add));
    final size = tester.getSize(find.byType(FlywheelCarousel<String>));
    final right = rightNeighbourPoint(tester);
    await tester.tapAt(Offset(size.width - right.dx, right.dy));
    await tester.pumpAndSettle();
    expect(taps, [1]);
    expect(find.text('B'), findsOneWidget);
    expect(tester.getCenter(find.text('B')).dx, closeTo(size.width / 2, 0.5));
  });
}
