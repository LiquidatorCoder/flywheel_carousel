import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'flywheel_controller.dart';
import 'flywheel_input.dart';
import 'flywheel_item_offset.dart';
import 'flywheel_physics.dart';
import 'flywheel_wheel.dart';

/// A free-spinning, arc-shaped carousel. Items ride the rim of a large
/// invisible wheel. Flicks coast under friction and snap to the nearest item.
///
/// The carousel is dumb about content — supply [items] and an [itemBuilder].
/// Selection follows the centre card via [onIndexChanged]; [onSettled] fires
/// once the wheel comes to rest; per-tick events (one per integer page
/// crossing) fire on [onTick] so callers can wire haptics.
class FlywheelCarousel<T> extends StatefulWidget {
  /// Creates a carousel of [items] drawn by [itemBuilder].
  const FlywheelCarousel({
    super.key,
    required this.items,
    required this.itemBuilder,
    this.initialIndex = 0,
    this.onIndexChanged,
    this.onTick,
    this.height = 230,
    this.cardHeight = 200,
    this.viewportFraction = 0.65,
    this.angularStep = 0.42,
    this.wheelRadius = 320,
    this.visibleSlots = 2,
    this.dragCoefficient = 0.35,
    this.loop = true,
    this.controller,
    this.onItemTap,
    this.selectOnTap = true,
    this.semanticLabel,
    this.onSettled,
    this.sideScale = 1.0,
    this.sideOpacity = 0.15,
    this.semanticPositionLabel,
    this.keyboardNavigation = true,
    this.focusNode,
    this.autofocus = false,
    this.focusDecoration,
  }) : assert(initialIndex >= 0, 'initialIndex must be non-negative'),
       assert(visibleSlots >= 0, 'visibleSlots must be non-negative'),
       assert(height > 0, 'height must be positive'),
       assert(cardHeight > 0, 'cardHeight must be positive'),
       assert(viewportFraction > 0, 'viewportFraction must be positive'),
       assert(wheelRadius > 0, 'wheelRadius must be positive'),
       assert(dragCoefficient > 0 && dragCoefficient < 1, 'dragCoefficient must be in (0, 1)'),
       assert(sideScale > 0 && sideScale <= 1, 'sideScale must be in (0, 1]'),
       assert(sideOpacity >= 0 && sideOpacity <= 1, 'sideOpacity must be in [0, 1]');

  /// The things on the wheel. May be empty, or change in place followed by a
  /// rebuild.
  final List<T> items;

  /// Builds the content of one card.
  final FlywheelItemBuilder<T> itemBuilder;

  /// The item centred on first build (or when empty [items] are first filled).
  final int initialIndex;

  /// Called with the centre item's index on every change, including each item
  /// passed while the wheel is still moving. See [onSettled] for where it stops.
  final ValueChanged<int>? onIndexChanged;

  /// Called once per page crossed; once for a jump.
  final VoidCallback? onTick;

  /// Height of the carousel.
  final double height;

  /// Height of each card.
  final double cardHeight;

  /// Card width, as a fraction of the carousel's width.
  final double viewportFraction;

  /// Angle between neighbouring cards, in radians.
  final double angularStep;

  /// Radius of the invisible wheel.
  final double wheelRadius;

  /// Cards drawn on each side of the centre one.
  final int visibleSlots;

  /// How long a flick spins; see [FreewheelPhysics.dragCoefficient].
  final double dragCoefficient;

  /// Whether the items repeat endlessly. A single item never does.
  final bool loop;

  /// Moves the wheel from outside (next/previous, restore a selection) and
  /// reports the selected index. The carousel never disposes it.
  final FlywheelCarouselController? controller;

  /// Called with the item index when a card is tapped, including the centre
  /// card. A tap that only catches a spinning wheel does not call it.
  final ValueChanged<int>? onItemTap;

  /// Whether tapping a side card turns the wheel to it. Defaults to true.
  final bool selectOnTap;

  /// Accessibility label for the carousel as a whole. Screen readers announce
  /// it with the position ("2 of 5"); the position can be adjusted by swiping
  /// up or down.
  final String? semanticLabel;

  /// Called when the wheel comes to rest on an item other than the last one it
  /// rested on. Not called on first build.
  final ValueChanged<int>? onSettled;

