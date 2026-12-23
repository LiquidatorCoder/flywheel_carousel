# flywheel_carousel — agent working rules

Discovered from this repository on 2026-09-21. Everything here is observed, not assumed:
if a rule below is not backed by a file in this repo, it does not belong here.

## What this repo is

A **published Dart/Flutter widget package** (`flywheel_carousel`, version `0.2.0` in
`pubspec.yaml`): a free-spinning, arc-shaped carousel whose cards ride the rim of a large
invisible wheel, coasting under friction and snapping to the nearest card. Plus a demo app
under `example/`.

- Library source is small and flat — seven implementation files:
  - `lib/flywheel_carousel.dart` — the public export barrel. It exports exactly six symbols with
    explicit `show` clauses: `FlywheelCarousel`, `FlywheelCarouselController`, `FlywheelItemCard`,
    `FlywheelItemOffset`, `FreewheelPhysics`, `FlywheelItemBuilder`. Nothing else in `lib/src/` is
    reachable from outside the package.
  - `lib/src/flywheel_carousel.dart` — `FlywheelCarousel<T>`, a `StatefulWidget` wrapping a
    `PageController`. Stacked layers: an invisible `PageView.builder` that owns the gesture/scroll, a
    scroll-signal listener, and an `IgnorePointer`ed visual layer.
  - `lib/src/flywheel_wheel.dart` — `WheelGeometry` (arc placement, scale, opacity; shared by paint and
    hit-testing) and `FlywheelWheel<T>`, a `Flow` that repaints per frame and builds cards per crossing.
  - `lib/src/flywheel_item_offset.dart` — `FlywheelItemOffset` and `visualPageOf`, the wheel position
    including overscroll (`PageController.page` is clamped, so never paint from it directly).
  - `lib/src/flywheel_input.dart` — mouse wheel/trackpad signals, keyboard focus and focus ring.
  - `lib/src/flywheel_controller.dart` — `FlywheelCarouselController`.
  - `lib/src/flywheel_physics.dart` — `FreewheelPhysics`, a `ScrollPhysics` subclass overriding
    `createBallisticSimulation` (friction coast + eased settle).
  - `lib/src/flywheel_item_card.dart` — `FlywheelItemCard`, an optional opinionated
    `leading + title + subtitle + indicator` layout. The only file that imports
    `package:flutter/material.dart`; everything else imports `package:flutter/widgets.dart`.
- **Zero third-party dependencies.** `pubspec.yaml` declares only the Flutter SDK, plus
  `flutter_test` and `flutter_lints ^6.0.0` as dev dependencies. There is no network,
  auth, storage, crypto, platform-channel or codegen surface anywhere in this package.
- SDK constraints (`pubspec.yaml`): Dart `^3.11.1`, Flutter `>=3.0.0`.
- Demo app: `example/` — its own pubspec (`publish_to: "none"`), depends on the package by
  `path: ../`, and includes `package:flutter_lints/flutter.yaml` directly rather than the
  root `analysis_options.yaml`. It ships **`ios/` and `web/` runners** only; nothing in this repo
  builds an Android artifact.
- Lints: the root `analysis_options.yaml` includes `package:flutter_lints/flutter.yaml`
  and turns on seven additional rules by hand (`prefer_const_constructors`,
  `prefer_const_literals_to_create_immutables`, `prefer_const_declarations`,
  `avoid_unnecessary_containers`, `sized_box_for_whitespace`,
  `use_key_in_widget_constructors`). `example/analysis_options.yaml` does **not** include
  the root file, so the demo app is analysed against plain `flutter_lints` only.
- `demo/` holds README media. `records.gif`, `dial.gif` and `cards.gif` are embedded by the README; `1-3.gif`
  and `1-3.mov` are the 0.1.0 recordings, still linked from the published 0.1.0 page. `.pubignore` keeps all of
  those out of the archive. `screenshot-*.png` are listed under `screenshots:` in `pubspec.yaml`, so
  `flutter pub publish` validates them.

**The package is published to pub.dev.** `lib/`'s public surface, `pubspec.yaml`'s
version/metadata, `CHANGELOG.md` and `LICENSE` are therefore a release path, not ordinary
source — see `.claude/docs/routing.yaml`.

## Commands (the real ones)

CI is `.github/workflows/ci.yml` (push to `main` and every pull request): format, analyze,
test, example analyze, publish dry-run, and a check that analyze left the options files
untouched. There is no Makefile and no script runner. These are the actual toolchain commands
(Flutter 3.44.3 stable, Dart 3.12.2 at bootstrap):

| Purpose | Command |
|---|---|
| Static analysis | `flutter analyze` |
| Format check | `dart format --output=none --set-exit-if-changed .` |
| Format (write) | `dart format .` |
| Tests | `flutter test` |
| Demo app analysis | `flutter analyze` from `example/` |
| Release dry-run | `flutter pub publish --dry-run` |
| Dependencies | `flutter pub get` |

Run them through `tool/harness/verify <tier>` rather than one at a time — that is what the
completion gate reads.

