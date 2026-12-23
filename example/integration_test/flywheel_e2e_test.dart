import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';
import 'package:flywheel_carousel_example/demos/demo_layout.dart';
import 'package:flywheel_carousel_example/main.dart';

import 'e2e_helpers.dart';

/// The demo's caption title (or counter) reading [text].
Finder caption(String text) => find.descendant(of: find.byType(Caption), matching: find.text(text));

/// On-simulator end-to-end suite. Run with:
///
///   flutter drive --driver=test_driver/integration_test.dart \
///     --target=integration_test/flywheel_e2e_test.dart -d SIMULATOR_ID
///
/// Scenarios that pin defects confirmed on main are skipped with their ledger
/// id in the name; pass `--dart-define=E2E_RUN_KNOWN_BUGS=true` to run them.
void main() {
  initE2e();

  setUp(() {
    e2eBinding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  });

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  /// The app opens on Records; most scenarios drive the Cards wheel.
  Future<void> pumpCards(WidgetTester tester) async {
    await tester.pumpWidget(const FlywheelExampleApp());
    await tester.pumpAndSettle();
    await openTab(tester, 'Cards');
  }

  testWidgets('E1_launch', (tester) async {
    await measure('E1_launch', () async {
      final sw = Stopwatch()..start();
      await tester.pumpWidget(const FlywheelExampleApp());
      await tester.pump();
      record('E1_launch', 'time_to_first_frame_ms', sw.elapsedMilliseconds);
      await pumpFor(tester, const Duration(milliseconds: 500));
    });
    await openTab(tester, 'Cards');

    final c = controllerOf(tester);
    expect(isIntegerPage(c.page!), isTrue);
    expect(c.page!.round() % 5, 0, reason: 'initialIndex 0 is Coral');
    expect(caption('Coral'), findsOneWidget);
    final viewWidth = tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(tester.getCenter(caption('Coral')).dx, closeTo(viewWidth / 2, 2));

    // The carousel itself stays silent on first build.
    final probe = Probe();
    await pumpFixture(tester, probe);
    await pumpFor(tester, const Duration(milliseconds: 500));
    expect(probe.indexes, isEmpty);
    expect(probe.ticks, 0);
  });

  testWidgets('E2_short_drag_snaps_back', (tester) async {
    await pumpCards(tester);
    final c = controllerOf(tester);
    final start = c.page!;
    final pw = pageWidthOf(tester);

    await measure('E2_short_drag_snaps_back', () async {
      await dragStill(tester, gestureStart(tester), -0.35 * pw);
      final r = await awaitSettle(tester, c);
      record('E2_short_drag_snaps_back', 'settle_ms', r.ms);
    });

    expect(c.page, start);
    expect(caption('Coral'), findsOneWidget);
  });

  testWidgets('E3_one_page_drag_selects_next', (tester) async {
    final probe = Probe();
    await pumpFixture(tester, probe);
    final c = controllerOf(tester);
    final start = c.page!;
    final pw = pageWidthOf(tester);

    await measure('E3_one_page_drag_selects_next', () async {
      await dragStill(tester, gestureStart(tester), -1.0 * pw);
      final r = await awaitSettle(tester, c);
      record('E3_one_page_drag_selects_next', 'settle_ms', r.ms);
    });

    expect(c.page, start + 1);
    expect(probe.indexes, [1]);
    expect(probe.ticks, 1);

    // Same flow on the real app: Coral -> Sage.
    await pumpCards(tester);
    // The app caps the wheel's width, so its pages can differ from the fixture's.
    await dragStill(tester, gestureStart(tester), -pageWidthOf(tester));
    await awaitSettle(tester, controllerOf(tester));
    expect(caption('Sage'), findsOneWidget);
  });

  testWidgets('E4_hard_fling', (tester) async {
    await pumpCards(tester);
    final c = controllerOf(tester);
    final trace = PageTrace(c);

    await measure('E4_hard_fling', () async {
      final sw = await flingRelease(tester, gestureStart(tester), -200, 3000);
      // B9: the friction tail is still scrolling after 6 s; see E4b.
      final r = await awaitSettle(tester, c, since: sw, timeout: const Duration(seconds: 12));
      record('E4_hard_fling', 'settle_ms', r.ms);
      record('E4_hard_fling', 'pages_travelled', trace.travelled);
    });
    trace.dispose();

    expect(isIntegerPage(c.page!), isTrue);
    expect(trace.travelled, greaterThan(1));
    final index = (c.page!.round() % 5);
    expect(caption(const ['Coral', 'Sage', 'Cream', 'Ink', 'Sky'][index]), findsOneWidget);
  });

  testWidgets(
    'E4b_hard_fling_idle_within_3500ms [B9]',
    (tester) async {
      // The bound is for the default geometry; the app's narrower cards make for
      // smaller pages, which coast longer.
      await pumpFixture(tester, Probe());
      final c = controllerOf(tester);

      await measure('E4b_hard_fling_idle_within_3500ms', () async {
        final sw = await flingRelease(tester, gestureStart(tester), -200, 3000);
        final r = await awaitSettle(tester, c, since: sw, timeout: const Duration(seconds: 12));
        record('E4b_hard_fling_idle_within_3500ms', 'settle_ms', r.ms);
        expect(r.ms, lessThanOrEqualTo(3500));
      });
    },
    // B9 — fixed in fix/freewheel-physics (friction tail outlasts 6 s).
  );

  testWidgets(
    'E5_gentle_nudge [B6]',
    (tester) async {
      // iOS BouncingScrollPhysics ignores releases under 100 px/s, so B6 needs
      // a release >= 100 px/s whose predicted landing rounds back.
      final failures = <String>[];
      for (final pages in const [0.03, 0.05, 0.07]) {
        for (final speed in const [104.0, 110.0, 118.0]) {
          final tag = 'p${pages}_v${speed.round()}';
          await pumpFixture(tester, Probe());
          final c = controllerOf(tester);
          final start = c.page!;
          try {
            final sw = await nudge(
              tester,
              gestureStart(tester),
              pages: pages,
              speed: speed,
              onRelease: () =>
                  record('E5_gentle_nudge', '${tag}_release_offset_pages', c.page! - start),
            );
            final r = await awaitSettle(tester, c, since: sw, timeout: const Duration(seconds: 1));
            record('E5_gentle_nudge', '${tag}_settle_ms', r.ms);
            if (!isIntegerPage(c.page!)) failures.add('$tag: page ${c.page}');
          } on TestFailure catch (e) {
            failures.add('$tag: ${e.message}');
          }
          final ex = tester.takeException();
          if (ex != null) failures.add('$tag: exception $ex');
        }
      }
      expect(failures, isEmpty);
    },
    // B6 — fixed in fix/freewheel-physics (FrictionSimulation.through assert).
  );

  testWidgets(
    'E5b_gentle_nudge_past_half [B4]',
    (tester) async {
      final probe = Probe();
      await pumpFixture(tester, probe);
      final c = controllerOf(tester);
      final start = c.page!;

      await measure('E5b_gentle_nudge_past_half', () async {
        final sw = await nudge(
          tester,
          gestureStart(tester),
          pages: 0.40,
          speed: 70,
          onRelease: () =>
              record('E5b_gentle_nudge_past_half', 'release_offset_pages', c.page! - start),
        );
        final r = await awaitSettle(tester, c, since: sw, timeout: const Duration(seconds: 3));
        record('E5b_gentle_nudge_past_half', 'settle_ms', r.ms);
        expect(r.ms, lessThanOrEqualTo(600));
      });

      expect(tester.takeException(), isNull);
    },
    // B4 — fixed in fix/freewheel-physics (landing just past 0.5 crawls via friction-through).
  );

  testWidgets(
    'E6_non_loop_fling_clamps [B5]',
    (tester) async {
      await tester.pumpWidget(const FlywheelExampleApp());
      await tester.pumpAndSettle();
      await openTab(tester, 'No loop');
      final c = controllerOf(tester);
      expect(c.page, 2);
      final trace = PageTrace(c);

      await measure('E6_non_loop_fling_clamps', () async {
        var sw = await flingRelease(tester, gestureStart(tester), -200, 3000);
        var r = await awaitSettle(tester, c, since: sw);
        record('E6_non_loop_fling_clamps', 'settle_ms', r.ms);
        expect(caption('Five'), findsOneWidget);
        expect(trace.max, lessThanOrEqualTo(4.6), reason: 'must not coast past the last item');

        sw = await flingRelease(tester, gestureStart(tester), 200, 3000);
        r = await awaitSettle(tester, c, since: sw);
        expect(caption('One'), findsOneWidget);
        expect(trace.min, greaterThanOrEqualTo(-0.6), reason: 'must not coast past the first item');
        record('E6_non_loop_fling_clamps', 'max_page_overshoot', (trace.max - 4).clamp(0, 1000));
      });
      trace.dispose();
    },
    // B5 — fixed in fix/freewheel-physics (coasts to ~page 15 then springs back).
  );

  testWidgets('E6b_non_loop_slow_drags_reach_ends', (tester) async {
    await tester.pumpWidget(const FlywheelExampleApp());
    await tester.pumpAndSettle();
    await openTab(tester, 'No loop');
    final c = controllerOf(tester);
    final pw = pageWidthOf(tester);

    await measure('E6b_non_loop_slow_drags_reach_ends', () async {
      for (var i = 0; i < 2; i++) {
        await dragStill(tester, gestureStart(tester), -pw);
        await awaitSettle(tester, c);
      }
      expect(caption('Five'), findsOneWidget);
      // One more past the end: overscroll then spring back, selection stays.
      await dragStill(tester, gestureStart(tester), -pw);
      await awaitSettle(tester, c);
      expect(c.page, 4);
      expect(caption('Five'), findsOneWidget);
      for (var i = 0; i < 4; i++) {
        await dragStill(tester, gestureStart(tester), pw);
        await awaitSettle(tester, c);
      }
      expect(c.page, 0);
      expect(caption('One'), findsOneWidget);
    });
  });

  testWidgets('E7_loop_wrap', (tester) async {
    await pumpCards(tester);
    final c = controllerOf(tester);
    final pw = pageWidthOf(tester);

    await measure('E7_loop_wrap', () async {
      await dragStill(tester, gestureStart(tester), pw);
      final r = await awaitSettle(tester, c);
      record('E7_loop_wrap', 'settle_ms', r.ms);
      expect(caption('Sky'), findsOneWidget);

      final trace = PageTrace(c);
      final sw = await flingRelease(tester, gestureStart(tester), -200, 3000);
      await awaitSettle(tester, c, since: sw, timeout: const Duration(seconds: 12));
      record('E7_loop_wrap', 'pages_travelled', trace.travelled);
      expect(trace.travelled, greaterThan(5), reason: 'fling should cross more than count pages');
      trace.dispose();
    });
    expect(isIntegerPage(c.page!), isTrue);
  });

  testWidgets('E8_tab_switching', (tester) async {
    await pumpCards(tester);
    final expected = {'Cards': 'Sage', 'Icons': 'Coffee', 'No loop': 'Four'};

    await measure('E8_tab_switching', () async {
      for (final tab in expected.keys) {
        await openTab(tester, tab);
        final c = controllerOf(tester);
        await dragStill(tester, gestureStart(tester), -pageWidthOf(tester));
        await awaitSettle(tester, c);
        expect(caption(expected[tab]!), findsOneWidget, reason: tab);
      }
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('E9_catch_mid_coast', (tester) async {
    final probe = Probe();
    await pumpFixture(tester, probe);
    final c = controllerOf(tester);

    await measure('E9_catch_mid_coast', () async {
      final at = gestureStart(tester);
      await flingRelease(tester, at, -200, 3000);
      await pumpFor(tester, const Duration(milliseconds: 150));
      final g = await tester.startGesture(at);
      await pumpFor(tester, const Duration(milliseconds: 100));
      final sw = Stopwatch()..start();
      await g.up();
      final r = await awaitSettle(tester, c, since: sw, timeout: const Duration(seconds: 3));
      record('E9_catch_mid_coast', 'settle_ms', r.ms);
      expect(r.ms, lessThanOrEqualTo(1500));
    });
  });

  testWidgets(
    'E9b_catch_settles_within_500ms [B8]',
    (tester) async {
      final probe = Probe();
      await pumpFixture(tester, probe);
      final c = controllerOf(tester);

      await measure('E9b_catch_settles_within_500ms', () async {
        final at = gestureStart(tester);
        await flingRelease(tester, at, -200, 3000);
        await pumpFor(tester, const Duration(milliseconds: 150));
        final g = await tester.startGesture(at);
        await pumpFor(tester, const Duration(milliseconds: 100));
        final sw = Stopwatch()..start();
        await g.up();
        final r = await awaitSettle(tester, c, since: sw, timeout: const Duration(seconds: 3));
        record('E9b_catch_settles_within_500ms', 'settle_ms', r.ms);
        expect(r.ms, lessThanOrEqualTo(500));
      });
    },
    // B8 — fixed in fix/freewheel-physics (catch-mid-coast settle ~900 ms).
  );

  testWidgets('E10_jump_counts_ticks [S9]', (tester) async {
    final probe = Probe();
    await pumpFixture(tester, probe);
    final c = controllerOf(tester);
    c.jumpTo(c.position.pixels + 3 * pageWidthOf(tester));
    await tester.pump(frame);
    expect(probe.ticks, 3);
  });

  testWidgets('E10b_slow_drag_two_pages_two_ticks', (tester) async {
    final probe = Probe();
    await pumpFixture(tester, probe);
    final c = controllerOf(tester);
    final pw = pageWidthOf(tester);

    await measure('E10b_slow_drag_two_pages_two_ticks', () async {
      await dragStill(tester, gestureStart(tester), -2 * pw);
      await awaitSettle(tester, c);
    });
    expect(probe.ticks, 2);
    expect(probe.indexes, [1, 2]);
  });

  testWidgets('E11_visible_slots_distinct_centers [S1]', (tester) async {
    final probe = Probe();
    await pumpFixture(tester, probe, count: 12, initialIndex: 5, visibleSlots: 4);
    Offset center(int i) => tester.getCenter(find.byKey(ValueKey('card-$i')));
    expect((center(9) - center(8)).distance, greaterThan(1), reason: 'offsets +4 and +3 stacked');
    expect((center(1) - center(2)).distance, greaterThan(1), reason: 'offsets -4 and -3 stacked');
  });

  testWidgets('E12_stateful_items_keep_identity [S2]', (tester) async {
    final probe = Probe();
    await pumpFixture(tester, probe, kind: CardKind.stateful);
    final c = controllerOf(tester);
    final mismatches = <String>[];
    void check() {
      for (final s in tester.stateList<StatefulCardState>(find.byType(StatefulCard))) {
        if (s.initialLabel != s.widget.label) {
          mismatches.add('state ${s.initialLabel} shows item ${s.widget.label}');
        }
      }
    }

    await dragStill(
      tester,
      gestureStart(tester),
      -6 * 0.3 * pageWidthOf(tester),
      steps: 6,
      onStep: check,
    );
    await awaitSettle(tester, c);
    check();
    expect(mismatches, isEmpty);
  });

  testWidgets('E13_narrow_parent_card_width [S3]', (tester) async {
    final probe = Probe();
    await pumpFixture(tester, probe, width: 300);
    expect(tester.getSize(find.byKey(const ValueKey('card-0'))).width, closeTo(300 * 0.65, 0.5));
  });

  void rotateToLandscape(WidgetTester tester) {
    final size = tester.view.physicalSize;
    tester.view.physicalSize = Size(size.height, size.width);
    addTearDown(tester.view.reset);
  }

  testWidgets(
    'E14_landscape [L5]',
    (tester) async {
      rotateToLandscape(tester);
      await measure('E14_landscape', () async {
        await pumpCards(tester);
        final c = controllerOf(tester);
        await dragStill(tester, gestureStart(tester), -pageWidthOf(tester));
        await awaitSettle(tester, c);
      });
      expect(tester.takeException(), isNull, reason: 'no overflow / layout errors');
    },
    // L5 — fixed in the example polish PR (tab bodies scroll instead of overflowing).
  );

  testWidgets('E14b_item_card_large_text [L4]', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpFixture(tester, Probe(), kind: CardKind.itemCard);
    await pumpFor(tester, const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull, reason: 'item card must not overflow');
  });

  testWidgets('E14c_custom_builder_landscape', (tester) async {
    rotateToLandscape(tester);
    final probe = Probe();
    final labels = ['0', '1', '2', '3', '4'];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: FlywheelCarousel<String>(
              items: labels,
              onTick: () => probe.ticks++,
              itemBuilder: (context, label, selected) => Container(
                color: selected ? Colors.orange : Colors.blueGrey,
                alignment: Alignment.center,
                child: Text(label),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final c = controllerOf(tester);
    await dragStill(tester, gestureStart(tester), -pageWidthOf(tester));
    await awaitSettle(tester, c);
    expect(tester.takeException(), isNull, reason: 'no overflow / layout errors');
  });

  testWidgets('E15_perf_soak', (tester) async {
    final probe = Probe();
    await pumpFixture(tester, probe, kind: CardKind.itemCard);
    final c = controllerOf(tester);
    final settles = <int>[];

    await measure('E15_perf_soak', () async {
      for (var i = 0; i < 6; i++) {
        final dir = i.isEven ? -1.0 : 1.0;
        final sw = await flingRelease(tester, gestureStart(tester), dir * 200, 3000);
        // B9: friction tail can outlast 6 s; only require an integer landing.
        final r = await awaitSettle(tester, c, since: sw, timeout: const Duration(seconds: 12));
        settles.add(r.ms);
      }
    });
    record('E15_perf_soak', 'settle_ms', settles.reduce((a, b) => a + b) / settles.length);
    record('E15_perf_soak', 'settle_max_ms', settles.reduce((a, b) => a > b ? a : b));
    expect(isIntegerPage(c.page!), isTrue);
  });

  testWidgets('E16_builder_calls_per_frame [S5]', (tester) async {
    final probe = Probe();
    await pumpFixture(tester, probe);
    final c = controllerOf(tester);

    final m = await measure('E16_builder_calls_per_frame', () async {
      final sw = await flingRelease(tester, gestureStart(tester), -200, 3000);
      await awaitSettle(tester, c, since: sw, timeout: const Duration(seconds: 12));
    });
    expect(m['builder_calls_per_frame'] ?? 0, lessThanOrEqualTo(0.5));
  });

  testWidgets('E17_tap_to_select', (tester) async {
    await pumpCards(tester);
    expect(caption('Coral'), findsOneWidget);
    final c = controllerOf(tester);
    final start = c.page!;

    // A point on the right neighbour (Sage) the centre card does not cover.
    final target = tester.getCenter(find.text('Sage'));

    late int latencyMs;
    await measure('E17_tap_to_select', () async {
      final sw = Stopwatch()..start();
      await tester.tapAt(target);
      while (caption('Sage').evaluate().isEmpty && sw.elapsedMilliseconds < 600) {
        await tester.pump(frame);
      }
      latencyMs = sw.elapsedMilliseconds;
      record('E17_tap_to_select', 'tap_to_selected_ms', latencyMs);
      await awaitSettle(tester, c);
    });

    expect(caption('Sage'), findsOneWidget);
    expect(latencyMs, lessThan(600), reason: 'selection follows the tap within 600 ms');
    expect(c.page, start + 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('E18_controller_next_previous', (tester) async {
    final controller = FlywheelCarouselController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: FlywheelCarousel<String>(
              items: const ['0', '1', '2', '3', '4'],
              controller: controller,
              itemBuilder: (context, label, selected) => Container(
                color: selected ? Colors.orange : Colors.blueGrey,
                alignment: Alignment.center,
                child: Text(label),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final c = controllerOf(tester);

    Future<int> timed(Future<void> Function() move) async {
      final sw = Stopwatch()..start();
      final done = move();
      var finished = false;
      unawaited(done.whenComplete(() => finished = true));
      while (!finished && sw.elapsedMilliseconds < 2000) {
        await tester.pump(frame);
      }
      return sw.elapsedMilliseconds;
    }

    await measure('E18_controller_next_previous', () async {
      record('E18_controller_next_previous', 'next_1_ms', await timed(controller.next));
      record('E18_controller_next_previous', 'next_2_ms', await timed(controller.next));
      record('E18_controller_next_previous', 'previous_ms', await timed(controller.previous));
    });
    expect(controller.index, 1);
    expect(isIntegerPage(c.page!), isTrue);

    // 0 -> 4 of 5 is one page back, not four forward.
    controller.jumpToItem(0);
    await tester.pump();
    final before = c.page!;
    await measure('E18b_animate_to_item_shortest_path', () async {
      record(
        'E18b_animate_to_item_shortest_path',
        'animate_ms',
        await timed(() => controller.animateToItem(4)),
      );
    });
    expect(c.page, before - 1, reason: '0 -> 4 of 5 takes the one-page path backwards');
    expect(controller.index, 4);
    expect(tester.takeException(), isNull);
  });

  testWidgets('E19_records_swipe_updates_details', (tester) async {
    await tester.pumpWidget(const FlywheelExampleApp());
    await tester.pumpAndSettle();
    expect(find.text('Concentric Weather'), findsOneWidget);
    expect(find.text('1 / 7'), findsOneWidget);
    final c = controllerOf(tester);
    final start = c.page!;

    await measure('E19_records_swipe_updates_details', () async {
      // Records sizes its own pages, so read the fraction off the controller.
      await dragStill(tester, gestureStart(tester), -pageWidthOf(tester));
      await awaitSettle(tester, c);
      await tester.pumpAndSettle();
    });

    expect(c.page, start + 1);
    expect(find.text('Half a Horizon'), findsOneWidget);
    expect(find.text('2 / 7'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('E20_dial_preset_and_drag', (tester) async {
    await tester.pumpWidget(const FlywheelExampleApp());
    await tester.pumpAndSettle();
    await openTab(tester, 'Dial');
    expect(find.text('25:00'), findsOneWidget);
    final c = controllerOf(tester);

    await measure('E20_dial_preset_and_drag', () async {
      await tester.tap(find.text('45 min'));
      await awaitSettle(tester, c);
      await tester.pumpAndSettle();
      expect(find.text('45:00'), findsOneWidget);
      await dragStill(tester, gestureStart(tester), -90);
      await awaitSettle(tester, c);
    });

    expect(c.page, greaterThan(45));
    expect(find.text('${c.page!.round()}:00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('E21_playground_copy_and_reset', (tester) async {
    await tester.pumpWidget(const FlywheelExampleApp());
    await tester.pumpAndSettle();
    await openTab(tester, 'Playground');
    bool resetEnabled() =>
        tester.widget<OutlinedButton>(find.widgetWithText(OutlinedButton, 'Reset')).enabled;
    expect(resetEnabled(), isFalse);

    await tester.drag(find.byType(Slider).first, const Offset(80, 0));
    await tester.pumpAndSettle();
    expect(resetEnabled(), isTrue);

    // Capture the write instead of reading the device clipboard back.
    String? copied;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    await tester.tap(find.text('Copy code'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Copied'), findsOneWidget);
    expect(copied, contains('height: '));

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(resetEnabled(), isFalse);
    expect(tester.takeException(), isNull);
  });
}
