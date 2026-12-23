// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

void main() {
  testWidgets('M3: each card reads its live distance from the centre', (tester) async {
    var builds = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FlywheelCarousel<String>(
            items: const ['A', 'B', 'C', 'D', 'E'],
            itemBuilder: (context, item, selected) {
              builds++;
              return ValueListenableBuilder<double>(
                valueListenable: FlywheelItemOffset.of(context),
                builder: (context, t, _) => Text('$item ${t.toStringAsFixed(2)}'),
              );
            },
          ),
        ),
      ),
    );
    expect(find.text('A 0.00'), findsOneWidget);
    expect(find.text('B 1.00'), findsOneWidget);
    expect(find.text('E -1.00'), findsOneWidget);

    final pages = tester.widget<PageView>(find.byType(PageView)).controller!;
    builds = 0;
    pages.jumpTo(pages.offset + 0.25 * pages.position.viewportDimension * 0.65);
    await tester.pump();
    expect(find.text('A -0.25'), findsOneWidget);
    expect(find.text('B 0.75'), findsOneWidget);
    expect(builds, 0);
  });

  testWidgets('M3: maybeOf is null outside a card', (tester) async {
    late BuildContext outside;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          outside = context;
          return const SizedBox();
        },
      ),
    );
    expect(FlywheelItemOffset.maybeOf(outside), isNull);
  });
}
