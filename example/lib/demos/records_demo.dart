import 'dart:math' as math;

import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flywheel_carousel/flywheel_carousel.dart';

import '../covers.dart';
import '../theme.dart';
import 'demo_layout.dart';

typedef _Cover =
    CoverPainter Function(List<Color> colors, ValueListenable<double> offset, double depth);

/// An invented record.
class Record {
  const Record(this.title, this.artist, this.year, this.colors, this.tint, this.deep, this.cover);

  final String title;
  final String artist;
  final int year;

  /// Sleeve palette: background first.
  final List<Color> colors;

  /// Washes the page while this record is centred.
  final Color tint;

  /// Text tint for the light theme (the dark theme lightens [tint]).
  final Color deep;

  // ignore: library_private_types_in_public_api
  final _Cover cover;
}

const records = <Record>[
  Record(
    'Concentric Weather',
    'The Quiet Antennas',
    2021,
    [Color(0xFFEFE3CC), Color(0xFFD97757), Color(0xFF8E3B2F), Color(0xFF22333B)],
    Color(0xFFD97757),
    Color(0xFF7A331F),
    ArcsCover.new,
  ),
  Record(
    'Half a Horizon',
    'Ostrel Vane',
    2019,
    [Color(0xFF1F2A44), Color(0xFFF2B950), Color(0xFF3D6A73), Color(0xFF16303A)],
    Color(0xFF5B78C4),
    Color(0xFF27355C),
    HorizonCover.new,
  ),
  Record(
    'Dot Matrix Summer',
    'Pocket Meridian',
    2023,
    [Color(0xFFE9C84A), Color(0xFF3A3424), Color(0xFFE4572E), Color(0xFF2F6F62)],
    Color(0xFFE0B52C),
    Color(0xFF6A5208),
    DotsCover.new,
  ),
  Record(
    'Undertow Lessons',
    'Cobalt Orchard',
    2018,
    [Color(0xFFD5E6E3), Color(0xFF3E8E93), Color(0xFF14505C), Color(0xFFF08A5D)],
    Color(0xFF3E9CA2),
    Color(0xFF10505A),
    WavesCover.new,
  ),
  Record(
    'Torn Paper Radio',
    'Neon Tamarack',
    2022,
    [Color(0xFFF1EDE4), Color(0xFFE35D6A), Color(0xFF6B2D5C), Color(0xFF1D1B26)],
    Color(0xFFC85A8E),
    Color(0xFF6B2D5C),
    TornCover.new,
  ),
  Record(
    'Slow Orbit Club',
    'Vellum Sines',
    2020,
    [Color(0xFF16181D), Color(0xFF6C7A89), Color(0xFFD9D2C3), Color(0xFF9DC3A0)],
    Color(0xFF7D9A8C),
    Color(0xFF2F463C),
    OrbitsCover.new,
  ),
  Record(
    'The Colour of Tuesday',
    'Marrow & Finch',
    2024,
    [Color(0xFFF4EFE6), Color(0xFF7A9E5F), Color(0xFF356859), Color(0xFFD9A441)],
    Color(0xFF86A85C),
    Color(0xFF34511F),
    ColumnsCover.new,
  ),
];

/// The showpiece: sleeves in a crate, with parallax art from
/// `FlywheelItemOffset` and a page that takes on each record's colour.
class RecordsDemo extends StatefulWidget {
  const RecordsDemo({super.key});

  @override
  State<RecordsDemo> createState() => _RecordsDemoState();
}

