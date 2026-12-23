// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import 'flywheel_test_support.dart';

Widget _app({
  double sideScale = 1,
  double sideOpacity = 0.15,
  int visibleSlots = 2,
  String suffix = '',
  FlywheelItemBuilder<String>? builder,
}) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: FlywheelCarousel<String>(
        items: const ['A', 'B', 'C', 'D', 'E', 'F', 'G'],
        sideScale: sideScale,
        sideOpacity: sideOpacity,
        visibleSlots: visibleSlots,
        itemBuilder:
            builder ?? (context, item, selected) => SizedBox.expand(child: Text('$item$suffix')),
      ),
    ),
  ),
);

double _scaleOf(WidgetTester tester, String text) {
  final m = tester.renderObject<RenderBox>(find.text(text)).getTransformTo(null).storage;
  return Offset(m[0], m[1]).distance;
}

double _opacityOf(WidgetTester tester, int offset) {
  const base = 7 * 5000;
  Layer? layer = tester.renderObject(find.byKey(ValueKey<int>(base + offset))).debugLayer;
  while (layer != null && layer is! OpacityLayer) {
    layer = layer.parent;
  }
  return layer == null ? 1 : (layer as OpacityLayer).alpha! / 255;
}

void main() {
  testWidgets('M2: sideScale and sideOpacity apply from 1.5 slots out', (tester) async {
    await tester.pumpWidget(_app(sideScale: 0.5, sideOpacity: 0.8));
    expect(_scaleOf(tester, 'A'), closeTo(1, 1e-6));
    expect(_scaleOf(tester, 'B'), lessThan(1));
    expect(_scaleOf(tester, 'B'), greaterThan(0.5));
    expect(_scaleOf(tester, 'C'), closeTo(0.5, 1e-6));
    expect(_opacityOf(tester, 1), greaterThan(0.8));
    // Two slots out: sideOpacity times the edge fade (0.5).
    expect(_opacityOf(tester, 2), closeTo(0.4, 0.01));
  });

  testWidgets('M2: sideOpacity holds up to the last slot', (tester) async {
    await tester.pumpWidget(_app(visibleSlots: 4, sideOpacity: 1));
    for (final distance in [1, 2, 3]) {
      expect(_opacityOf(tester, distance), 1, reason: 'distance $distance');
    }
    expect(_opacityOf(tester, 4), closeTo(0.5, 0.01));
  });

  testWidgets('M2: the default opacities are unchanged', (tester) async {
    await tester.pumpWidget(_app());
    expect(_opacityOf(tester, 0), 1);
    // One slot: 1 - easeIn(2/3) * 0.85. Two slots: 0.15 times the edge fade.
    expect(_opacityOf(tester, 1), closeTo(1 - Curves.easeIn.transform(1 / 1.5) * 0.85, 0.005));
    expect(_opacityOf(tester, 2), closeTo(0.075, 0.005));
  });

  test('M2: ranges are asserted', () {
    for (final make in [
      () => _app(sideScale: 0),
      () => _app(sideScale: 1.1),
      () => _app(sideOpacity: -0.1),
      () => _app(sideOpacity: 1.1),
    ]) {
      expect(make, throwsAssertionError);
    }
  });

  testWidgets('P1: a crossing builds at most three cards', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      _app(
        builder: (context, item, selected) {
          calls++;
          return Text(item);
        },
      ),
    );
    final pages = pageControllerOf(tester);
    final extent = pages.position.viewportDimension * 0.65;
    for (var i = 0; i < 4; i++) {
      calls = 0;
      pages.jumpTo(pages.offset + extent);
      await tester.pump();
      expect(calls, lessThanOrEqualTo(3));
      expect(calls, greaterThan(0));
    }
  });

  testWidgets('P1: parent rebuilds and inherited changes reach cached cards', (tester) async {
    await tester.pumpWidget(_app(suffix: '1'));
    await tester.pumpWidget(_app(suffix: '2'));
    expect(find.text('A2'), findsOneWidget);
    expect(find.textContaining('1'), findsNothing);

    Widget themed(Color color) => Theme(
      data: ThemeData(primaryColor: color),
      child: const _Same(),
    );
    await tester.pumpWidget(MaterialApp(home: themed(const Color(0xFF000001))));
    await tester.pumpWidget(MaterialApp(home: themed(const Color(0xFF000002))));
    await tester.pumpAndSettle();
    expect(find.text('A 2'), findsOneWidget);
  });

  testWidgets('P2: a crossing does not rebuild the PageView', (tester) async {
    await tester.pumpWidget(_app());
    final view = tester.widget<PageView>(find.byType(PageView));
    view.controller!.jumpTo(view.controller!.offset + 800);
    await tester.pump();
    expect(identical(tester.widget<PageView>(find.byType(PageView)), view), isTrue);
  });

  testWidgets('M4: the indicator colour animates unless motion is reduced', (tester) async {
    Widget card(bool selected, {bool reduce = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: FlywheelItemCard(
          leading: const SizedBox(),
          title: 't',
          selected: selected,
          activeIndicatorColor: const Color(0xFFFF0000),
          inactiveIndicatorColor: const Color(0xFF0000FF),
        ),
      ),
    );
    Color color() {
      final box = tester.widget<DecoratedBox>(
        find.descendant(of: find.byType(FlywheelItemCard), matching: find.byType(DecoratedBox)),
      );
      return (box.decoration as BoxDecoration).color!;
    }

    await tester.pumpWidget(card(false));
    await tester.pumpWidget(card(true));
    await tester.pump(const Duration(milliseconds: 100));
    expect(color(), isNot(const Color(0xFFFF0000)));
    expect(color(), isNot(const Color(0xFF0000FF)));
    await tester.pumpAndSettle();
    expect(color(), const Color(0xFFFF0000));

    await tester.pumpWidget(card(false, reduce: true));
    await tester.pump();
    expect(color(), const Color(0xFF0000FF));
  });
}

/// Never rebuilt by its parent, so only the card's own dependency can.
class _Same extends StatelessWidget {
  const _Same();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: FlywheelCarousel<String>(
      items: const ['A'],
      itemBuilder: (context, item, selected) =>
          Text('$item ${Theme.of(context).primaryColor.toARGB32() & 0xF}'),
    ),
  );
}
