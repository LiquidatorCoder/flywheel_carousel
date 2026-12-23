// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flywheel_carousel_example/demos/playground_demo.dart';
import 'package:flywheel_carousel_example/main.dart';

void main() {
  const sizes = [Size(320, 568), Size(390, 844), Size(844, 390), Size(1280, 800)];

  for (final size in sizes) {
    for (final scale in const [1.0, 2.0]) {
      for (final brightness in Brightness.values) {
        final name = '${size.width.toInt()}x${size.height.toInt()} x$scale ${brightness.name}';
        testWidgets('every tab lays out at $name', (tester) async {
          tester.view
            ..physicalSize = size
            ..devicePixelRatio = 1;
          tester.platformDispatcher
            ..textScaleFactorTestValue = scale
            ..platformBrightnessTestValue = brightness;
          addTearDown(tester.view.reset);
          addTearDown(tester.platformDispatcher.clearAllTestValues);

          await tester.pumpWidget(const FlywheelExampleApp());
          await tester.pumpAndSettle();
          final tabs = DefaultTabController.of(tester.element(find.byType(TabBarView)));
          for (var i = 0; i < tabs.length; i++) {
            tabs.animateTo(i);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'tab $i');
            // Paint what is below the fold too.
            final scrollable = find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            );
            if (scrollable.hitTestable().evaluate().isNotEmpty) {
              await tester.drag(scrollable.hitTestable().first, const Offset(0, -2000));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull, reason: 'tab $i, scrolled');
            }
          }
        });
      }
    }
  }

  // An iPhone with its status bar, home indicator and, on its side, the cutout.
  const padded = [
    (Size(390, 844), FakeViewPadding(top: 59, bottom: 34)),
    (Size(844, 390), FakeViewPadding(left: 59, right: 59, bottom: 21)),
  ];

  Future<void> pumpPadded(WidgetTester tester, Size size, FakeViewPadding padding) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1
      ..padding = padding
      ..viewPadding = padding;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FlywheelExampleApp());
    await tester.pumpAndSettle();
  }

  for (final (size, padding) in padded) {
    testWidgets('every tab lays out with insets at ${size.width.toInt()} wide', (tester) async {
      await pumpPadded(tester, size, padding);
      final tabs = DefaultTabController.of(tester.element(find.byType(TabBarView)));
      for (var i = 0; i < tabs.length; i++) {
        tabs.animateTo(i);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'tab $i');
      }
    });
  }

  testWidgets('the Records tint runs to the screen edges', (tester) async {
    await pumpPadded(tester, const Size(390, 844), const FakeViewPadding(top: 59, bottom: 34));
    final tint = tester.getRect(find.byKey(const ValueKey('records-tint')));
    expect((tint.left, tint.right, tint.bottom), (0, 390, 844));
  });

  testWidgets('the last Playground control scrolls clear of the inset', (tester) async {
    await pumpPadded(tester, const Size(390, 844), const FakeViewPadding(top: 59, bottom: 34));
    await tester.tap(find.text('Playground'));
    await tester.pumpAndSettle();
    final list = find.byKey(const ValueKey('playground-controls'));
    expect(tester.getRect(list).bottom, 844);
    await tester.drag(list, const Offset(0, -3000));
    await tester.pumpAndSettle();
    final last = find.widgetWithText(SwitchListTile, Toggle.values.last.param);
    expect(tester.getRect(last).bottom, lessThanOrEqualTo(844 - 34));
  });

  test('playground code names only what differs from the defaults', () {
    final knobs = {for (final k in Knob.values) k: k.initial};
    final toggles = {for (final t in Toggle.values) t: true};
    const unchanged =
        'FlywheelCarousel(\n'
        '  items: items,\n'
        '  itemBuilder: (context, item, isSelected) => Text(item),\n'
        ')';
    expect(playgroundSnippet(knobs, toggles), unchanged);

    knobs[Knob.angularStep] = 0.5;
    knobs[Knob.wheelRadius] = 400;
    toggles[Toggle.loop] = false;
    expect(
      playgroundSnippet(knobs, toggles),
      'FlywheelCarousel(\n'
      '  items: items,\n'
      '  itemBuilder: (context, item, isSelected) => Text(item),\n'
      '  angularStep: 0.5,\n'
      '  wheelRadius: 400,\n'
      '  loop: false,\n'
      ')',
    );
  });
}