## The generated-files trap (read this before running anything)

This repo **tracks files that its own toolchain rewrites**:

- `.dart_tool/package_config.json`, `.dart_tool/package_graph.json`, `.dart_tool/version`
- `pubspec.lock` and `example/pubspec.lock`

The root `.gitignore` contained only `build/*` at bootstrap, so `.dart_tool/` was committed
in the initial commit. The consequence is concrete and was observed during bootstrap:
**running `flutter analyze` (or anything else that implies `flutter pub get`) dirties the
working tree** with five modified tracked files, none of them source.

- That churn is *not* a change you made. Do not commit it as part of a feature, and do not
  "fix" it by reformatting or re-resolving on purpose.
- `tool/harness/lib/classify.mjs` excludes these paths from every workspace fingerprint
  (`FINGERPRINT_EXCLUDE_PREFIXES`), so the completion gate does not read pub-resolution
  noise as a workspace change.
- `git checkout -- .dart_tool pubspec.lock example/pubspec.lock` restores them.
- Removing `.dart_tool/` from tracking would be a reasonable cleanup, but it is a
  repository decision, not a harness one. The bootstrap deliberately did not make it.

## Test layout

`test/` holds flutter_test unit and widget tests, one file per concern (physics, wheel, perf, tap,
input, keyboard, semantics, rtl, overscroll, settled, robustness, ...); shared helpers are in
`flywheel_test_support.dart`. `flywheel_perf_test.dart` pins the arc transforms and opacity of the
default look, so a failure there means consumers' visuals changed. `example/test/` lays out every demo at
several sizes, and `example/integration_test/` is the on-simulator suite. There are **no golden tests**.

Not covered by unit tests: how a real fling feels, and real browser input. Check those by hand.

## Architecture conventions

Observable, and deliberately short — this is a small widget package, not a layered app:

- `lib/flywheel_carousel.dart` exports the public API with explicit `show` clauses.
  Anything not named there is internal; adding, removing or renaming a `show` entry is a
  public-API change.
- `lib/src/` holds the implementation. Private types there are `_`-prefixed (`_Slot`,
  `_WheelFlowDelegate`, `_FlywheelCarouselState`) and are genuinely private.
- Only `flywheel_item_card.dart` imports `package:flutter/material.dart`. The carousel,
  the wheel and the physics import `package:flutter/widgets.dart` and take their colours
  and text styles from the caller's `itemBuilder`. **Keep it that way** — "theme-agnostic"
  is a documented selling point in `README.md`, and pulling Material into the core would
  quietly break it.
- The gesture layer and the visual layer are separate on purpose: the `PageView` is
  invisible (`SizedBox.shrink` items) and the cards are painted by a second, pointer-inert
  layer reading the same `PageController`. Do not merge them.
- `example/` must never be imported by `lib/`. The dependency runs one way only.

There is no state-management, DI, routing or persistence convention in this repo — do not
introduce one as a side effect of another change.

## Rules for agents

- Never edit `example/` to make a `lib/` change look like it works; fix `lib/`.
- A change to `lib/flywheel_carousel.dart`'s `show` lists, to `FlywheelCarousel`'s or
  `FlywheelItemCard`'s constructor parameters or their **default values**, to
  `FlywheelItemBuilder`'s signature, to `FreewheelPhysics`'s constructor, or to
  `pubspec.yaml`'s `version` is a **release-path** change: full tier, and `CHANGELOG.md`
  gets an entry in the same change.
- The tunable defaults (`height: 230`, `cardHeight: 200`, `viewportFraction: 0.65`,
  `angularStep: 0.42`, `wheelRadius: 320`, `visibleSlots: 2`, `dragCoefficient: 0.35`,
  `loop: true`) are documented in `README.md`'s API table **and** in `CHANGELOG.md`.
  Changing one silently changes every consumer's visuals on upgrade, and leaves the README
  wrong. Change the code, the table and the changelog together.
- Constructor `assert`s catch bad values in debug; release builds must still not throw. An empty
  `items` list is valid. Do not remove an assert without replacing the guarantee.
- Do not regenerate or rename files in `demo/` unless asked.
- `.dart_tool/`, `pubspec.lock` and `example/pubspec.lock` are tracked-but-generated — see
  the trap section above. They are never part of a deliberate change set.

## Known baseline (2026-11-06, after the e2e-tooling change)

All of these pass on a clean checkout:

| Check | Result |
|---|---|
| `dart format --output=none --set-exit-if-changed .` | passes — `formatter: page_width: 100` is set in both `analysis_options.yaml` files |
| `flutter analyze` | clean; no longer rewrites the options files (the `analyzer: exclude:` block Flutter 3.47 inserts is committed) |
| `flutter test` | green |
| `flutter pub publish --dry-run` | passes; `.pubignore` drops `demo/*.mov`, agent docs and `tool/` (archive ~6 MB to ~1 MB) |

`.pubignore` makes pub ignore `.gitignore`, so keep its rules in sync with it.
