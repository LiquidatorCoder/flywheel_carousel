import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import '../theme.dart';

/// One numeric tunable: its parameter name, package default and slider range.
enum Knob {
  height('height', 'Shape', 230, 160, 360, 10),
  cardHeight('cardHeight', 'Shape', 200, 100, 320, 10),
  viewportFraction('viewportFraction', 'Shape', 0.65, 0.2, 1, 0.05),
  angularStep('angularStep', 'Shape', 0.42, 0, 0.9, 0.02),
  wheelRadius('wheelRadius', 'Shape', 320, 120, 900, 20),
  visibleSlots('visibleSlots', 'Shape', 2, 1, 5, 1),
  sideScale('sideScale', 'Fade', 1, 0.5, 1, 0.02),
  sideOpacity('sideOpacity', 'Fade', 0.15, 0, 1, 0.05),
  dragCoefficient('dragCoefficient', 'Motion', 0.35, 0.05, 0.95, 0.05);

  const Knob(this.param, this.group, this.initial, this.min, this.max, this.step);

  final String param;
  final String group;
  final double initial;
  final double min;
  final double max;
  final double step;
}

/// One on/off tunable, all on by default.
enum Toggle {
  loop('loop'),
  selectOnTap('selectOnTap'),
  keyboardNavigation('keyboardNavigation');

  const Toggle(this.param);

  final String param;
}

String _format(double v) => v == v.roundToDouble()
    ? v.toInt().toString()
    : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');

/// The code for a carousel with these settings, naming only what differs from
/// the defaults.
String playgroundSnippet(Map<Knob, double> knobs, Map<Toggle, bool> toggles) => [
  'FlywheelCarousel(',
  '  items: items,',
  '  itemBuilder: (context, item, isSelected) => Text(item),',
  for (final knob in Knob.values)
    if (knobs[knob] != null && knobs[knob] != knob.initial)
      '  ${knob.param}: ${_format(knobs[knob]!)},',
  for (final toggle in Toggle.values)
    if (toggles[toggle] == false) '  ${toggle.param}: false,',
  ')',
].join('\n');

/// A live wheel with a control for every tunable.
class PlaygroundDemo extends StatefulWidget {
  const PlaygroundDemo({super.key});

  @override
  State<PlaygroundDemo> createState() => _PlaygroundDemoState();
}

class _PlaygroundDemoState extends State<PlaygroundDemo> {
  static const _items = ['A', 'B', 'C', 'D', 'E', 'F', 'G'];
  static const _cardWidth = 150.0;

  Map<Knob, double> _knobs = {for (final k in Knob.values) k: k.initial};
  Map<Toggle, bool> _toggles = {for (final t in Toggle.values) t: true};
  bool _copied = false;
  Timer? _copiedTimer;

  bool get _changed =>
      Knob.values.any((k) => _knobs[k] != k.initial) || _toggles.containsValue(false);

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  void _set(VoidCallback change) => setState(() {
    change();
    _copied = false;
  });

