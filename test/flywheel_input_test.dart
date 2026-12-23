import 'package:flutter/gestures.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flywheel_test_support.dart';

const _center = Offset(195, 100);

Future<void> _scroll(
  WidgetTester tester,
  Offset delta, {
  PointerDeviceKind kind = PointerDeviceKind.mouse,
  int ms = 0,
}) async {
  await tester.sendEventToBinding(
    PointerScrollEvent(
      position: _center,
      scrollDelta: delta,
      kind: kind,
      timeStamp: Duration(milliseconds: ms),
    ),
  );
}

void main() {
  testWidgets('R12: the wheel can be dragged with a mouse', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(carouselApp());
    final pages = pageControllerOf(tester);
    final start = pages.page!;
    await tester.dragFrom(_center, const Offset(-250, 0), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(pages.page, greaterThan(start));
  });

  testWidgets('R13: one mouse wheel notch moves one item', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(carouselApp());
    final pages = pageControllerOf(tester);
    final start = pages.page!;
    await _scroll(tester, const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(pages.page, start + 1);
    await _scroll(tester, const Offset(-100, 0));
    await _scroll(tester, const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(pages.page, start - 1);
  });

  testWidgets('R13: small mouse deltas add up like a trackpad', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(carouselApp());
    final pages = pageControllerOf(tester);
    final start = pages.page!;
    for (var i = 0; i < 12; i++) {
      await _scroll(tester, const Offset(30, 0), ms: i * 8);
    }
    await tester.pumpAndSettle();
    expect(pages.page, start + 2);
  });

  testWidgets('R13: shift + vertical wheel moves; a plain one does not', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(carouselApp());
    final pages = pageControllerOf(tester);
    final start = pages.page!;
    await _scroll(tester, const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(pages.page, start);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await _scroll(tester, const Offset(0, 100));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    expect(pages.page, start + 1);
  });

  testWidgets('R13: a trackpad moves one item per half page, reset when idle', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(carouselApp());
    final pages = pageControllerOf(tester);
    final start = pages.page!;
    const half = 390 * 0.65 / 2;
    const pad = PointerDeviceKind.trackpad;
    await _scroll(tester, const Offset(half * 0.6, 0), kind: pad);
    await tester.pumpAndSettle();
    expect(pages.page, start);
    // Idle for more than 200 ms: the first swipe is forgotten.
    await _scroll(tester, const Offset(half * 0.6, 0), kind: pad, ms: 500);
    await tester.pumpAndSettle();
    expect(pages.page, start);
    await _scroll(tester, const Offset(half * 0.6, 0), kind: pad, ms: 550);
    await tester.pumpAndSettle();
    expect(pages.page, start + 1);
  });

  testWidgets('R13: at a non-loop end an ancestor gets the scroll', (tester) async {
    usePhoneSurface(tester);
    var outer = 0;
    await tester.pumpWidget(
      Listener(
        onPointerSignal: (event) =>
            GestureBinding.instance.pointerSignalResolver.register(event, (_) => outer++),
        child: carouselApp(loop: false),
      ),
    );
    await _scroll(tester, const Offset(-100, 0));
    expect(outer, 1);
    await _scroll(tester, const Offset(100, 0));
    await tester.pumpAndSettle();
    expect(outer, 1);
    expect(pageControllerOf(tester).page, 1);
  });

  testWidgets('M1: non-loop ends rubber-band on every platform', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(carouselApp(loop: false));
    final gesture = await tester.startGesture(_center);
    await gesture.moveBy(const Offset(60, 0));
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    expect(pageControllerOf(tester).offset, lessThan(0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(pageControllerOf(tester).offset, closeTo(0, 0.5));
  }, variant: TargetPlatformVariant.only(TargetPlatform.android));

  testWidgets('a parent rebuild mid-drag or mid-animation keeps the wheel moving', (tester) async {
    usePhoneSurface(tester);
    await tester.pumpWidget(carouselApp());
    final pages = pageControllerOf(tester);
    final start = pages.page!;
    final gesture = await tester.startGesture(_center);
    await gesture.moveBy(const Offset(-40, 0));
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pumpWidget(carouselApp(onIndexChanged: (_) {}));
    final mid = pages.page!;
    await gesture.moveBy(const Offset(-200, 0));
    await tester.pump();
    expect(pages.page, greaterThan(mid));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(pages.page, greaterThan(start));

    final from = pages.page!;
    await _scroll(tester, const Offset(100, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(carouselApp());
    await tester.pumpAndSettle();
    expect(pages.page, from + 1);
  });
}
