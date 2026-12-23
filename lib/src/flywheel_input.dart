import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'flywheel_physics.dart';

/// Internal: closed while a pointer signal is being dispatched, so the
/// `PageView` leaves every signal to [FlywheelScrollSignals] or an ancestor.
class FlywheelSignalGate {
  /// Whether a signal is in flight.
  bool closed = false;

  /// Closes until the current event has been dispatched.
  void close() {
    closed = true;
    scheduleMicrotask(() => closed = false);
  }
}

/// Internal: [FreewheelPhysics] that refuses input while [gate] is closed.
class FlywheelGatedPhysics extends FreewheelPhysics {
  /// Creates the wheel's physics.
  const FlywheelGatedPhysics({
    required this.gate,
    required super.viewportFraction,
    required super.dragCoefficient,
    super.parent,
  });

  /// Shared with the signal layer.
  final FlywheelSignalGate gate;

  @override
  FlywheelGatedPhysics applyTo(ScrollPhysics? ancestor) => FlywheelGatedPhysics(
    gate: gate,
    viewportFraction: viewportFraction,
    dragCoefficient: dragCoefficient,
    parent: buildParent(ancestor),
  );

  @override
  bool shouldAcceptUserOffset(ScrollMetrics position) =>
      !gate.closed && super.shouldAcceptUserOffset(position);
}

/// Internal: turns mouse wheel and trackpad scroll signals into item steps.
///
/// Stack it above the `PageView` so it claims the signal first.
class FlywheelScrollSignals extends StatefulWidget {
  /// Creates the signal layer.
  const FlywheelScrollSignals({
    super.key,
    required this.gate,
    required this.itemExtent,
    required this.textDirection,
    required this.canScroll,
    required this.onStep,
  });

  /// Keeps the `PageView` below from also handling the signal.
  final FlywheelSignalGate gate;

  /// Width of one page, in logical pixels.
  final double itemExtent;

  /// In RTL a scroll to the left moves forward.
  final TextDirection textDirection;

  /// Whether the wheel can still move in [direction] (1 or -1). When it cannot,
  /// the signal is left for an ancestor.
  final bool Function(int direction) canScroll;

  /// Steps one item in the given direction.
  final ValueChanged<int> onStep;

  @override
  State<FlywheelScrollSignals> createState() => _FlywheelScrollSignalsState();
}

class _FlywheelScrollSignalsState extends State<FlywheelScrollSignals> {
  static const _idle = Duration(milliseconds: 200);
  static const _notch = 50.0;

  double _travel = 0;
  Duration _lastEvent = Duration.zero;

  void _handle(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    // Its own handling would claim a mostly vertical scroll for any tiny dx.
    widget.gate.close();
    final delta = event.scrollDelta;
    var amount = delta.dx.abs() > delta.dy.abs() ? delta.dx : 0.0;
    if (HardwareKeyboard.instance.isShiftPressed) amount = delta.dx != 0 ? delta.dx : delta.dy;
    if (widget.textDirection == TextDirection.rtl) amount = -amount;
    if (amount == 0 || !widget.canScroll(amount > 0 ? 1 : -1)) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) => _consume(event, amount));
  }

  void _consume(PointerScrollEvent event, double amount) {
    // A wheel notch is one item. High-resolution mice send many small deltas,
    // which add up like a trackpad's.
    if (event.kind != PointerDeviceKind.trackpad && amount.abs() >= _notch) {
      widget.onStep(amount > 0 ? 1 : -1);
      return;
    }
    if (event.timeStamp - _lastEvent > _idle) _travel = 0;
    _lastEvent = event.timeStamp;
    _travel += amount;
    final threshold = widget.itemExtent / 2;
    while (threshold > 0 && _travel.abs() >= threshold) {
      final direction = _travel > 0 ? 1 : -1;
      _travel -= direction * threshold;
      widget.onStep(direction);
    }
  }

  @override
  Widget build(BuildContext context) =>
      Listener(behavior: HitTestBehavior.translucent, onPointerSignal: _handle);
}

/// Internal: keyboard focus for the wheel, with a ring over the centre card
/// while focus highlights are shown (`FocusHighlightMode.traditional`).
class FlywheelFocus extends StatefulWidget {
  /// Creates the focus wrapper.
  const FlywheelFocus({
    super.key,
    required this.enabled,
    required this.focusNode,
    required this.autofocus,
    required this.onKeyEvent,
    required this.decoration,
    required this.ringRect,
    required this.child,
  });

  /// Whether the wheel can take focus.
  final bool enabled;

  /// The caller's focus node, if any.
  final FocusNode? focusNode;

  /// Whether to take focus when first shown.
  final bool autofocus;

  /// Handles keys while focused.
  final FocusOnKeyEventCallback onKeyEvent;

  /// The ring's look; null for the default border.
  final Decoration? decoration;

  /// Where the centre card rests.
  final Rect ringRect;

  /// The wheel.
  final Widget child;

  @override
  State<FlywheelFocus> createState() => _FlywheelFocusState();
}

class _FlywheelFocusState extends State<FlywheelFocus> {
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightMode);
  }

  @override
  void didUpdateWidget(FlywheelFocus oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A swapped node brings its own focus state, with no change to report it.
    if (oldWidget.focusNode != widget.focusNode) {
      _focused = widget.focusNode?.hasFocus ?? false;
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeHighlightModeListener(_handleHighlightMode);
    super.dispose();
  }

  void _handleHighlightMode(FocusHighlightMode mode) {
    if (_focused) setState(() {});
  }

  Decoration _defaultDecoration(BuildContext context) => BoxDecoration(
    border: Border.all(
      width: 2,
      color: DefaultTextStyle.of(context).style.color ?? const Color(0xFF808080),
    ),
    borderRadius: BorderRadius.circular(12),
  );

  @override
  Widget build(BuildContext context) {
    final showRing =
        widget.enabled &&
        _focused &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Focus(
      focusNode: widget.focusNode,
      autofocus: widget.autofocus && widget.enabled,
      canRequestFocus: widget.enabled,
      // The carousel's own semantics node stays the only one.
      includeSemantics: false,
      onKeyEvent: widget.onKeyEvent,
      onFocusChange: (focused) => setState(() => _focused = focused),
      child: Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          widget.child,
          if (showRing)
            Positioned.fromRect(
              rect: widget.ringRect,
              child: IgnorePointer(
                child: DecoratedBox(decoration: widget.decoration ?? _defaultDecoration(context)),
              ),
            ),
        ],
      ),
    );
  }
}
