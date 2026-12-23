import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import 'flywheel_test_support.dart';

void main() {
  late FlywheelCarouselController controller;
  late List<int> settled;

  setUp(() {
    controller = FlywheelCarouselController();
    settled = [];
  });
  tearDown(() => controller.dispose());

  Widget app({List<String> items = testItems, bool disableAnimations = false}) => MediaQuery(
    data: MediaQueryData(disableAnimations: disableAnimations),
    child: MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: FlywheelCarousel<String>(
            items: items,
            controller: controller,
            onSettled: settled.add,
            itemBuilder: (context, item, selected) => Center(child: Text(item)),
          ),
        ),
      ),
    ),
  );

  testWidgets('R17: fires once at rest for animation, jump, drag and fling', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(settled, isEmpty, reason: 'not on first build');

    unawaited(controller.animateToItem(2));
    await tester.pumpAndSettle();
    expect(settled, [2], reason: 'item 1 was only passed');

    controller.jumpToItem(4);
    await tester.pumpAndSettle();
    expect(settled, [2, 4]);

    await tester.drag(find.byType(PageView), const Offset(-520, 0));
    await tester.pumpAndSettle();
    expect(settled, hasLength(3));
    expect(settled.last, controller.index);

    await tester.fling(find.byType(PageView), const Offset(-200, 0), 2500);
    await tester.pumpAndSettle();
    expect(settled.length, lessThanOrEqualTo(4));
    expect(settled.last, controller.index);
  });

  testWidgets('R17: a finger holding the wheel mid-page is not rest', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(app());
    await tester.fling(find.byType(PageView), const Offset(-200, 0), 1500);
    await tester.pump(const Duration(milliseconds: 100));
    final page = pageControllerOf(tester).page!;
    expect((page - page.round()).abs(), greaterThan(0.02));
    final gesture = await tester.startGesture(const Offset(195, 100));
    await tester.pump(const Duration(seconds: 1));
    expect(settled, isEmpty);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(settled, [controller.index]);
  });

  testWidgets('R17: reduced motion and a shrunk list settle too', (tester) async {
    await tester.pumpWidget(app(disableAnimations: true));
    unawaited(controller.animateToItem(4));
    await tester.pumpAndSettle();
    expect(settled, [4]);
    await tester.pumpWidget(app(items: const ['A', 'B'], disableAnimations: true));
    await tester.pumpAndSettle();
    expect(settled, [4, 1]);
  });
}
