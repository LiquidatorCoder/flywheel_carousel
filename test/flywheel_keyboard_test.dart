// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import 'flywheel_test_support.dart';

Widget _app({
  bool autofocus = true,
  bool loop = true,
  bool keyboardNavigation = true,
  FocusNode? focusNode,
  Decoration? focusDecoration,
  TextDirection direction = TextDirection.ltr,
  String Function(int, int)? positionLabel,
}) => MaterialApp(
  home: Directionality(
    textDirection: direction,
    child: Scaffold(
      body: Align(
        alignment: Alignment.topLeft,
        child: FlywheelCarousel<String>(
          items: testItems,
          loop: loop,
          autofocus: autofocus,
          keyboardNavigation: keyboardNavigation,
          focusNode: focusNode,
          focusDecoration: focusDecoration,
          semanticLabel: 'Colours',
          semanticPositionLabel: positionLabel,
          itemBuilder: (context, item, selected) => Center(child: Text(item)),
        ),
      ),
    ),
  ),
);

Future<double> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
  return pageControllerOf(tester).page!;
}

void main() {
  testWidgets('R14: the position label can be replaced', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(positionLabel: (i, n) => 'Element ${i + 1} von $n'));
    final data = find.semantics.byLabel(RegExp('^Colours')).evaluate().single.getSemanticsData();
    expect(data.value, 'Element 1 von 5');
    expect(data.increasedValue, 'Element 2 von 5');
    handle.dispose();
  });

  testWidgets('R16: arrows step, Home and End jump to the ends', (tester) async {
    await tester.pumpWidget(_app(loop: false));
    await tester.pump();
    expect(await _press(tester, LogicalKeyboardKey.arrowRight), 1);
    expect(await _press(tester, LogicalKeyboardKey.end), 4);
    expect(await _press(tester, LogicalKeyboardKey.arrowLeft), 3);
    expect(await _press(tester, LogicalKeyboardKey.home), 0);
  });

  testWidgets('R16: arrows are mirrored in RTL', (tester) async {
    await tester.pumpWidget(_app(direction: TextDirection.rtl, loop: false));
    await tester.pump();
    expect(await _press(tester, LogicalKeyboardKey.arrowLeft), 1);
    expect(await _press(tester, LogicalKeyboardKey.arrowRight), 0);
  });

  testWidgets('R16: at a non-loop end the arrow is left for others', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(loop: false, focusNode: node));
    await tester.pump();
    expect(await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight), isTrue);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    await _press(tester, LogicalKeyboardKey.home);
    node.requestFocus();
    await tester.pump();
    final other = <LogicalKeyboardKey>[];
    bool record(KeyEvent e) {
      other.add(e.logicalKey);
      return false;
    }

    HardwareKeyboard.instance.addHandler(record);
    addTearDown(() => HardwareKeyboard.instance.removeHandler(record));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
    expect(pageControllerOf(tester).page, 0);
    expect(node.hasPrimaryFocus, isTrue);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
  });

  testWidgets('R16: the focus ring shows only for keyboard-style focus', (tester) async {
    const ring = BoxDecoration(color: Color(0x11000000));
    final node = FocusNode();
    addTearDown(node.dispose);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic);
    final finder = find.byWidgetPredicate((w) => w is DecoratedBox && w.decoration == ring);
    await tester.pumpWidget(_app(autofocus: false, focusNode: node, focusDecoration: ring));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);
    expect(finder, findsNothing);
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(finder, findsOneWidget);
    expect(tester.getCenter(finder).dx, tester.getCenter(find.text('A')).dx);
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
    await tester.pumpAndSettle();
    expect(finder, findsNothing);
  });

  testWidgets('R16: tapping does not take focus, and it can be turned off', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(_app(autofocus: false, focusNode: node));
    await tester.tapAt(tester.getCenter(find.text('A')));
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);

    await tester.pumpWidget(_app(focusNode: node, keyboardNavigation: false));
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(node.hasFocus, isFalse);
  });
}
