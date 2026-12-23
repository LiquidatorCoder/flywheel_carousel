import 'dart:math';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import 'flywheel_test_support.dart';

void main() {
  for (final direction in TextDirection.values) {
    for (final atEnd in [false, true]) {
      final name = '${direction.name}, ${atEnd ? 'last' : 'first'} item';
      testWidgets('M1: the end card follows a drag past the end ($name)', (tester) async {
        usePhoneSurface(tester);
        final changes = <int>[];
        final item = atEnd ? 'E' : 'A';
        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: direction,
              child: Scaffold(
                body: Align(
                  alignment: Alignment.topLeft,
                  child: FlywheelCarousel<String>(
                    items: testItems,
                    loop: false,
                    initialIndex: atEnd ? 4 : 0,
                    onIndexChanged: changes.add,
                    itemBuilder: (context, item, selected) => ValueListenableBuilder<double>(
                      valueListenable: FlywheelItemOffset.of(context),
                      builder: (context, t, _) =>
                          Center(child: Text('$item:${selected ? 1 : 0}', semanticsLabel: '$t')),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final card = find.text('$item:1');
        final rest = tester.getCenter(card).dx;
        // Screen direction of a drag that pulls past this end.
        final sign = (atEnd ? -1.0 : 1.0) * (direction == TextDirection.rtl ? -1 : 1);

        final gesture = await tester.startGesture(const Offset(195, 100));
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(Offset(sign * 36, 0));
          await tester.pump();
        }
        final position = pageControllerOf(tester).position;
        final over =
            (position.pixels -
                position.pixels.clamp(position.minScrollExtent, position.maxScrollExtent)) /
            (390 * 0.65);
        expect(over.abs(), greaterThan(0.5));
        final offset = double.parse(tester.widget<Text>(card).semanticsLabel!);
        expect(offset, closeTo(-over, 1e-6));
        expect(tester.getCenter(card).dx - rest, closeTo(sign * 320 * sin(over.abs() * 0.42), 0.5));
        expect(changes, isEmpty);

        await gesture.up();
        await tester.pumpAndSettle();
        expect(tester.getCenter(card).dx, closeTo(rest, 0.5));
      });
    }
  }

  testWidgets('R17: onSettled may setState when a resize ends a fling', (tester) async {
    var width = 390.0;
    var settled = 0;
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: width,
                  child: FlywheelCarousel<String>(
                    items: testItems,
                    onSettled: (_) => setState(() => settled++),
                    itemBuilder: (context, item, selected) => Text(item),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    await tester.fling(find.byType(PageView), const Offset(-200, 0), 2000);
    final pages = pageControllerOf(tester);
    // Mid-fling, at the instant the wheel is over an item it did not start on.
    var page = pages.page!;
    while ((page - page.round()).abs() > 0.008 || page.round() % 5 == 0) {
      await tester.pump(const Duration(milliseconds: 1));
      page = pages.page!;
    }
    expect(pages.position.isScrollingNotifier.value, isTrue);
    expect(settled, 0);
    update(() => width = 0);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(settled, 1);
  });
}
