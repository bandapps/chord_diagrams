import 'package:flutter/widgets.dart';

import 'chord_diagrams_api.dart';
import 'chord_diagrams_settings.dart';
import 'chord_play_button.dart';
import 'chord_svg_painter_cache.dart';
import 'guitar_sound.dart';
import 'instrument.dart';

/// Renders a chord diagram as a widget.
///
/// ```dart
/// ChordDiagram(chord: 'G', width: 300)
/// ChordDiagram(chord: 'C', width: 200, instrument: Instrument.ukulele)
/// ChordDiagram(chord: 'G', width: 300, horizontal: true)
/// ChordDiagram(chord: 'G', width: 300, showPlayButton: true)
/// ```
class ChordDiagram extends StatelessWidget {
  const ChordDiagram({
    super.key,
    required this.chord,
    this.position = 0,
    this.instrument = Instrument.guitar,
    this.width,
    this.height,
    this.horizontal = false,
    this.showPlayButton = false,
    this.guitarSound = GuitarSound.standard,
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

  /// Draws the neck sideways: frets run left to right with the nut on the
  /// left, and the first string (guitar high E, ukulele A) is on top, as in
  /// tablature. Defaults to `false` (vertical).
  final bool horizontal;

  /// Shows a button in the corner of the diagram that plays the chord, one
  /// string after another, and highlights the playing string. Defaults to
  /// `false`.
  ///
  /// Colors: [ChordDiagramsSettings.setPlayButtonColor],
  /// [ChordDiagramsSettings.setPlayButtonIconColor] and
  /// [ChordDiagramsSettings.setStringHighlightColor].
  final bool showPlayButton;

  /// The sound of the play button. Has no effect on the ukulele.
  final GuitarSound guitarSound;

  @override
  Widget build(BuildContext context) {
    final String svg;
    try {
      switch (instrument) {
        case Instrument.guitar:
          svg = ChordDiagrams.guitar(
            chord,
            position: position,
            horizontal: horizontal,
          );
        case Instrument.ukulele:
          svg = ChordDiagrams.ukulele(
            chord,
            position: position,
            horizontal: horizontal,
          );
      }
    } on StateError {
      assert(() {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: StateError(
              'ChordDiagram: call ChordDiagrams.ensureInitialized() before using this widget.',
            ),
            library: 'chord_diagrams',
          ),
        );
        return true;
      }());
      return const SizedBox.shrink();
    }
    if (svg.isEmpty) return const SizedBox.shrink();
    // "h:" prefix keeps horizontal painters apart from the vertical ones
    // cached under the same chord and position.
    final cacheKey =
        '${horizontal ? 'h:' : ''}'
        '${instrument.index}:${chord.trim()}:$position:${ChordDiagramsSettings.generation}';
    final painter = ChordSvgPainterCache.get(svg, cacheKey: cacheKey);
    final ar = painter.aspectRatio;
    final w = width ?? (height != null ? height! * ar : null);
    final h = height ?? (width != null ? width! / ar : null);
    return SizedBox(
      width: w,
      height: h,
      child: showPlayButton
          ? PlayableChordDiagram(
              painter: painter,
              chord: chord,
              position: position,
              instrument: instrument,
              horizontal: horizontal,
              guitarSound: instrument == Instrument.guitar
                  ? guitarSound
                  : GuitarSound.standard,
            )
          : CustomPaint(painter: painter),
    );
  }
}