  void _reset() => _set(() {
    _knobs = {for (final k in Knob.values) k: k.initial};
    _toggles = {for (final t in Toggle.values) t: true};
  });

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: playgroundSnippet(_knobs, _toggles)));
    if (!mounted) return;
    setState(() => _copied = true);
    _copiedTimer?.cancel();
    _copiedTimer = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.paddingOf(context);
    return LayoutBuilder(
      builder: (context, full) {
        final constraints = full.deflate(inset);
        final wide = constraints.maxWidth > constraints.maxHeight && constraints.maxWidth >= 600;
        final preview = _preview(context);
        // The sides are padded here, so the list tiles must not pad them again.
        final controls = MediaQuery.removePadding(
          context: context,
          removeLeft: true,
          removeRight: true,
          child: _controls(context, wide: wide, bottom: inset.bottom),
        );
        final Widget layout;
        if (wide) {
          layout = Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(Tokens.gutter, 16, 0, 16 + inset.bottom),
                  child: preview,
                ),
              ),
              SizedBox(width: math.min(420, constraints.maxWidth * 0.48), child: controls),
            ],
          );
        } else {
          layout = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Tokens.gutter, 8, Tokens.gutter, 0),
                    child: SizedBox(
                      height: math.min(280, constraints.maxHeight * 0.42),
                      width: double.infinity,
                      child: preview,
                    ),
                  ),
                  Expanded(child: controls),
                ],
              ),
            ),
          );
        }
        return Padding(
          padding: EdgeInsets.only(left: inset.left, right: inset.right),
          child: layout,
        );
      },
    );
  }

  /// How far down the cards on screen reach, so the preview is never cropped.
  double _reach(double halfWidth) {
    final radius = _knobs[Knob.wheelRadius]!;
    final height = _knobs[Knob.cardHeight]!;
    var reach = _knobs[Knob.height]!;
    for (var slot = 0; slot <= _knobs[Knob.visibleSlots]!; slot++) {
      final angle = math.min(slot * _knobs[Knob.angularStep]!, math.pi / 2);
      final (sin, cos) = (math.sin(angle), math.cos(angle));
      if (radius * sin - (_cardWidth * cos + height * sin) / 2 >= halfWidth) break;
      reach = math.max(
        reach,
        radius * (1 - cos) + height / 2 + (_cardWidth * sin + height * cos) / 2,
      );
    }
    return reach;
  }

  /// The wheel on its own surface, scaled down when taller than the space.
  Widget _preview(BuildContext context) {
    final theme = Theme.of(context);
    final height = _knobs[Knob.height]!;
    return Container(
      // A well, so the cards stand out from it.
      decoration: BoxDecoration(
        color: theme.colorScheme.onSurface.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(Tokens.radius),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = math.min(box.maxWidth, 520.0);
          return Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(
                width: width,
                height: _reach(width / 2) + 32,
                child: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: FlywheelCarousel<String>(
                      items: _items,
                      height: height,
                      cardHeight: _knobs[Knob.cardHeight]!,
                      viewportFraction: _knobs[Knob.viewportFraction]!,
                      angularStep: _knobs[Knob.angularStep]!,
                      wheelRadius: _knobs[Knob.wheelRadius]!,
                      visibleSlots: _knobs[Knob.visibleSlots]!.round(),
                      sideScale: _knobs[Knob.sideScale]!,
                      sideOpacity: _knobs[Knob.sideOpacity]!,
                      dragCoefficient: _knobs[Knob.dragCoefficient]!,
                      loop: _toggles[Toggle.loop]!,
                      selectOnTap: _toggles[Toggle.selectOnTap]!,
                      keyboardNavigation: _toggles[Toggle.keyboardNavigation]!,
                      semanticLabel: 'Preview',
                      onTick: HapticFeedback.selectionClick,
                      itemBuilder: (context, letter, isSelected) {
                        final color = ramp[_items.indexOf(letter)];
                        return ColorCard(
                          color: color,
                          selected: isSelected,
                          width: _cardWidth,
                          height: _knobs[Knob.cardHeight]!,
                          child: Center(
                            child: FittedBox(
                              child: Text(
                                letter,
                                textScaler: TextScaler.noScaling,
                                style: theme.textTheme.headlineMedium?.copyWith(
                                  fontSize: 48,
                                  color: onColor(color),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _controls(BuildContext context, {required bool wide, required double bottom}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(Tokens.gutter, 16, Tokens.gutter, 4),
      child: Text(text, style: theme.textTheme.titleMedium),
    );
    Widget slider(Knob knob) {
      final value = _knobs[knob]!;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: Tokens.gutter),
        child: Column(
          children: [
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(child: Text(knob.param, style: theme.textTheme.bodyMedium)),
                Text(
                  _format(value),
                  style: theme.textTheme.labelLarge?.copyWith(fontFeatures: Tokens.tabular),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(padding: EdgeInsets.zero),
              child: SizedBox(
                height: Tokens.minTarget,
                child: Slider(
                  value: value,
                  min: knob.min,
                  max: knob.max,
                  divisions: ((knob.max - knob.min) / knob.step).round(),
                  semanticFormatterCallback: (v) => '${knob.param} ${_format(v)}',
                  onChanged: (v) => _set(() => _knobs[knob] = (v * 100).round() / 100),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final buttonStyle = ButtonStyle(
      // Keeps the row's edges exactly on the padding.
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      minimumSize: const WidgetStatePropertyAll(Size(88, Tokens.minTarget)),
      textStyle: WidgetStatePropertyAll(theme.textTheme.labelLarge),
    );
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: Tokens.gutter, vertical: 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            // Side by side, the buttons line up with the sliders.
            alignment: wide ? WrapAlignment.start : WrapAlignment.center,
            children: [
              FilledButton(
                style: buttonStyle.copyWith(
                  backgroundColor: WidgetStatePropertyAll(scheme.onSurface),
                  foregroundColor: WidgetStatePropertyAll(scheme.surface),
                ),
                onPressed: _copy,
                child: Text(_copied ? 'Copied' : 'Copy code'),
              ),
              OutlinedButton(
                style: buttonStyle,
                onPressed: _changed ? _reset : null,
                child: const Text('Reset'),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: scheme.outlineVariant),
        Expanded(
          child: ListView(
            key: const ValueKey('playground-controls'),
            padding: EdgeInsets.only(bottom: 24 + bottom),
            children: [
              for (final group in const ['Shape', 'Fade', 'Motion']) ...[
                heading(group),
                for (final knob in Knob.values)
                  if (knob.group == group) slider(knob),
              ],
              heading('Behaviour'),
              for (final toggle in Toggle.values)
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: Tokens.gutter),
                  title: Text(toggle.param, style: theme.textTheme.bodyMedium),
                  value: _toggles[toggle]!,
                  onChanged: (v) => _set(() => _toggles[toggle] = v),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
