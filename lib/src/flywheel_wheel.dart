import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart';

import 'flywheel_item_offset.dart';

/// Builds the content of one card. [isSelected] is true for the centre card.
typedef FlywheelItemBuilder<T> = Widget Function(BuildContext context, T item, bool isSelected);

/// Opacity of a card at (already clamped) wheel distance [tc] from the centre:
/// a near-centre curve down to [sideOpacity] at 1.5, held up to `fadeStart`,
/// then a linear fade to 0 over the last slot so cards never pop in or out when
/// the window moves.
double _cardOpacity(double tc, int visibleSlots, double sideOpacity) {
  final edge = visibleSlots + 0.5;
  final abs = tc.abs();
  final fadeStart = max(0.0, visibleSlots - 0.5);
  final base =
      1.0 -
      Curves.easeIn.transform((min(abs, fadeStart) / 1.5).clamp(0.0, 1.0)) * (1 - sideOpacity);
  final fade = abs <= fadeStart ? 1.0 : ((edge - abs) / (edge - fadeStart)).clamp(0.0, 1.0);
  return base * fade;
}

/// Where one card sits on the wheel, shared by paint and hit-testing so a tap
/// lands on exactly what is drawn.
///
/// [width] is the wheel's own width (cards are centred horizontally in it).
class WheelGeometry {
  const WheelGeometry({
    required this.width,
    required this.cardWidth,
    required this.cardHeight,
    required this.angularStep,
    required this.radius,
    required this.visibleSlots,
    this.sideScale = 1.0,
    this.sideOpacity = 0.15,
    this.mirrored = false,
  });

  final double width;
  final double cardWidth;
  final double cardHeight;
  final double angularStep;
  final double radius;
  final int visibleSlots;

  /// Scale reached 1.5 slots from the centre.
  final double sideScale;

  /// Opacity reached 1.5 slots from the centre.
  final double sideOpacity;

  /// Right-to-left: later items sit on the left.
  final bool mirrored;

  double get _edge => visibleSlots + 0.5;

  /// Opacity of the card at wheel distance [t] (in pages) from the centre.
  double opacityAt(double t) => _cardOpacity(t.clamp(-_edge, _edge), visibleSlots, sideOpacity);

  /// Maps card-local coordinates to wheel coordinates for the card at wheel
  /// distance [t]: translate onto the arc, then rotate and scale about the card
  /// centre.
  Matrix4 transformAt(double t) {
    final theta = (mirrored ? -t : t).clamp(-_edge, _edge) * angularStep;
    final scale = 1 - (1 - sideScale) * Curves.easeIn.transform(min(t.abs(), 1.5) / 1.5);
    final left = (width - cardWidth) / 2;
    return Matrix4.translationValues(left + radius * sin(theta), radius * (1.0 - cos(theta)), 0)
      ..translateByDouble(cardWidth / 2, cardHeight / 2, 0, 1)
      ..rotateZ(theta)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-cardWidth / 2, -cardHeight / 2, 0, 1);
  }

  /// Whether [point] (wheel coordinates) falls on the card at distance [t].
  bool contains(Offset point, double t) {
    final inverse = Matrix4.tryInvert(transformAt(t));
    if (inverse == null) return false;
    final local = MatrixUtils.transformPoint(inverse, point);
    return local.dx >= 0 && local.dx <= cardWidth && local.dy >= 0 && local.dy <= cardHeight;
  }

  /// The raw page of the frontmost visible card under [point], or null.
  ///
  /// Walks [rawPages] nearest-the-centre first (the reverse of paint order)
  /// and skips cards that are fully transparent, as paint does.
  int? hitTest(Offset point, double page, Iterable<int> rawPages) {
    final candidates = rawPages.toList()
      ..sort((a, b) => (a - page).abs().compareTo((b - page).abs()));
    for (final raw in candidates) {
      final t = raw - page;
      if (opacityAt(t) <= 0) continue;
      if (contains(point, t)) return raw;
    }
    return null;
  }
}

/// Renders a window of cards arranged on the rim of a circle whose center sits
/// below the carousel.
///
/// Card widgets are cached: a page crossing builds only the card that entered
/// the window and the two whose selection changed, until [revision] changes.
/// Every frame in between only repaints: a [Flow] listens to [controller] and
/// re-composites each card's cached layer with a new transform/opacity,
/// painting the farthest cards first so the center card always sits on top.
class FlywheelWheel<T> extends StatefulWidget {
  const FlywheelWheel({
    super.key,
    required this.controller,
    required this.fallbackPage,
    required this.centerPage,
    required this.items,
    required this.selectedIndex,
    required this.itemBuilder,
    required this.cardWidth,
    required this.cardHeight,
    required this.angularStep,
    required this.radius,
    required this.visibleSlots,
    required this.loop,
    this.sideScale = 1.0,
    this.sideOpacity = 0.15,
    this.mirrored = false,
    this.revision = 0,
  });

  /// Drives the per-frame repaint; its `page` positions the cards.
  final PageController controller;

  /// The page to use while [controller] has no scroll position yet.
  final double fallbackPage;

  /// `page.round()` — the center of the built window.
  final int centerPage;
  final List<T> items;
  final int selectedIndex;
  final FlywheelItemBuilder<T> itemBuilder;
  final double cardWidth;
  final double cardHeight;
  final double angularStep;
  final double radius;
  final int visibleSlots;
  final bool loop;
  final double sideScale;
  final double sideOpacity;
  final bool mirrored;

  /// Bumped when anything outside the wheel may have changed a card.
  final int revision;

  @override
  State<FlywheelWheel<T>> createState() => _FlywheelWheelState<T>();
}

