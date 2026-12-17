import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'chord_audio_player.dart';
import 'chord_diagrams_api.dart';
import 'chord_diagrams_settings.dart';
import 'chord_svg_painter.dart';
import 'chord_svg_painter_cache.dart';
import 'guitar_sound.dart';
import 'instrument.dart';

/// A chord diagram with a play button that highlights the playing string.
///
class PlayableChordDiagram extends StatefulWidget {
  const PlayableChordDiagram({
    super.key,
    required this.painter,
    required this.chord,
    required this.position,
    required this.instrument,
    required this.horizontal,
    required this.guitarSound,
  });

  final ChordSvgPainter painter;
  final String chord;
  final int position;
  final Instrument instrument;
  final bool horizontal;
  final GuitarSound guitarSound;

  @override
  State<PlayableChordDiagram> createState() => _PlayableChordDiagramState();
}

class _PlayableChordDiagramState extends State<PlayableChordDiagram> {
  // Identifies this diagram, with its current chord, to the shared player.
  var _owner = Object();

  @override
  void didUpdateWidget(PlayableChordDiagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.chord != oldWidget.chord ||
        widget.position != oldWidget.position ||
        widget.instrument != oldWidget.instrument ||
        widget.guitarSound != oldWidget.guitarSound) {
      _release();
      _owner = Object();
    }
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  // Stopping notifies the other diagrams, which must not rebuild while the
  // framework is still building or disposing this one.
  void _release() {
    final owner = _owner;
    scheduleMicrotask(() => ChordAudioPlayer.stop(owner));
  }

  void _toggle(bool playing) {
    if (playing) {
      ChordAudioPlayer.stop(_owner);
    } else {
      ChordAudioPlayer.play(
        widget.chord,
        position: widget.position,
        instrument: widget.instrument,
        guitarSound: widget.guitarSound,
        owner: _owner,
      );
    }
  }

  ChordSvgPainter? _highlight(int? stringIndex) {
    if (stringIndex == null) return null;
    final svg = ChordDiagrams.getHighlightSvg(
      widget.chord,
      position: widget.position,
      instrument: widget.instrument,
      horizontal: widget.horizontal,
      stringIndex: stringIndex,
    );
    return ChordSvgPainterCache.get(
      svg,
      cacheKey: 'hl:$stringIndex:${widget.horizontal}:'
          '${widget.instrument.index}:${widget.chord.trim()}:'
          '${widget.position}:${ChordDiagramsSettings.generation}',
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ChordPlayback?>(
      valueListenable: ChordAudioPlayer.playback,
      builder: (context, playback, _) {
        final playing = identical(playback?.owner, _owner);
        final placement = _ButtonPlacement.of(horizontal: widget.horizontal);
        return CustomPaint(
          painter: widget.painter,
          foregroundPainter:
              playing ? _highlight(playback!.stringIndex) : null,
          child: CustomSingleChildLayout(
            delegate: _CornerLayout(
              widget.painter.viewBoxSize,
              top: placement.top,
            ),
            child: _buildButton(playing, placement),
          ),
        );
      },
    );
  }

  Widget _buildButton(bool playing, _ButtonPlacement placement) {
    return Semantics(
      button: true,
      label: '${playing ? 'Stop' : 'Play'} ${widget.chord}',
      textDirection: TextDirection.ltr,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _toggle(playing),
          child: CustomPaint(
            painter: _PlayIconPainter(
              circleColor: ChordSvgPainter.parseColor(
                ChordDiagramsSettings.playButtonColor,
              ),
              iconColor: ChordSvgPainter.parseColor(
                ChordDiagramsSettings.playButtonIconColor,
              ),
              placement: placement,
              playing: playing,
            ),
          ),
        ),
      ),
    );
  }
}

// In diagram units. The tap area is larger than the visible circle.
const _tapExtent = 14.0;

/// Where the button fits without covering anything, in diagram units.
enum _ButtonPlacement {
  /// Vertical: below the strings, beside the tuning labels.
  vertical(top: false, diameter: 9, margin: 1),

  /// Horizontal: beside the title.
  besideTitle(top: true, diameter: 9, margin: 1),

  /// Horizontal without title: there is no room at the top, and at the bottom
  /// a slightly smaller circle just fits beside a dot on the last fret.
  belowNeck(top: false, diameter: 7.4, margin: 0.5);

  const _ButtonPlacement({
    required this.top,
    required this.diameter,
    required this.margin,
  });

  factory _ButtonPlacement.of({required bool horizontal}) {
    if (!horizontal) return vertical;
    return ChordDiagramsSettings.hideTitle ? belowNeck : besideTitle;
  }

  /// Top right corner instead of the bottom right one.
  final bool top;
  final double diameter;
  final double margin;
}

class _CornerLayout extends SingleChildLayoutDelegate {
  _CornerLayout(this.viewBox, {required this.top});

  final Size viewBox;
  final bool top;

  // Same scaling as ChordSvgPainter: uniform, aligned top left.
  double _scale(Size size) =>
      math.min(size.width / viewBox.width, size.height / viewBox.height);

  // Same size the diagram has without a button.
  @override
  Size getSize(BoxConstraints constraints) => constraints.smallest;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tight(
        Size.square(_tapExtent * _scale(constraints.smallest)),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final diagram = viewBox * _scale(size);
    return Offset(
      diagram.width - childSize.width,
      top ? 0 : diagram.height - childSize.height,
    );
  }

  @override
  bool shouldRelayout(_CornerLayout oldDelegate) =>
      viewBox != oldDelegate.viewBox || top != oldDelegate.top;
}

class _PlayIconPainter extends CustomPainter {
  _PlayIconPainter({
    required this.circleColor,
    required this.iconColor,
    required this.placement,
    required this.playing,
  });

  final Color circleColor;
  final Color iconColor;
  final _ButtonPlacement placement;
  final bool playing;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / _tapExtent;
    final radius = placement.diameter / 2 * unit;
    final inset = placement.margin * unit + radius;
    final center = Offset(
      size.width - inset,
      placement.top ? inset : size.height - inset,
    );
    canvas.drawCircle(center, radius, Paint()..color = circleColor);

    if (playing) {
      canvas.drawRect(
        Rect.fromCircle(center: center, radius: radius * 0.36),
        Paint()..color = iconColor,
      );
      return;
    }

    // Equilateral triangle around the circle's center.
    final r = radius * 0.55;
    final triangle = Path()
      ..moveTo(center.dx + r, center.dy)
      ..lineTo(center.dx - r / 2, center.dy - r * 0.866)
      ..lineTo(center.dx - r / 2, center.dy + r * 0.866)
      ..close();
    canvas.drawPath(triangle, Paint()..color = iconColor);
  }

  @override
  bool shouldRepaint(_PlayIconPainter oldDelegate) =>
      circleColor != oldDelegate.circleColor ||
      iconColor != oldDelegate.iconColor ||
      placement != oldDelegate.placement ||
      playing != oldDelegate.playing;
}
