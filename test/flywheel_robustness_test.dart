import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import 'flywheel_test_support.dart';

Widget _app(Widget child) => MaterialApp(
  home: Scaffold(
    body: Align(alignment: Alignment.topLeft, child: child),
  ),
);

FlywheelCarousel<String> _carousel({
  Key? key,
  List<String> items = testItems,
  int initialIndex = 0,
  bool loop = true,
  double dragCoefficient = 0.35,
  FlywheelCarouselController? controller,
  ValueChanged<int>? onIndexChanged,
  VoidCallback? onTick,
}) => FlywheelCarousel<String>(
  key: key,
  items: items,
  initialIndex: initialIndex,
  loop: loop,
  dragCoefficient: dragCoefficient,
  controller: controller,
  onIndexChanged: onIndexChanged,
  onTick: onTick,
  itemBuilder: (context, item, selected) => Center(child: Text('$item:${selected ? 1 : 0}')),
);

class _BadDrag extends FreewheelPhysics {
  const _BadDrag(this.bad) : super(viewportFraction: 0.65);
  final double bad;

  @override
  double get dragCoefficient => bad;
}

void main() {
  testWidgets('R2: a list mutated in place is noticed', (tester) async {
    final items = ['A', 'B', 'C', 'D', 'E'];
    final changes = <int>[];
    late StateSetter update;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return _carousel(items: items, initialIndex: 4, onIndexChanged: changes.add);
          },
        ),
      ),
    );
    update(() => items.removeLast());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('D:1'), findsOneWidget);
    expect(changes, [3]);
  });

  testWidgets('R3: empty items reserve the height, then fill and empty again', (tester) async {
    final controller = FlywheelCarouselController();
    addTearDown(controller.dispose);
    final changes = <int>[];
    Widget build(List<String> items) => _app(
      _carousel(items: items, initialIndex: 2, controller: controller, onIndexChanged: changes.add),
    );

    await tester.pumpWidget(build(const []));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(FlywheelCarousel<String>)).height, 230);
    expect(find.byType(Text), findsNothing);
    expect(controller.isAttached, isFalse);

    await tester.pumpWidget(build(testItems));
    await tester.pumpAndSettle();
    expect(find.text('C:1'), findsOneWidget);
    expect(controller.index, 2);

    await tester.pumpWidget(build(const []));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(Text), findsNothing);
    expect(controller.isAttached, isFalse);
    expect(changes, isEmpty);
  });

  testWidgets('R4: a controller can move to a carousel with a new key', (tester) async {
    final controller = FlywheelCarouselController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_carousel(key: const Key('a'), controller: controller)));
    await tester.pumpWidget(_app(_carousel(key: const Key('b'), controller: controller)));
    expect(tester.takeException(), isNull);
    expect(controller.isAttached, isTrue);
    unawaited(controller.next());
    await tester.pumpAndSettle();
    expect(controller.index, 1);
  });

  testWidgets('R4: two mounted carousels sharing a controller are reported', (tester) async {
    final controller = FlywheelCarouselController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        Column(
          children: [
            _carousel(controller: controller),
            _carousel(controller: controller),
          ],
        ),
      ),
    );
    expect('${tester.takeException()}', contains('only one'));
  });

  testWidgets('R5: rapid next() presses are not swallowed', (tester) async {
    final controller = FlywheelCarouselController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_carousel(controller: controller)));

    unawaited(controller.next());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 30));
    unawaited(controller.next());
    await tester.pumpAndSettle();
    expect(controller.index, 2);

    unawaited(controller.next());
    unawaited(controller.previous());
    await tester.pumpAndSettle();
    expect(controller.index, 2, reason: 'previous cancels the queued next');
  });

  testWidgets('R5: a drag drops the in-flight target', (tester) async {
    final controller = FlywheelCarouselController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_carousel(controller: controller)));
    unawaited(controller.animateToItem(2));
    await tester.pump();
    final gesture = await tester.startGesture(const Offset(400, 100));
    await gesture.moveBy(const Offset(30, 0));
    await gesture.moveBy(const Offset(-30, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    final rest = controller.index;
    unawaited(controller.next());
    await tester.pumpAndSettle();
    expect(controller.index, (rest + 1) % testItems.length);
  });

  testWidgets('R6: rubber-banding past an end never selects the other end', (tester) async {
    usePhoneSurface(tester);
    final changes = <int>[];
    await tester.pumpWidget(_app(_carousel(loop: false, onIndexChanged: changes.add)));
    final gesture = await tester.startGesture(const Offset(20, 100));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(36, 0));
      await tester.pump();
    }
    final controller = pageControllerOf(tester);
    expect(controller.offset, lessThan(-0.5 * 390 * 0.65), reason: 'past half a page');
    expect(changes, isEmpty);
    expect(find.text('A:1'), findsOneWidget);
    await gesture.up();
    await tester.pumpAndSettle();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('R7: no page is restored from PageStorage', (tester) async {
    Widget build(bool show) => _app(
      show
          ? KeyedSubtree(key: const PageStorageKey<String>('k'), child: _carousel())
          : const SizedBox(),
    );
    await tester.pumpWidget(build(true));
    await tester.drag(find.byType(PageView), const Offset(-700, 0));
    await tester.pumpAndSettle();
    await tester.pumpWidget(build(false));
    await tester.pumpWidget(build(true));
    await tester.pumpAndSettle();
    expect(pageControllerOf(tester).page! % 5, 0);
    expect(find.text('A:1'), findsOneWidget);
  });

  testWidgets('R8: a new dragCoefficient takes effect', (tester) async {
    await tester.pumpWidget(_app(_carousel(initialIndex: 2)));
    await tester.pumpWidget(_app(_carousel(initialIndex: 2, dragCoefficient: 0.6)));
    await tester.pumpAndSettle();
    ScrollPhysics? physics = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position
        .physics;
    while (physics != null && physics is! FreewheelPhysics) {
      physics = physics.parent;
    }
    expect((physics! as FreewheelPhysics).dragCoefficient, 0.6);
    expect(find.text('C:1'), findsOneWidget);
  });

  test('R9: physics survives a zero viewport and non-finite numbers', () {
    FixedScrollMetrics metrics(double viewport) => FixedScrollMetrics(
      minScrollExtent: 0,
      maxScrollExtent: 1000,
      pixels: 100,
      viewportDimension: viewport,
      axisDirection: AxisDirection.right,
      devicePixelRatio: 1,
    );
    const physics = FreewheelPhysics(viewportFraction: 0.65);
    for (final v in [0.0, 500.0, double.nan, double.infinity]) {
      expect(() => physics.createBallisticSimulation(metrics(0), v), returnsNormally);
      expect(() => physics.createBallisticSimulation(metrics(400), v), returnsNormally);
    }
    for (final bad in [0.0, 1.0, -1.0, 2.0, double.nan]) {
      final sim = _BadDrag(bad).createBallisticSimulation(metrics(400), 800);
      expect(sim!.x(10).isFinite, isTrue, reason: 'drag $bad');
    }
  });

  test('R9: nonsense sizes are asserted', () {
    FlywheelCarousel<int> make({
      double height = 230,
      double cardHeight = 200,
      double viewportFraction = 0.65,
      double wheelRadius = 320,
      double dragCoefficient = 0.35,
    }) => FlywheelCarousel<int>(
      items: const [1],
      itemBuilder: (_, _, _) => const SizedBox(),
      height: height,
      cardHeight: cardHeight,
      viewportFraction: viewportFraction,
      wheelRadius: wheelRadius,
      dragCoefficient: dragCoefficient,
    );
    expect(() => make(height: 0), throwsAssertionError);
    expect(() => make(cardHeight: 0), throwsAssertionError);
    expect(() => make(viewportFraction: 0), throwsAssertionError);
    expect(() => make(wheelRadius: 0), throwsAssertionError);
    expect(() => make(dragCoefficient: 0), throwsAssertionError);
    expect(() => make(dragCoefficient: 1), throwsAssertionError);
  });

  testWidgets('R10: a jump ticks once, an animation once per page', (tester) async {
    final controller = FlywheelCarouselController();
    addTearDown(controller.dispose);
    var ticks = 0;
    await tester.pumpWidget(
      _app(
        _carousel(
          items: List.generate(1000, (i) => '$i'),
          loop: false,
          controller: controller,
          onTick: () => ticks++,
        ),
      ),
    );
    controller.jumpToItem(900);
    await tester.pump();
    expect(ticks, 1);
    ticks = 0;
    unawaited(controller.animateToItem(903));
    await tester.pumpAndSettle();
    expect(ticks, 3);
  });

  testWidgets('R11: only the centre slot is selected', (tester) async {
    await tester.pumpWidget(_app(_carousel(items: const ['A', 'B'])));
    expect(find.text('A:1'), findsOneWidget);
    expect(find.text('A:0'), findsNWidgets(2));
  });

  testWidgets('R11: a single item never loops', (tester) async {
    await tester.pumpWidget(_app(_carousel(items: const ['A'])));
    expect(find.textContaining('A:'), findsOneWidget);
  });

  testWidgets('R15: screen readers can tap the centre item', (tester) async {
    final handle = tester.ensureSemantics();
    usePhoneSurface(tester);
    final taps = <int>[];
    await tester.pumpWidget(
      carouselApp(semanticLabel: 'Colours', initialIndex: 3, onItemTap: taps.add),
    );
    tester.semantics.performAction(find.semantics.byLabel(RegExp('^Colours')), SemanticsAction.tap);
    expect(taps, [3]);
    handle.dispose();
  });
}
