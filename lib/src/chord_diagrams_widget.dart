import 'package:flutter/widgets.dart';

import 'chord_diagrams_api.dart';
import 'chord_diagrams_settings.dart';
import 'chord_svg_painter_cache.dart';
import 'instrument.dart';

/// Renders a chord diagram as a widget.
///
/// ```dart
/// ChordDiagram(chord: 'G', width: 300)
/// ChordDiagram(chord: 'C', width: 200, instrument: Instrument.ukulele)
/// ```
class ChordDiagram extends StatelessWidget {
  const ChordDiagram({
    super.key,
    required this.chord,
    this.position = 0,
    this.instrument = Instrument.guitar,
    this.width,
    this.height,
  });

  /// The chord label (e.g. `'G'`, `'Am7'`, `'F#m'`).
  final String chord;

  /// Zero-based voicing index. Defaults to 0 (most common shape).
  final int position;

  /// The instrument to render the chord for.
  final Instrument instrument;

  /// Rendered width in logical pixels. Height is derived from the aspect ratio.
  final double? width;

  /// Rendered height in logical pixels. Width is derived from the aspect ratio.
  final double? height;

  @override
  Widget build(BuildContext context) {
    final String svg;
    try {
      switch (instrument) {
        case Instrument.guitar:
          svg = ChordDiagrams.guitar(chord, position: position);
        case Instrument.ukulele:
          svg = ChordDiagrams.ukulele(chord, position: position);
      }
    } on StateError {
      assert(() {
        FlutterError.reportError(FlutterErrorDetails(
          exception: StateError(
            'ChordDiagram: call ChordDiagrams.ensureInitialized() before using this widget.',
          ),
          library: 'chord_diagrams',
        ));
        return true;
      }());
      return const SizedBox.shrink();
    }
    if (svg.isEmpty) return const SizedBox.shrink();
    final cacheKey =
        '${instrument.index}:${chord.trim()}:$position:${ChordDiagramsSettings.generation}';
    final painter = ChordSvgPainterCache.get(svg, cacheKey: cacheKey);
    final ar = painter.aspectRatio;
    final w = width ?? (height != null ? height! * ar : null);
    final h = height ?? (width != null ? width! / ar : null);
    return SizedBox(
      width: w,
      height: h,
      child: CustomPaint(painter: painter),
    );
  }
}
