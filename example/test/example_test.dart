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
