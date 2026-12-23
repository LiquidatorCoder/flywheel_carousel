// flutter/material.dart is deprecated since Flutter 3.47 (use package:material_ui). Kept on
// purpose: material_ui would add a dependency and raise the Flutter floor for consumers.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import 'demos/cards_demo.dart';
import 'demos/controls_demo.dart';
import 'demos/demo_layout.dart';
import 'demos/dial_demo.dart';
import 'demos/icons_demo.dart';
import 'demos/no_loop_demo.dart';
import 'demos/playground_demo.dart';
import 'demos/records_demo.dart';
import 'theme.dart';

void main() => runApp(const FlywheelExampleApp());

class FlywheelExampleApp extends StatefulWidget {
  const FlywheelExampleApp({super.key});

  @override
  State<FlywheelExampleApp> createState() => _FlywheelExampleAppState();
}

class _FlywheelExampleAppState extends State<FlywheelExampleApp> {
  ThemeMode _mode = ThemeMode.system;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'flywheel_carousel',
      debugShowCheckedModeBanner: false,
      theme: exampleTheme(Brightness.light),
      darkTheme: exampleTheme(Brightness.dark),
      themeMode: _mode,
      home: _Home(
        mode: _mode,
        onToggleTheme: () =>
            setState(() => _mode = ThemeMode.values[(_mode.index + 1) % ThemeMode.values.length]),
      ),
    );
  }
}

const _demos = <(String, Widget)>[
  ('Records', RecordsDemo()),
  ('Dial', DialDemo()),
  ('Playground', PlaygroundDemo()),
  ('Cards', CardsDemo()),
  ('Icons', IconsDemo()),
  ('No loop', NoLoopDemo()),
  ('Controls', ControlsDemo()),
];

class _Home extends StatelessWidget {
  const _Home({required this.mode, required this.onToggleTheme});

  final ThemeMode mode;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final wordmark = Text(
      'Flywheel',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    );
    final themeButton = IconButton(
      tooltip: 'Theme: ${mode.name}',
      iconSize: 20,
      onPressed: onToggleTheme,
      icon: Icon(switch (mode) {
        ThemeMode.system => Icons.brightness_auto_outlined,
        ThemeMode.light => Icons.light_mode_outlined,
        ThemeMode.dark => Icons.dark_mode_outlined,
      }),
    );
    // Pills; a scrollable TabBar also keeps the active one in view.
    final tabBar = _EdgeFade(
      child: TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        padding: const EdgeInsets.symmetric(horizontal: Tokens.gutter, vertical: 4),
        labelPadding: const EdgeInsets.symmetric(horizontal: 14),
        indicatorSize: TabBarIndicatorSize.tab,
        indicatorPadding: const EdgeInsets.symmetric(vertical: 4),
        indicator: ShapeDecoration(shape: const StadiumBorder(), color: scheme.onSurface),
        dividerColor: Colors.transparent,
        splashBorderRadius: BorderRadius.circular(Tokens.minTarget),
        labelColor: scheme.surface,
        unselectedLabelColor: scheme.onSurfaceVariant,
        labelStyle: theme.textTheme.labelLarge,
        unselectedLabelStyle: theme.textTheme.labelLarge,
        tabs: [for (final (label, _) in _demos) Tab(text: label, height: Tokens.minTarget)],
      ),
    );
    // Short screens (landscape phones) get one header row, not two.
    final short = MediaQuery.sizeOf(context).height < 500;
    return DefaultTabController(
      length: _demos.length,
      child: Scaffold(
        // Only the top: each page paints to the screen edges and pads its own
        // content clear of the other insets.
        body: SafeArea(
          left: false,
          right: false,
          bottom: false,
          child: Column(
            children: [
              SafeArea(
                top: false,
                bottom: false,
                child: short
                    ? Row(
                        children: [
                          const SizedBox(width: Tokens.gutter),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 120),
                            child: wordmark,
                          ),
                          Expanded(child: tabBar),
                          themeButton,
                          const SizedBox(width: 8),
                        ],
                      )
                    : Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(Tokens.gutter, 4, 8, 0),
                            child: Row(
                              children: [
                                Expanded(child: wordmark),
                                themeButton,
                              ],
                            ),
                          ),
                          tabBar,
                        ],
                      ),
              ),
              // Each demo is wrapped so its state (selection, wheel position)
              // survives switching tabs.
              Expanded(
                child: TabBarView(
                  children: [for (final (_, demo) in _demos) KeepAliveTab(child: demo)],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fades 32 px of whichever side of the scrolling [child] has more to show.
class _EdgeFade extends StatefulWidget {
  const _EdgeFade({required this.child});

  final Widget child;

  @override
  State<_EdgeFade> createState() => _EdgeFadeState();
}

class _EdgeFadeState extends State<_EdgeFade> {
  bool _before = false;
  bool _after = false;

  bool _update(ScrollMetrics metrics) {
    final before = metrics.extentBefore > 0.5;
    final after = metrics.extentAfter > 0.5;
    if (before != _before || after != _after) {
      setState(() {
        _before = before;
        _after = after;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _update(n.metrics),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _update(n.metrics),
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (bounds) => LinearGradient(
            colors: [
              _before ? Colors.transparent : Colors.black,
              Colors.black,
              Colors.black,
              _after ? Colors.transparent : Colors.black,
            ],
            stops: [0, 32 / bounds.width, 1 - 32 / bounds.width, 1],
          ).createShader(bounds),
          child: widget.child,
        ),
      ),
    );
  }
}