/// A built card, reused while its selection and the revision hold.
typedef _Card = ({bool selected, Widget child, FlywheelCardOffset offset});

class _FlywheelWheelState<T> extends State<FlywheelWheel<T>> {
  final Map<int, _Card> _cache = {};

  @override
  void didUpdateWidget(FlywheelWheel<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision ||
        oldWidget.controller != widget.controller ||
        oldWidget.cardWidth != widget.cardWidth ||
        oldWidget.cardHeight != widget.cardHeight) {
      _cache.clear();
    }
  }

  @override
  void reassemble() {
    super.reassemble();
    _cache.clear();
  }

  _Card _card(int rawPage, T item, bool selected) {
    final cached = _cache[rawPage];
    if (cached != null && cached.selected == selected) return cached;
    final offset =
        cached?.offset ?? FlywheelCardOffset(widget.controller, rawPage, widget.fallbackPage);
    final itemBuilder = widget.itemBuilder;
    return _cache[rawPage] = (
      selected: selected,
      offset: offset,
      // Its own context, so inherited lookups rebuild just this card.
      child: FlywheelItemOffsetScope(
        offset: offset,
        child: Builder(builder: (context) => itemBuilder(context, item, selected)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.items.length;
    final centerPage = widget.centerPage;
    final visibleSlots = widget.visibleSlots;

    final rawIndices = <int>[];
    final children = <Widget>[];
    for (int o = -visibleSlots; o <= visibleSlots; o++) {
      final rawIndex = centerPage + o;
      final int index;
      if (widget.loop) {
        index = ((rawIndex % count) + count) % count;
      } else {
        if (rawIndex < 0 || rawIndex >= count) continue;
        index = rawIndex;
      }
      rawIndices.add(rawIndex);
      children.add(
        RepaintBoundary(
          key: ValueKey<int>(rawIndex),
          child: SizedBox(
            width: widget.cardWidth,
            height: widget.cardHeight,
            // Only the centre card is announced; the rest are decoration.
            child: ExcludeSemantics(
              excluding: rawIndex != centerPage,
              // Copies of the selected item elsewhere in the window are not selected.
              child: _card(
                rawIndex,
                widget.items[index],
                rawIndex == centerPage && index == widget.selectedIndex,
              ).child,
            ),
          ),
        ),
      );
    }
    _cache.removeWhere((raw, _) => (raw - centerPage).abs() > visibleSlots);

    return Flow.unwrapped(
      clipBehavior: Clip.none,
      delegate: _WheelFlowDelegate(
        controller: widget.controller,
        fallbackPage: widget.fallbackPage,
        rawIndices: rawIndices,
        cardWidth: widget.cardWidth,
        cardHeight: widget.cardHeight,
        angularStep: widget.angularStep,
        radius: widget.radius,
        visibleSlots: visibleSlots,
        sideScale: widget.sideScale,
        sideOpacity: widget.sideOpacity,
        mirrored: widget.mirrored,
      ),
      children: children,
    );
  }
}

class _WheelFlowDelegate extends FlowDelegate {
  _WheelFlowDelegate({
    required this.controller,
    required this.fallbackPage,
    required this.rawIndices,
    required this.cardWidth,
    required this.cardHeight,
    required this.angularStep,
    required this.radius,
    required this.visibleSlots,
    required this.sideScale,
    required this.sideOpacity,
    required this.mirrored,
  }) : super(repaint: controller);

  final PageController controller;
  final double fallbackPage;

  /// Consecutive, ascending.
  final List<int> rawIndices;
  final double cardWidth;
  final double cardHeight;
  final double angularStep;
  final double radius;
  final int visibleSlots;
  final double sideScale;
  final double sideOpacity;
  final bool mirrored;

  WheelGeometry? _geometry;

  @override
  BoxConstraints getConstraintsForChild(int i, BoxConstraints constraints) =>
      BoxConstraints.tight(Size(cardWidth, cardHeight));

  @override
  void paintChildren(FlowPaintingContext context) {
    final page = visualPageOf(controller, fallbackPage);
    var geometry = _geometry;
    if (geometry == null || geometry.width != context.size.width) {
      geometry = _geometry = WheelGeometry(
        width: context.size.width,
        cardWidth: cardWidth,
        cardHeight: cardHeight,
        angularStep: angularStep,
        radius: radius,
        visibleSlots: visibleSlots,
        sideScale: sideScale,
        sideOpacity: sideOpacity,
        mirrored: mirrored,
      );
    }

    // Farthest first so the center card is painted last (on top). The pages are
    // consecutive, so the farthest remaining one is always at an end.
    var low = 0;
    var high = rawIndices.length - 1;
    while (low <= high) {
      final i = (rawIndices[low] - page).abs() >= (rawIndices[high] - page).abs() ? low++ : high--;
      final t = rawIndices[i] - page;
      final opacity = geometry.opacityAt(t);
      if (opacity <= 0) continue;
      context.paintChild(i, transform: geometry.transformAt(t), opacity: opacity);
    }
  }

  @override
  bool shouldRelayout(_WheelFlowDelegate old) =>
      old.cardWidth != cardWidth || old.cardHeight != cardHeight;

  @override
  bool shouldRepaint(_WheelFlowDelegate old) =>
      old.controller != controller ||
      old.fallbackPage != fallbackPage ||
      old.cardWidth != cardWidth ||
      old.cardHeight != cardHeight ||
      old.angularStep != angularStep ||
      old.radius != radius ||
      old.visibleSlots != visibleSlots ||
      old.sideScale != sideScale ||
      old.sideOpacity != sideOpacity ||
      old.mirrored != mirrored ||
      !listEquals(old.rawIndices, rawIndices);
}
