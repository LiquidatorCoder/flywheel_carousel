import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import '../theme.dart';
import 'demo_layout.dart';

/// A 0-60 minute timer dial: a non-looping wheel of narrow tick marks.
class DialDemo extends StatefulWidget {
  const DialDemo({super.key});

  @override
  State<DialDemo> createState() => _DialDemoState();
}

class _DialDemoState extends State<DialDemo> {
  static final _minutes = List<int>.generate(61, (i) => i);
  static const _presets = [5, 15, 25, 45];
  static const _initial = 25;

  final _controller = FlywheelCarouselController();
  final _value = ValueNotifier<int>(_initial);

  @override
  void dispose() {
    _controller.dispose();
    _value.dispose();
    super.dispose();
  }

  /// Distance between ticks, and so the drag distance of one minute.
  static const _spacing = 15.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    double readout(BoxConstraints area) =>
        area.maxWidth > 900 && area.maxHeight > 560 ? 140 : (area.maxHeight * 0.13).clamp(72, 92);
    return WheelStage(
      // The needle's middle: below the readout and the gap.
      anchor: (area) => readout(area) * 1.2 + 32 + 22,
      builder: (context, area) {
        final width = math.min(area.maxWidth, 720.0);
        // Flatter when wide, so the ends do not curl down over the presets.
        final radius = width > 500 ? 1100.0 : 420.0;
        // Ticks on screen per side; the last two of them fade.
        final shown = (width / 2 / _spacing).ceil();
        return [
          ValueListenableBuilder<int>(
            valueListenable: _value,
            builder: (context, minutes, _) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: Tokens.gutter),
              child: SizedBox(
                height: readout(area) * 1.2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '${minutes.toString().padLeft(2, '0')}:00',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontSize: readout(area),
                      height: 1.2,
                      fontWeight: FontWeight.w300,
                      letterSpacing: -2,
                      fontFeatures: Tokens.tabular,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 32),
          Center(
            child: SizedBox(
              width: width,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  FlywheelCarousel<int>(
                    items: _minutes,
                    controller: _controller,
                    initialIndex: _initial,
                    loop: false,
                    height: 120,
                    cardHeight: 80,
                    viewportFraction: _spacing / width,
                    visibleSlots: shown + 1,
                    angularStep: _spacing / radius,
                    wheelRadius: radius,
                    sideOpacity: 1,
                    semanticLabel: 'Timer',
                    semanticPositionLabel: (i, _) => '$i minutes',
                    onIndexChanged: (i) => _value.value = i,
                    onTick: HapticFeedback.selectionClick,
                    itemBuilder: (context, minute, isSelected) =>
                        _Tick(minute: minute, shown: shown),
                  ),
                  // The fixed needle: the selected tick.
                  IgnorePointer(
                    child: Container(
                      width: 4,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Tokens.coral,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          ValueListenableBuilder<int>(
            valueListenable: _value,
            builder: (context, minutes, _) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: Tokens.gutter),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final preset in _presets)
                    ChoiceChip(
                      label: Text('$preset min'),
                      selected: minutes == preset,
                      onSelected: (_) => _controller.animateToItem(preset),
                    ),
                ],
              ),
            ),
          ),
        ];
      },
    );
  }
}

class _Tick extends StatelessWidget {
  const _Tick({required this.minute, required this.shown});

  final int minute;
  final int shown;

  @override
  Widget build(BuildContext context) {
    final ink = Theme.of(context).colorScheme.onSurface;
    final major = minute % 5 == 0;
    final offset = FlywheelItemOffset.of(context);
    return ValueListenableBuilder<double>(
      valueListenable: offset,
      builder: (context, t, _) => Opacity(
        opacity: ((shown + 0.5 - t.abs()) / 2).clamp(0, 1),
        // All ticks start at the top, so their tops lie on one circle.
        child: Column(
          children: [
            Container(
              width: major ? 2.5 : 2,
              height: major ? 30 : 18,
              color: ink.withValues(alpha: major ? 1 : 0.45),
            ),
            const SizedBox(height: 22),
            // The readout already names the minute under the needle.
            if (major && t.abs() >= 0.5)
              SizedBox(
                height: 20,
                // Wider than the tick's own page.
                child: OverflowBox(
                  maxWidth: 40,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '$minute',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        fontFeatures: Tokens.tabular,
                        color: ink,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