class _RecordsDemoState extends State<RecordsDemo> {
  /// The wheel's live position in items, published by the cards. Drives the
  /// tint without rebuilding anything.
  final _position = ValueNotifier<double>(0);
  final _settled = ValueNotifier<int>(0);
  final _spinning = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _position.dispose();
    _settled.dispose();
    _spinning.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (n is ScrollStartNotification) _spinning.value = true;
    if (n is ScrollEndNotification) _spinning.value = false;
    return false;
  }

  /// One more than fits on screen.
  static int _slots(double width) => width > 900 ? 4 : 3;

  Widget _wheel(double width, double side) => NotificationListener<ScrollNotification>(
    onNotification: _onScroll,
    child: FlywheelCarousel<Record>(
      items: records,
      height: side + 76,
      cardHeight: side + 32,
      viewportFraction: math.min(0.62, (side + 12) / width),
      angularStep: 0.36,
      wheelRadius: side * 2.3,
      // One more than fits on screen; the outermost is the one that fades.
      visibleSlots: _slots(width),
      sideScale: 0.86,
      sideOpacity: 1,
      semanticLabel: 'Records',
      onTick: HapticFeedback.selectionClick,
      onSettled: (i) => _settled.value = i,
      itemBuilder: (context, record, isSelected) => _Sleeve(
        record: record,
        index: records.indexOf(record),
        side: side,
        position: _position,
        goneAt: _slots(width).toDouble(),
      ),
    ),
  );

  Widget _details(CrossAxisAlignment align) => ValueListenableBuilder<bool>(
    valueListenable: _spinning,
    builder: (context, spinning, child) => AnimatedOpacity(
      opacity: spinning ? 0.4 : 1,
      duration: Tokens.motion(context, Tokens.fast),
      curve: Tokens.ease,
      child: child,
    ),
    child: ValueListenableBuilder<int>(
      valueListenable: _settled,
      builder: (context, index, _) => _Details(index: index, position: _position, align: align),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final inset = MediaQuery.paddingOf(context);
    return CustomPaint(
      key: const ValueKey('records-tint'),
      painter: _TintPainter(_position, theme.colorScheme.surface, theme.brightness),
      child: LayoutBuilder(
        builder: (context, full) {
          final page = full.deflate(inset);
          // Short and wide (a landscape phone): details go beside the crate.
          final beside = page.maxHeight < 420 && page.maxWidth > page.maxHeight * 1.6;
          final width = beside ? page.maxWidth * 0.62 : page.maxWidth;
          final wide = page.maxWidth > 900 && page.maxHeight > 560;
          final side = beside
              ? math.max(140.0, math.min(228.0, page.maxHeight - 84))
              : wide
              ? 228 * wheelScale(page)
              // The sleeve shrinks for short and narrow screens.
              : math.max(140.0, math.min(240.0, math.min(width * 0.64, page.maxHeight * 0.36)));
          if (!beside) {
            return WheelStage(
              anchor: (_) => 30 + side / 2,
              builder: (context, _) => [
                _wheel(width, side),
                const SizedBox(height: 32),
                _details(CrossAxisAlignment.center),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                // From the screen edge, so sleeves do not end at the inset.
                width: inset.left + width,
                child: ClipRect(
                  // A short fade, so sleeves do not end on a hard edge.
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (bounds) => LinearGradient(
                      colors: const [Colors.black, Colors.black, Colors.transparent],
                      stops: [0, 1 - 24 / bounds.width, 1],
                    ).createShader(bounds),
                    child: SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(inset.left, 8, 0, inset.bottom),
                      child: _wheel(width, side),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      32,
                      16,
                      Tokens.gutter + inset.right,
                      16 + inset.bottom,
                    ),
                    child: _details(CrossAxisAlignment.start),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The blend of [pick] between the two records either side of [position].
Color _blend(double position, Color Function(Record) pick) {
  final at = position % records.length;
  final from = at.floor();
  return Color.lerp(
    pick(records[from % records.length]),
    pick(records[(from + 1) % records.length]),
    at - from,
  )!;
}

/// The page colour at [position], below the header fade.
Color _pageTint(double position, Color paper, Brightness brightness) => Color.lerp(
  paper,
  _blend(position, (r) => r.tint),
  brightness == Brightness.light ? 0.26 : 0.22,
)!;

class _TintPainter extends CustomPainter {
  _TintPainter(this.position, this.paper, this.brightness) : super(repaint: position);

  final ValueListenable<double> position;
  final Color paper;
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final tint = _pageTint(position.value, paper, brightness);
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [paper, tint, tint],
          // Fades in from the header so there is no seam.
          stops: const [0, 0.35, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(_TintPainter old) => old.paper != paper || old.brightness != brightness;
}

class _Sleeve extends StatefulWidget {
  const _Sleeve({
    required this.record,
    required this.index,
    required this.side,
    required this.position,
    required this.goneAt,
  });

  final double goneAt;
  final Record record;
  final int index;
  final double side;
  final ValueNotifier<double> position;

  @override
  State<_Sleeve> createState() => _SleeveState();
}

class _SleeveState extends State<_Sleeve> {
  ValueListenable<double>? _offset;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final offset = FlywheelItemOffset.of(context);
    if (offset == _offset) return;
    _offset?.removeListener(_publish);
    _offset = offset..addListener(_publish);
  }

  @override
  void dispose() {
    _offset?.removeListener(_publish);
    super.dispose();
  }

  // Any card can tell where the wheel is: its own index minus its distance
  // from the centre. Called on scroll, never during build.
  void _publish() => widget.position.value = (widget.index - _offset!.value) % records.length;

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final side = widget.side;
    final offset = _offset!;
    final theme = Theme.of(context);
    Color veil() => _pageTint(widget.position.value, theme.colorScheme.surface, theme.brightness);
    return Semantics(
      label: '${record.title} by ${record.artist}',
      child: Center(
        child: SizedBox(
          width: side,
          height: side + 30,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // The record slides out of the sleeve as it reaches the centre.
              Positioned(
                left: side * 0.05,
                top: 30,
                width: side * 0.9,
                height: side * 0.9,
                child: AnimatedBuilder(
                  animation: offset,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, -28 * (1 - (offset.value.abs() * 2).clamp(0.0, 1.0))),
                    child: child,
                  ),
                  child: DepthVeil(
                    width: side * 0.9,
                    height: side * 0.9,
                    radius: side * 0.45,
                    color: veil,
                    repaint: widget.position,
                    goneAt: widget.goneAt,
                    child: CustomPaint(
                      size: Size.square(side * 0.9),
                      painter: VinylPainter(record.tint),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: side,
                child: DepthVeil(
                  width: side,
                  height: side,
                  radius: 6,
                  color: veil,
                  repaint: widget.position,
                  goneAt: widget.goneAt,
                  child: DecoratedBox(
                    decoration: const BoxDecoration(
                      borderRadius: BorderRadius.all(Radius.circular(6)),
                      boxShadow: [
                        BoxShadow(color: Color(0x40000000), blurRadius: 18, offset: Offset(0, 8)),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: const BorderRadius.all(Radius.circular(6)),
                      child: CustomPaint(
                        painter: record.cover(
                          record.colors,
                          offset,
                          MediaQuery.disableAnimationsOf(context) ? 0 : 1,
                        ),
                        // Sleeve lettering on its paper strip: part of the art,
                        // so it does not scale.
                        child: ExcludeSemantics(
                          child: Align(
                            alignment: Alignment.topLeft,
                            child: Container(
                              height: CoverPainter.strip,
                              width: side,
                              alignment: Alignment.centerLeft,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              child: Text(
                                record.artist.toUpperCase(),
                                textScaler: TextScaler.noScaling,
                                maxLines: 1,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                  color: Tokens.ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.index, required this.position, required this.align});

  final int index;
  final ValueListenable<double> position;
  final CrossAxisAlignment align;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final light = Theme.of(context).brightness == Brightness.light;
    final record = records[index];
    return Caption(
      title: record.title,
      index: index,
      count: records.length,
      align: align,
      line: AnimatedBuilder(
        animation: position,
        builder: (context, _) => Text(
          '${record.artist} · ${record.year}',
          textAlign: align == CrossAxisAlignment.start ? TextAlign.start : TextAlign.center,
          style: text.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: light
                ? _blend(position.value, (r) => r.deep)
                : Color.lerp(_blend(position.value, (r) => r.tint), Tokens.chalk, 0.5),
          ),
        ),
      ),
    );
  }
}
