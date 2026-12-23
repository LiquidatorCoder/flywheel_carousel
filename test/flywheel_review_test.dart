import 'dart:async';

import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import 'flywheel_test_support.dart';

/// A carousel whose parameters a test can change in place.
class _Host {
  List<String> items = testItems;
  double width = 390;
  bool loop = true;
  bool selectOnTap = true;
  int initialIndex = 0;
  FocusNode? focusNode;
  final controller = FlywheelCarouselController();
  final changes = <int>[];
  final settled = <int>[];
  final taps = <int>[];
  bool reportTaps = false;
  var ticks = 0;
  ValueChanged<int>? onIndexChanged;
  ValueChanged<int>? onSettled;
  Widget Function(Widget carousel) wrap = (carousel) => carousel;
  late StateSetter _setState;

  void update(VoidCallback change) => _setState(change);

  Future<void> pump(WidgetTester tester) async {
    addTearDown(controller.dispose);
    usePhoneSurface(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              _setState = setState;
              return Align(
                alignment: Alignment.topLeft,
                child: wrap(
                  SizedBox(
                    width: width,
                    child: FlywheelCarousel<String>(
                      items: items,
                      loop: loop,
                      initialIndex: initialIndex,
                      selectOnTap: selectOnTap,
                      focusNode: focusNode,
                      focusDecoration: _ring,
                      controller: controller,
                      onIndexChanged: (i) {
                        changes.add(i);
                        onIndexChanged?.call(i);
                      },
                      onSettled: (i) {
                        settled.add(i);
                        onSettled?.call(i);
                      },
                      onItemTap: reportTaps ? taps.add : null,
                      onTick: () => ticks++,
                      itemBuilder: (context, item, selected) =>
                          Center(child: Text('$item:${selected ? 1 : 0}')),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

const _ring = BoxDecoration(color: Color(0x11000000));

void main() {
  group('F1: non-loop landing', () {
    const pageWidth = 390 * 0.65;
    const physics = FreewheelPhysics(viewportFraction: 0.65, parent: BouncingScrollPhysics());

    int land(int from, double velocity) {
      final metrics = FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: 4 * pageWidth,
        pixels: from * pageWidth,
        viewportDimension: 390,
        axisDirection: AxisDirection.right,
        devicePixelRatio: 1,
      );
      final rest = physics.createBallisticSimulation(metrics, velocity)?.x(100) ?? metrics.pixels;
      expect(rest / pageWidth, closeTo((rest / pageWidth).round(), 0.01), reason: 'v=$velocity');
      return (rest / pageWidth).round();
    }

    test('a harder flick never lands nearer, from any item, either way', () {
      for (var from = 0; from < 5; from++) {
        for (final sign in [1, -1]) {
          if ((from == 4 && sign > 0) || (from == 0 && sign < 0)) continue;
          var previous = from;
          for (var v = 200.0; v <= 6000; v += 100) {
            final page = land(from, sign * v);
            expect((page - previous) * sign, greaterThanOrEqualTo(0), reason: '$from ${sign * v}');
            previous = page;
          }
          expect(previous, sign > 0 ? 4 : 0);
        }
      }
    });
  });

  for (final loop in [true, false]) {
    for (final (from, width) in [(250.0, 390.0), (390.0, 250.0)]) {
      testWidgets(
        'F2: resize from $from to $width during an animation lands on target (loop $loop)',
        (tester) async {
          final host = _Host()
            ..loop = loop
            ..width = from;
          await host.pump(tester);
          var done = false;
          unawaited(host.controller.animateToItem(2).then((_) => done = true));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          host.update(() => host.width = width);
          await tester.pumpAndSettle();
          expect(done, isTrue);
          expect(host.controller.index, 2);
          expect(find.text('C:1'), findsOneWidget);
          expect(pageControllerOf(tester).page! % 5, closeTo(2, 1e-6));
          expect(host.ticks, lessThanOrEqualTo(4));
          expect(host.settled, [2]);
        },
      );
    }
  }

  testWidgets('F3: appending during a fling keeps it going', (tester) async {
    final host = _Host()
      ..loop = false
      ..items = List.generate(3, (i) => '$i');
    host.onIndexChanged = (i) {
      if (host.items.length < 30) {
        host.update(() => host.items = List.generate(host.items.length + 3, (i) => '$i'));
      }
    };
    await host.pump(tester);
    final pages = pageControllerOf(tester);
    await tester.fling(find.byType(PageView), const Offset(-250, 0), 3000);
    await tester.pumpAndSettle();
    expect(pageControllerOf(tester), same(pages));
    expect(host.controller.index, greaterThan(4));
  });

  testWidgets('F3: appending during a drag keeps following the finger', (tester) async {
    final host = _Host()..loop = false;
    await host.pump(tester);
    final gesture = await tester.startGesture(const Offset(300, 100));
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-40, 0));
    host.update(() => host.items = [...testItems, 'F']);
    await tester.pump();
    final before = pageControllerOf(tester).offset;
    await gesture.moveBy(const Offset(-100, 0));
    await tester.pump();
    expect(pageControllerOf(tester).offset, closeTo(before + 100, 1));
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('F3: a list shrinking past the wheel mid-animation stays in range', (tester) async {
    final host = _Host()
      ..loop = false
      ..items = List.generate(10, (i) => '$i')
      ..initialIndex = 8;
    await host.pump(tester);
    unawaited(host.controller.animateToItem(1));
    await tester.pump();
    while (pageControllerOf(tester).page! > 7.2) {
      await tester.pump(const Duration(milliseconds: 4));
    }
    expect(host.controller.index, 7);
    host.changes.clear();

    host.update(() => host.items = List.generate(5, (i) => '$i'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(host.controller.index, lessThan(5));
    while (tester.hasRunningAnimations) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(host.controller.index, lessThan(5));
    }
    await tester.pumpAndSettle();
    expect(host.changes, [4, 3, 2, 1]);
    expect(host.controller.index, 1);
    expect(host.settled, [1]);
    expect(find.text('1:1'), findsOneWidget);
  });

  testWidgets('R1: a jump to an item appended in the same frame is seen', (tester) async {
    final host = _Host()
      ..loop = false
      ..items = ['0', '1', '2']
      ..initialIndex = 2
      ..reportTaps = true;
    await host.pump(tester);
    host.update(() => host.items.add('3'));
    host.controller.jumpToItem(3);
    await tester.pumpAndSettle();
    expect(pageControllerOf(tester).page, 3);
    expect(host.controller.index, 3);
    expect(find.text('3:1'), findsOneWidget);
    expect(host.changes, [3]);
    expect(host.settled, [3]);
    await tester.tapAt(const Offset(195, 100));
    await tester.pumpAndSettle();
    expect(host.taps, [3]);
  });

  testWidgets('R1: growing under a finger held past the end selects the new item', (tester) async {
    final host = _Host()
      ..loop = false
      ..items = ['0', '1', '2']
      ..initialIndex = 2;
    await host.pump(tester);
    final finger = await tester.startGesture(const Offset(370, 100));
    await finger.moveBy(const Offset(-20, 0));
    await finger.moveBy(const Offset(-340, 0));
    await tester.pump();
    expect(pageControllerOf(tester).offset, greaterThan(2.5 * 390 * 0.65));
    host.update(() => host.items = ['0', '1', '2', '3']);
    await tester.pump();
    await tester.pump();
    expect(host.controller.index, 3);
    expect(host.changes, [3]);
    expect(host.settled, isEmpty);
    await finger.up(timeStamp: const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(host.changes, [3]);
    expect(host.settled, [3]);
  });

  for (final (count, speed) in [(4, 4000.0), (3, 6000.0)]) {
    for (final delay in [0, 120]) {
      testWidgets('R2: appending ${delay}ms into the bounce stays at the end ($count items)', (
        tester,
      ) async {
        final host = _Host()
          ..loop = false
          ..items = List.generate(count, (i) => '$i');
        await host.pump(tester);
        await tester.fling(find.byType(PageView), const Offset(-200, 0), speed);
        final position = pageControllerOf(tester).position;
        while (position.pixels <= position.maxScrollExtent + 1) {
          await tester.pump(const Duration(milliseconds: 4));
        }
        await tester.pump(Duration(milliseconds: delay));
        expect(position.pixels, greaterThan(position.maxScrollExtent));
        host.update(() => host.items = List.generate(count + 4, (i) => '$i'));
        await tester.pumpAndSettle();
        expect(host.controller.index, count - 1);
        expect(host.settled, [count - 1]);
      });
    }
  }

  testWidgets('R3: resizing under a finger on a new item is not rest', (tester) async {
    final host = _Host();
    await host.pump(tester);
    final finger = await tester.startGesture(const Offset(300, 100));
    await finger.moveBy(const Offset(-20, 0));
    await finger.moveBy(const Offset(-390 * 0.65, 0));
    await tester.pump();
    host.update(() => host.width = 300);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(host.controller.index, 1);
    expect(host.settled, isEmpty);
    await finger.up(timeStamp: const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(host.settled, [1]);
  });

  test('M1: no fling crawls into the end, and hard ones still bounce', () {
    const physics = FreewheelPhysics(viewportFraction: 0.65, parent: BouncingScrollPhysics());
    final metrics = FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 4 * 390 * 0.65,
      pixels: 0,
      viewportDimension: 390,
      axisDirection: AxisDirection.right,
      devicePixelRatio: 1,
    );
    for (var v = 1500.0; v <= 6000; v += 10) {
      final simulation = physics.createBallisticSimulation(metrics, v)!;
      var time = 0.0;
      while (!simulation.isDone(time) && time < 10) {
        time += 0.01;
      }
      expect(time, lessThan(2), reason: 'v=$v');
    }
    final hard = physics.createBallisticSimulation(metrics, 5000)!;
    expect(
      List.generate(200, (i) => hard.x(i / 100)).reduce((a, b) => a > b ? a : b),
      greaterThan(metrics.maxScrollExtent + 10),
    );
  });

  testWidgets('M2: collapsing mid-animation still ends on the target', (tester) async {
    final host = _Host()..loop = false;
    await host.pump(tester);
    var done = false;
    unawaited(host.controller.animateToItem(3).then((_) => done = true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    host.update(() => host.width = 0);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    host.update(() => host.width = 390);
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(host.controller.index, 3);
    expect(pageControllerOf(tester).page, 3);
    expect(host.settled, [3]);
  });

  testWidgets('M3: within a pixel of an item is rest, and tappable', (tester) async {
    final host = _Host()
      ..width = 60
      ..reportTaps = true;
    await host.pump(tester);
    final pages = pageControllerOf(tester);
    final start = pages.offset;
    final finger = await tester.startGesture(const Offset(50, 100));
    await finger.moveBy(const Offset(-20, 0));
    await finger.moveBy(const Offset(-39.9, 0));
    await finger.up(timeStamp: const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(pages.offset - start, closeTo(39.9, 0.01), reason: 'left 0.9 px off centre');
    expect(host.settled, [1]);
    await tester.tapAt(const Offset(30, 100));
    await tester.pumpAndSettle();
    expect(host.taps, [1]);
  });

  for (final (name, calls, expected)
      in <(String, List<void Function(FlywheelCarouselController)>, int)>[
        ('jumpToItem', [(c) => c.jumpToItem(15)], 15),
        ('a zero duration', [(c) => unawaited(c.animateToItem(15, duration: Duration.zero))], 15),
        ('two jumps', [(c) => c.jumpToItem(15), (c) => c.jumpToItem(12)], 12),
        ('a jump then next', [(c) => c.jumpToItem(15), (c) => unawaited(c.next())], 16),
        ('a jump then previous', [(c) => c.jumpToItem(15), (c) => unawaited(c.previous())], 14),
      ]) {
    testWidgets('R1: $name past the old end, frames after an append', (tester) async {
      final host = _Host()
        ..loop = false
        ..items = List.generate(10, (i) => '$i');
      await host.pump(tester);
      host.update(() => host.items = List.generate(20, (i) => '$i'));
      await tester.pumpAndSettle();
      for (final call in calls) {
        call(host.controller);
      }
      await tester.pumpAndSettle();
      expect(pageControllerOf(tester).page, expected);
      expect(host.controller.index, expected);
      expect(find.text('$expected:1'), findsOneWidget);
      expect(host.settled, [expected]);
      if (!name.contains('then')) {
        expect(host.changes, [expected]);
        expect(host.ticks, 1);
      } else {
        expect(host.changes.first, greaterThan(9), reason: 'the old end is never reported');
        expect(host.changes.last, expected);
      }
    });
  }

  testWidgets('R1: emptying the list right after a jump does not silence the wheel', (
    tester,
  ) async {
    final host = _Host()
      ..loop = false
      ..items = List.generate(10, (i) => '$i');
    await host.pump(tester);
    host.update(() => host.items = List.generate(20, (i) => '$i'));
    await tester.pumpAndSettle();
    host.controller.jumpToItem(15);
    host.update(() => host.items = []);
    await tester.pumpAndSettle();
    host.update(() => host.items = List.generate(20, (i) => '$i'));
    await tester.pumpAndSettle();
    host.changes.clear();
    var start = host.controller.index;
    // Not a drag: starting one would clear the pending jump anyway.
    unawaited(host.controller.next());
    await tester.pumpAndSettle();
    expect(host.controller.index, start + 1);
    expect(host.changes, [start + 1]);
    expect(find.text('${start + 1}:1'), findsOneWidget);

    host.changes.clear();
    start = host.controller.index;
    await tester.drag(find.byType(PageView), const Offset(-270, 0));
    await tester.pumpAndSettle();
    expect(host.controller.index, start + 1);
    expect(host.changes, [start + 1]);
    expect(find.text('${start + 1}:1'), findsOneWidget);
  });

  testWidgets('F4: a surrounding onTap still fires when the carousel has no use for taps', (
    tester,
  ) async {
    var outer = 0;
    final host = _Host()..selectOnTap = false;
    host.wrap = (carousel) => GestureDetector(onTap: () => outer++, child: carousel);
    await host.pump(tester);
    await tester.tapAt(const Offset(195, 100));
    await tester.pumpAndSettle();
    expect(outer, 1);
  });

  for (final how in ['next', 'drag', 'jump']) {
    testWidgets('F5: onSettled can move on from a locked item after a $how', (tester) async {
      final host = _Host();
      host.onSettled = (i) {
        if (i == 1) unawaited(host.controller.animateToItem(2));
      };
      await host.pump(tester);
      switch (how) {
        case 'next':
          unawaited(host.controller.next());
        case 'drag':
          // Released without any speed, one page along.
          final finger = await tester.startGesture(const Offset(300, 100));
          await finger.moveBy(const Offset(-20, 0), timeStamp: const Duration(milliseconds: 10));
          await finger.moveBy(const Offset(-240, 0), timeStamp: const Duration(milliseconds: 20));
          await finger.up(timeStamp: const Duration(seconds: 1));
        case 'jump':
          host.controller.jumpToItem(1);
      }
      await tester.pumpAndSettle();
      expect(host.controller.index, 2);
      expect(host.settled, [1, 2]);
    });
  }

  testWidgets('F6: a refill that changes the selection is reported', (tester) async {
    final host = _Host();
    await host.pump(tester);
    var notified = 0;
    host.controller.addListener(() => notified++);
    host.controller.jumpToItem(3);
    await tester.pumpAndSettle();
    host.update(() => host.items = []);
    await tester.pumpAndSettle();
    host.update(() => host.items = testItems);
    await tester.pumpAndSettle();
    expect(host.changes, [3, 0]);
    expect(host.settled, [3, 0]);
    expect(notified, 2);
  });

  testWidgets('F7: a mostly vertical wheel event scrolls the page behind', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    final host = _Host();
    host.wrap = (carousel) => SizedBox(
      height: 400,
      child: ListView(controller: scroll, children: [carousel, const SizedBox(height: 2000)]),
    );
    await host.pump(tester);
    final pages = pageControllerOf(tester);
    final start = pages.page!;
    await tester.sendEventToBinding(
      const PointerScrollEvent(position: Offset(195, 100), scrollDelta: Offset(3, 100)),
    );
    await tester.pumpAndSettle();
    expect(scroll.offset, 100);
    expect(pages.page, start);
  });

  for (final (name, leading) in [
    ('Expanded', const Expanded(child: SizedBox()) as Widget),
    ('Flexible', const Flexible(child: SizedBox(height: 10))),
    ('Spacer', const Spacer()),
  ]) {
    testWidgets('F8: an $name leading still lays out', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 200,
              height: 200,
              child: FlywheelItemCard(leading: leading, title: 't'),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('t'), findsOneWidget);
    });
  }

  testWidgets('F9: catching a bounce is neither a tap nor rest', (tester) async {
    final host = _Host()
      ..loop = false
      ..initialIndex = 1
      ..reportTaps = true;
    await host.pump(tester);
    final drag = await tester.startGesture(const Offset(20, 100));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(36, 0));
    }
    await drag.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    expect(pageControllerOf(tester).offset, lessThan(-20), reason: 'still bouncing');
    final catcher = await tester.startGesture(const Offset(195, 100));
    await tester.pump(const Duration(milliseconds: 20));
    expect(host.settled, isEmpty);
    await catcher.up();
    await tester.pumpAndSettle();
    expect(host.taps, isEmpty);
    expect(host.settled, [0]);
  });

  testWidgets('F10: a jump at zero width shows once the wheel has room', (tester) async {
    final host = _Host();
    await host.pump(tester);
    host.update(() => host.width = 0);
    await tester.pumpAndSettle();
    host.controller.jumpToItem(2);
    await tester.pumpAndSettle();
    host.update(() => host.width = 390);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(host.controller.index, 2);
    expect(find.text('C:1'), findsOneWidget);
    expect(host.changes, [2]);
    expect(host.settled, [2]);
    // Still deep inside the virtual range, so it can turn backwards.
    expect(pageControllerOf(tester).page, greaterThan(1000));
  });

  testWidgets('F11: swapping the focus node drops the ring', (tester) async {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
    final a = FocusNode();
    final b = FocusNode();
    addTearDown(a.dispose);
    addTearDown(b.dispose);
    final ring = find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration == _ring);
    final host = _Host()..focusNode = a;
    await host.pump(tester);
    a.requestFocus();
    await tester.pumpAndSettle();
    expect(ring, findsOneWidget);
    host.update(() => host.focusNode = b);
    await tester.pumpAndSettle();
    expect(b.hasFocus, isFalse);
    expect(ring, findsNothing);
  });
}