  /// Scale of cards 1.5 or more slots from the centre, in (0, 1].
  final double sideScale;

  /// Opacity of cards 1.5 slots from the centre, from 0 to 1, before the fade at
  /// the edge of the window.
  final double sideOpacity;

  /// What screen readers say for a position; `index` is zero-based. Defaults to
  /// "2 of 5".
  final String Function(int index, int count)? semanticPositionLabel;

  /// Whether the carousel can be focused and moved with the arrow, Home and End
  /// keys.
  final bool keyboardNavigation;

  /// Focus node for keyboard navigation. The carousel never disposes it.
  final FocusNode? focusNode;

  /// Whether the carousel takes focus when first shown.
  final bool autofocus;

  /// Drawn over the centre card while the carousel has keyboard focus. Defaults
  /// to a 2 px rounded border in the ambient text colour.
  final Decoration? focusDecoration;

  @override
  State<FlywheelCarousel<T>> createState() => _FlywheelCarouselState<T>();
}

class _FlywheelCarouselState<T> extends State<FlywheelCarousel<T>>
    implements FlywheelControllerBinding {
  static const _loopMultiplier = 5000;

  late PageController _controller;
  late int _selectedIndex;
  late int _settledIndex;
  late int _lastTickPage;

  /// What the controller was built for; [FlywheelCarousel.items] can be mutated
  /// in place, so the old widget cannot tell us.
  late int _seenCount;
  late bool _seenLoop;

  /// The page an animation is heading to.
  int? _target;
  int _targetGeneration = 0;
  bool _jumping = false;

  /// Bumped whenever cached cards may be stale.
  int _revision = 0;

  /// The `PageView`, reused across page crossings.
  Widget? _gestureLayer;
  final FlywheelSignalGate _signalGate = FlywheelSignalGate();

  /// Whether there has ever been an item, so a selection the app knows of.
  late bool _hasHadItems;

  int get _count => widget.items.length;

  bool get _loop => widget.loop && _count > 1;

  int _pageFor(int index) => _loop ? _loopMultiplier * _count + index : index;

  int get _initialIndex => _count == 0 ? 0 : widget.initialIndex.clamp(0, _count - 1);

  PageController _createController(int page) {
    return PageController(
      viewportFraction: widget.viewportFraction,
      initialPage: page,
      // A restored offset would disagree with the selected index.
      keepPage: false,
    )..addListener(_onWheelTick);
  }

  @override
  void initState() {
    super.initState();
    _seenCount = _count;
    _seenLoop = widget.loop;
    _hasHadItems = _count > 0;
    _selectedIndex = _settledIndex = _initialIndex;
    _lastTickPage = _pageFor(_selectedIndex);
    _controller = _createController(_lastTickPage);
    if (widget.controller case final c?) attachFlywheelController(c, this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _invalidate();
  }

  @override
  void reassemble() {
    super.reassemble();
    _invalidate();
  }

  void _invalidate() {
    _revision++;
    _gestureLayer = null;
  }

  @override
  void didUpdateWidget(FlywheelCarousel<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _invalidate();
    if (oldWidget.controller != widget.controller) {
      if (oldWidget.controller case final c?) detachFlywheelController(c, this);
      if (widget.controller case final c?) attachFlywheelController(c, this);
    }
    if (oldWidget.viewportFraction == widget.viewportFraction &&
        // Scrollable keeps the old physics on older Flutter versions.
        oldWidget.dragCoefficient == widget.dragCoefficient &&
        _seenLoop == widget.loop &&
        _seenCount == _count) {
      return;
    }

    // A non-looping list that only grew or shrank keeps its page numbers, so
    // the controller (and any drag or fling on it) carries on.
    final keepsPages =
        oldWidget.viewportFraction == widget.viewportFraction &&
        oldWidget.dragCoefficient == widget.dragCoefficient &&
        !(_seenLoop && _seenCount > 1) &&
        !_loop &&
        _seenCount > 0 &&
        (_target ?? _lastTickPage) < _count;
    final previousCount = _seenCount;
    _seenCount = _count;
    _seenLoop = widget.loop;
    if (keepsPages) {
      // Read before layout, while the extents are still the old list's. A spring
      // returning from past the end would become a backwards flick once the list
      // has grown, so it is replaced, unless a finger has the wheel.
      final springingBack =
          _count > previousCount &&
          _pointers == 0 &&
          _unlaidPage == null &&
          _target == null &&
          _hasExtent &&
          _controller.position.isScrollingNotifier.value &&
          _controller.position.pixels > _controller.position.maxScrollExtent + 0.5;
      // Mid-animation the wheel can still be past the new end, heading back.
      if (_lastTickPage >= _count) {
        _lastTickPage = _selectedIndex = _count - 1;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          widget.onIndexChanged?.call(_selectedIndex);
          _notifyController();
        });
      }
      // A wheel past the old end may now be on an appended item, with no scroll
      // notification to say so.
      _afterLayout(() {
        if (springingBack) unawaited(_animateToPage(previousCount - 1));
      });
      return;
    }

    // The page <-> item mapping or the scroll setup changed: restart the
    // controller on the equivalent page of the (clamped) current item. While
    // empty, the last selection is remembered.
    final previousIndex = _selectedIndex;
    if (_count > 0) {
      if (!_hasHadItems) {
        _selectedIndex = _settledIndex = _initialIndex;
      } else if (previousCount == 0) {
        _selectedIndex = _initialIndex;
      } else {
        _selectedIndex = _selectedIndex.clamp(0, _count - 1);
      }
    }
    final report = _hasHadItems && _count > 0 && _selectedIndex != previousIndex;
    _hasHadItems = _hasHadItems || _count > 0;
    _lastTickPage = _count == 0 ? 0 : _pageFor(_selectedIndex);
    _target = null;
    _unlaidPage = null;

    final old = _controller;
    old.removeListener(_onWheelTick);
    _controller = _createController(_lastTickPage);
    // The old controller is still attached until this frame's build swaps it.
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());

    if (_count == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _count == 0) return;
      if (report) {
        widget.onIndexChanged?.call(_selectedIndex);
        _notifyController();
      }
      _settle();
    });
  }

  /// Once layout has applied new extents or a new list, moves the wheel as
  /// [move] asks and reads back where it ended up, which may not have been
  /// notified.
  void _afterLayout(VoidCallback move) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Layout has run, whether or not there is still a wheel to read.
      _unlaidPage = null;
      if (!isReady) return;
      move();
      if (!_hasExtent) return;
      _jumping = true;
      _onWheelTick();
      _jumping = false;
      _settle();
    });
  }

  /// After the page extent changes: an animation was aimed at pixels that no
  /// longer mean the same page (even with no width left, where the jump is kept
  /// for later), and a jump made with no width has not been seen yet.
  void _resyncAfterLayout() => _afterLayout(() {
    if (_target case final target?) _jumpToPage(target);
  });

  @override
  void dispose() {
    if (widget.controller case final c?) detachFlywheelController(c, this);
    _controller.removeListener(_onWheelTick);
    _controller.dispose();
    super.dispose();
  }

  void _onWheelTick() {
    if (!mounted || _count == 0 || _unlaidPage != null) return;
    if (!_controller.hasClients) return;
    final page = _controller.page;
    if (page == null) return;
    final rounded = page.round();
    if (rounded == _lastTickPage) return;
    final crossed = _jumping ? 1 : (rounded - _lastTickPage).abs();
    _lastTickPage = rounded;

    // The card window is built around the center page, so rebuild on every
    // crossing (and never between crossings: the wheel repaints on its own).
    final index = ((rounded % _count) + _count) % _count;
    final indexChanged = index != _selectedIndex;
    setState(() => _selectedIndex = index);
    if (indexChanged) {
      widget.onIndexChanged?.call(index);
      _notifyController();
    }

    // One tick per crossed page; a jump crosses them all at once and ticks once.
    for (var i = 0; i < crossed; i++) {
      widget.onTick?.call();
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification is ScrollStartNotification && notification.dragDetails != null) {
      _target = null;
      _unlaidPage = null;
    } else if (notification is ScrollEndNotification) {
      _settle();
    }
    return false;
  }

  /// Reports a new resting item, once the current event is over: a scroll ends
  /// in the middle of the call that replaces it (and sometimes during layout),
  /// where the app could neither move the wheel nor set state.
  void _settle() {
    scheduleMicrotask(() {
      if (!mounted || !_controller.hasClients) return;
      // A scroll also "ends" when a finger catches the wheel between two items
      // or past an end, which is not rest; nor is a wheel that is still moving
      // (a resize can ask while it is).
      if (_controller.position.isScrollingNotifier.value ||
          _offCentre > math.max(0.01, _snapTolerance) ||
          _selectedIndex == _settledIndex) {
        return;
      }
      _settledIndex = _selectedIndex;
      widget.onSettled?.call(_settledIndex);
    });
  }

  /// How far, in pages, the wheel is drawn from having the centre card centred.
  double get _offCentre =>
      (visualPageOf(_controller, _lastTickPage.toDouble()) - _lastTickPage).abs();

  /// How far, in pages, the physics may leave the wheel from an item.
  double get _snapTolerance {
    if (!_hasExtent) return 0;
    final position = _controller.position;
    return position.physics.toleranceFor(position).distance /
        (position.viewportDimension * widget.viewportFraction);
  }

  /// Whether pages have a width, without which `page` means nothing.
  bool get _hasExtent =>
      _controller.hasClients &&
      _controller.position.hasViewportDimension &&
      _controller.position.viewportDimension > 0;

  void _notifyController() {
    if (widget.controller case final c?) notifyFlywheelController(c);
  }

  // --- FlywheelControllerBinding -------------------------------------------

  @override
  bool get isReady => mounted && _count > 0 && _controller.hasClients;

  @override
  bool uses(FlywheelCarouselController controller) => mounted && widget.controller == controller;

  @override
  int get selectedIndex => _selectedIndex;

  /// The page the wheel is on (or heading to rest at).
  int get _currentPage =>
      _unlaidPage ?? (_hasExtent ? (_controller.page ?? _lastTickPage).round() : _lastTickPage);

  /// The virtual page to travel to for [index]: the nearest copy in loop mode,
  /// the clamped item otherwise.
  int _targetPage(int index) {
    if (!_loop) return index.clamp(0, _count - 1);
    final current = _currentPage;
    var diff = (index - current) % _count; // Dart's % is non-negative here.
    if (diff * 2 > _count) diff -= _count;
    return current + diff;
  }

  void _jumpToPage(int page) {
    _target = null;
    _unlaidPage = _isPastExtents(page) ? page : null;
    _jumping = true;
    try {
      _controller.jumpToPage(page);
    } finally {
      _jumping = false;
    }
    // Report it once layout has caught up, not the old end now.
    if (_unlaidPage != null) {
      _afterLayout(() {});
      WidgetsBinding.instance.ensureVisualUpdate();
    }
  }

  /// Whether [page] is beyond the end the `PageView` last laid out.
  bool _isPastExtents(int page) {
    if (_loop || !_hasExtent) return false;
    final position = _controller.position;
    final viewport = position.viewportDimension;
    final fraction = widget.viewportFraction;
    final pixels = page * viewport * fraction + math.max(0.0, viewport * (fraction - 1) / 2);
    return pixels > position.maxScrollExtent + 0.5;
  }

  Future<void> _animateToPage(int page, {Duration? duration, Curve curve = Curves.easeOutCubic}) {
    final distance = (page - (_unlaidPage ?? _controller.page ?? page)).abs();
    // With an animation in flight, "already there" still has to stop it.
    if (distance < 1e-6 && _target == null) return Future<void>.value();
    if (!_hasExtent ||
        duration == Duration.zero ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _jumpToPage(page);
      return Future<void>.value();
    }
    final ms = (280 + 70 * distance.ceil()).clamp(280, 600);
    final generation = ++_targetGeneration;
    _target = page;
    return _controller
        .animateToPage(
          page,
          duration: duration ?? Duration(milliseconds: ms),
          curve: curve,
        )
        .whenComplete(() {
          if (generation == _targetGeneration) _target = null;
        });
  }

  @override
  Future<void> animateToItem(int index, Duration? duration, Curve curve) =>
      _animateToPage(_targetPage(index), duration: duration, curve: curve);

  @override
  void jumpToItem(int index) => _jumpToPage(_targetPage(index));

  /// Steps from where the wheel is heading, so quick presses add up.
  Future<void> _step(int delta) {
    final page = (_target ?? _currentPage) + delta;
    if (!_loop && (page < 0 || page >= _count)) return Future<void>.value();
    return _animateToPage(page);
  }

  @override
  Future<void> next() => _step(1);

  @override
  Future<void> previous() => _step(-1);

  // --- Pointer and keyboard ------------------------------------------------

  bool _canScroll(int direction) {
    if (!isReady) return false;
    if (_loop) return true;
    final position = _controller.position;
    return direction > 0
        ? position.pixels < position.maxScrollExtent - 0.5
        : position.pixels > position.minScrollExtent + 0.5;
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (!widget.keyboardNavigation ||
        event is KeyUpEvent ||
        !node.hasPrimaryFocus ||
        !isReady ||
        keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.home || key == LogicalKeyboardKey.end) {
      final index = key == LogicalKeyboardKey.home ? 0 : _count - 1;
      unawaited(_animateToPage(_targetPage(index)));
      return KeyEventResult.handled;
    }
    if (key != LogicalKeyboardKey.arrowLeft && key != LogicalKeyboardKey.arrowRight) {
      return KeyEventResult.ignored;
    }
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final delta = (key == LogicalKeyboardKey.arrowRight) != rtl ? 1 : -1;
    final page = (_target ?? _currentPage) + delta;
    if (!_loop && (page < 0 || page >= _count)) return KeyEventResult.ignored;
    unawaited(_step(delta));
    return KeyEventResult.handled;
  }

  // --- Tap -----------------------------------------------------------------

  bool _tapCaughtSpinningWheel = false;
  double? _wheelWidth;

  /// Fingers (or trackpad gestures) on the wheel.
  int _pointers = 0;

  /// The page of a jump past the extents last laid out: the list has grown but
  /// the `PageView` has not seen it, so `page` still reads the old end.
  int? _unlaidPage;

  void _handleTapDown(TapDownDetails details) {
    // By the time a tap is recognised the PageView has already held the wheel,
    // so "was it moving" is read off the position: a held wheel that is not
    // resting on an item was mid-coast or mid-bounce.
    _tapCaughtSpinningWheel = _controller.hasClients && _offCentre > math.max(0.02, _snapTolerance);
  }

  void _handleTapUp(TapUpDetails details) {
    if (_tapCaughtSpinningWheel || !_controller.hasClients) return;
    final page = visualPageOf(_controller, _lastTickPage.toDouble());
    final center = _lastTickPage;
    final rawPages = [
      for (var o = -widget.visibleSlots; o <= widget.visibleSlots; o++)
        if (_loop || (center + o >= 0 && center + o < _count)) center + o,
    ];
    final geometry = WheelGeometry(
      width: _wheelWidth!,
      cardWidth: _wheelWidth! * widget.viewportFraction,
      cardHeight: widget.cardHeight,
      angularStep: widget.angularStep,
      radius: widget.wheelRadius,
      visibleSlots: widget.visibleSlots,
      sideScale: widget.sideScale,
      sideOpacity: widget.sideOpacity,
      mirrored: Directionality.maybeOf(context) == TextDirection.rtl,
    );
    final hit = geometry.hitTest(details.localPosition, page, rawPages);
    if (hit == null) return;
    widget.onItemTap?.call(((hit % _count) + _count) % _count);
    if (widget.selectOnTap && hit != (_target ?? _currentPage)) unawaited(_animateToPage(hit));
  }

  @override
  Widget build(BuildContext context) {
    // Nothing to show: keep the space so filling the list does not shift layout.
    if (_count == 0) return SizedBox(height: widget.height);

    final canIncrease = _loop || _selectedIndex < _count - 1;
    final canDecrease = _loop || _selectedIndex > 0;
    String position(int index) =>
        widget.semanticPositionLabel?.call(index, _count) ?? '${index + 1} of $_count';

    return Semantics(
      container: true,
      label: widget.semanticLabel,
      value: position(_selectedIndex),
      increasedValue: canIncrease ? position((_selectedIndex + 1) % _count) : null,
      decreasedValue: canDecrease ? position((_selectedIndex - 1 + _count) % _count) : null,
      onIncrease: canIncrease ? () => unawaited(next()) : null,
      onDecrease: canDecrease ? () => unawaited(previous()) : null,
      onTap: widget.onItemTap == null ? null : () => widget.onItemTap?.call(_selectedIndex),
      child: _buildWheel(context),
    );
  }

  /// Gesture/scroll layer — invisible items, drives the controller.
  Widget _buildGestureLayer(BuildContext context) {
    // Unbounded in loop mode: a finite huge count trips the sliver's
    // itemExtent-multiple precision assert at many widths.
    final int? virtualItemCount = _loop ? null : _count;

    return ExcludeSemantics(
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        child: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(
            // Mice do not drag scrollables by default.
            dragDevices: PointerDeviceKind.values.toSet(),
            scrollbars: false,
            overscroll: false,
          ),
          child: PageView.builder(
            // A new controller needs a fresh scroll position: without the
            // key the old pixel offset would carry over to the new page map.
            key: ObjectKey(_controller),
            controller: _controller,
            pageSnapping: false,
            physics: FlywheelGatedPhysics(
              gate: _signalGate,
              viewportFraction: widget.viewportFraction,
              dragCoefficient: widget.dragCoefficient,
              // Same feel everywhere: rubber-band ends, momentum across flicks.
              parent: const BouncingScrollPhysics(),
            ),
            itemCount: virtualItemCount,
            itemBuilder: (_, _) => const SizedBox.shrink(),
          ),
        ),
      ),
    );
  }

  Widget _buildWheel(BuildContext context) {
    final gestureLayer = _gestureLayer ??= _buildGestureLayer(context);
    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final wantsTaps = widget.onItemTap != null || widget.selectOnTap;

    return SizedBox(
      height: widget.height,
      // Pages are sized from the carousel's own width, so cards must be too.
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.hasBoundedWidth
              ? constraints.maxWidth
              : MediaQuery.sizeOf(context).width;
          if (_wheelWidth != null && _wheelWidth != width) _resyncAfterLayout();
          _wheelWidth = width;
          final cardWidth = width * widget.viewportFraction;
          return FlywheelFocus(
            enabled: widget.keyboardNavigation,
            focusNode: widget.focusNode,
            autofocus: widget.autofocus,
            onKeyEvent: _handleKey,
            decoration: widget.focusDecoration,
            ringRect: Rect.fromLTWH((width - cardWidth) / 2, 0, cardWidth, widget.cardHeight),
            child: Listener(
              onPointerDown: (_) => _pointers++,
              onPointerUp: (_) => _pointers--,
              onPointerCancel: (_) => _pointers--,
              onPointerPanZoomStart: (_) => _pointers++,
              onPointerPanZoomEnd: (_) => _pointers--,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                // Selection is exposed through the adjustable container instead.
                excludeFromSemantics: true,
                // Without a use for taps, leave them to the app's own detectors.
                onTapDown: wantsTaps ? _handleTapDown : null,
                onTapUp: wantsTaps ? _handleTapUp : null,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    gestureLayer,
                    // Above the PageView so it claims scroll signals first.
                    Positioned.fill(
                      child: FlywheelScrollSignals(
                        gate: _signalGate,
                        itemExtent: cardWidth,
                        textDirection: textDirection,
                        canScroll: _canScroll,
                        onStep: (delta) => unawaited(_step(delta)),
                      ),
                    ),
                    // Visual layer — renders cards on the wheel's arc with z-order
                    // so the center card always sits on top of its neighbours.
                    Positioned.fill(
                      child: IgnorePointer(
                        child: FlywheelWheel<T>(
                          controller: _controller,
                          fallbackPage: _pageFor(_selectedIndex).toDouble(),
                          centerPage: _lastTickPage,
                          items: widget.items,
                          selectedIndex: _selectedIndex,
                          itemBuilder: widget.itemBuilder,
                          cardWidth: cardWidth,
                          cardHeight: widget.cardHeight,
                          angularStep: widget.angularStep,
                          radius: widget.wheelRadius,
                          visibleSlots: widget.visibleSlots,
                          loop: _loop,
                          sideScale: widget.sideScale,
                          sideOpacity: widget.sideOpacity,
                          mirrored: textDirection == TextDirection.rtl,
                          revision: _revision,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
