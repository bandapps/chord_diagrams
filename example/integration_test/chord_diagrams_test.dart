import 'package:chord_diagrams/chord_diagrams.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await ChordDiagrams.ensureInitialized();
  });

  group('known chords', () {
    testWidgets('G major has multiple positions', (tester) async {
      expect(ChordDiagrams.getPositionCount('G'), greaterThanOrEqualTo(3));
    });

    testWidgets('A major has 4 positions', (tester) async {
      expect(ChordDiagrams.getPositionCount('A'), 4);
    });

    testWidgets('Em7 has 5 positions', (tester) async {
      expect(ChordDiagrams.getPositionCount('Em7'), 5);
    });

    testWidgets('Fm has 4 positions', (tester) async {
      expect(ChordDiagrams.getPositionCount('Fm'), 4);
    });

    testWidgets('common chords all have positions', (tester) async {
      const chords = [
        'C', 'D', 'E', 'F', 'G', 'A', 'B',
        'Am', 'Dm', 'Em',
        'C7', 'G7', 'D7', 'A7', 'E7',
      ];
      for (final chord in chords) {
        expect(ChordDiagrams.getPositionCount(chord), greaterThan(0),
            reason: '$chord should have positions');
      }
    });
  });

  group('enharmonic mapping', () {
    testWidgets('Gb resolves to F# voicings', (tester) async {
      expect(ChordDiagrams.getPositionCount('Gb'), greaterThan(0));
      expect(
        ChordDiagrams.getPositionCount('Gb'),
        ChordDiagrams.getPositionCount('F#'),
      );
    });

    testWidgets('Db resolves to C# voicings', (tester) async {
      expect(ChordDiagrams.getPositionCount('Db'), greaterThan(0));
      expect(
        ChordDiagrams.getPositionCount('Db'),
        ChordDiagrams.getPositionCount('C#'),
      );
    });

    testWidgets('G# resolves to Ab voicings', (tester) async {
      expect(ChordDiagrams.getPositionCount('G#'), greaterThan(0));
      expect(
        ChordDiagrams.getPositionCount('G#'),
        ChordDiagrams.getPositionCount('Ab'),
      );
    });

    testWidgets('A# resolves to Bb voicings', (tester) async {
      expect(ChordDiagrams.getPositionCount('A#'), greaterThan(0));
      expect(
        ChordDiagrams.getPositionCount('A#'),
        ChordDiagrams.getPositionCount('Bb'),
      );
    });

    testWidgets('D# resolves to Eb voicings', (tester) async {
      expect(ChordDiagrams.getPositionCount('D#'), greaterThan(0));
      expect(
        ChordDiagrams.getPositionCount('D#'),
        ChordDiagrams.getPositionCount('Eb'),
      );
    });

    testWidgets('enharmonic suffix works (Dbm = C#m)', (tester) async {
      expect(ChordDiagrams.getPositionCount('Dbm'), greaterThan(0));
      expect(
        ChordDiagrams.getPositionCount('Dbm'),
        ChordDiagrams.getPositionCount('C#m'),
      );
    });
  });

  group('SVG output', () {
    testWidgets('SVG contains expected structure', (tester) async {
      final svg = ChordDiagrams.guitar('G');
      expect(svg, contains('<svg'));
      expect(svg, contains('</svg>'));
      expect(svg, contains('viewBox'));
    });

    testWidgets('SVG title shows chord name', (tester) async {
      expect(ChordDiagrams.guitar('G'), contains('>G</text>'));
    });

    testWidgets('minor chord title shows minor', (tester) async {
      expect(ChordDiagrams.guitar('Am'), contains('>Am</text>'));
    });

    testWidgets('enharmonic chord preserves display name', (tester) async {
      final svg = ChordDiagrams.guitar('Gb');
      expect(svg, contains('Gb'));
      expect(svg, isNot(contains('F#')));
    });

    testWidgets('different positions produce different SVGs', (tester) async {
      final svg0 = ChordDiagrams.guitar('G', position: 0);
      final svg1 = ChordDiagrams.guitar('G', position: 1);
      expect(svg0, isNotEmpty);
      expect(svg1, isNotEmpty);
      expect(svg0, isNot(equals(svg1)));
    });

    testWidgets('all positions for A produce valid SVGs', (tester) async {
      final count = ChordDiagrams.getPositionCount('A');
      for (var i = 0; i < count; i++) {
        final svg = ChordDiagrams.guitar('A', position: i);
        expect(svg, isNotEmpty, reason: 'A position $i should produce SVG');
        expect(svg, contains('<svg'));
      }
    });
  });

  group('input validation (native)', () {
    testWidgets('invalid chord returns empty', (tester) async {
      expect(ChordDiagrams.guitar('Xyz'), isEmpty);
    });

    testWidgets('position count is zero for invalid chord', (tester) async {
      expect(ChordDiagrams.getPositionCount('Xyz'), 0);
    });

    testWidgets('out of range position returns empty', (tester) async {
      final count = ChordDiagrams.getPositionCount('G');
      expect(ChordDiagrams.guitar('G', position: count), isEmpty);
    });
  });

  group('SVG structure snapshots', () {
    testWidgets('A major pos 0: muted string marker', (tester) async {
      expect(ChordDiagrams.guitar('A'), contains('>x</text>'));
    });

    testWidgets('A major pos 0: open string circles', (tester) async {
      final svg = ChordDiagrams.guitar('A');
      expect(svg, contains('fill="transparent"'));
      expect(svg, contains('r="2"'));
    });

    testWidgets('A major pos 0: fretted string circles', (tester) async {
      expect(ChordDiagrams.guitar('A'), contains('r="4"'));
    });

    testWidgets('A major pos 0: nut bar (baseFret=1)', (tester) async {
      expect(ChordDiagrams.guitar('A'), contains('stroke-width="2"'));
    });

    testWidgets('A major pos 0: has finger numbers', (tester) async {
      expect(ChordDiagrams.guitar('A'), contains('fill="#FFFFFF"'));
    });

    testWidgets('Fm pos 0: barre chord has barre rect', (tester) async {
      expect(ChordDiagrams.guitar('Fm'), contains('height="8.25"'));
    });

    testWidgets('Fm pos 0: capo indicator', (tester) async {
      expect(ChordDiagrams.guitar('Fm'), contains('fill-opacity="0.2"'));
    });

    testWidgets('G pos 1: fret label for higher position', (tester) async {
      expect(ChordDiagrams.guitar('G', position: 1), contains('fr</text>'));
    });

    testWidgets('Csus4: has both muted markers and barre', (tester) async {
      final svg = ChordDiagrams.guitar('Csus4');
      expect(svg, contains('>x</text>'));
      expect(svg, contains('height="8.25"'));
    });

    testWidgets('A/E: slash chord produces valid SVG', (tester) async {
      final svg = ChordDiagrams.guitar('A/E');
      expect(svg, contains('<svg'));
      expect(svg, contains('</svg>'));
    });

    testWidgets('Cmaj7: extended chord produces valid SVG', (tester) async {
      final svg = ChordDiagrams.guitar('Cmaj7');
      expect(svg, contains('<svg'));
      expect(svg, contains('Cmaj7'));
    });

    testWidgets('SVG contains tuning labels', (tester) async {
      final svg = ChordDiagrams.guitar('G');
      expect(svg, contains('E2'));
      expect(svg, contains('A2'));
      expect(svg, contains('D3'));
      expect(svg, contains('G3'));
      expect(svg, contains('B3'));
      expect(svg, contains('E4'));
    });

    testWidgets('SVG contains neck grid lines', (tester) async {
      final svg = ChordDiagrams.guitar('G');
      expect(svg, contains('H 50'));
      expect(svg, contains('V 48'));
    });
  });

  group('catalog query', () {
    testWidgets('getNotes returns 12 chromatic notes', (tester) async {
      final notes = ChordDiagrams.getNotes();
      expect(notes, hasLength(12));
      expect(notes, contains('C'));
      expect(notes, contains('F#'));
      expect(notes, contains('Bb'));
    });

    testWidgets('getSuffixes returns non-empty for C', (tester) async {
      final suffixes = ChordDiagrams.getSuffixes('C');
      expect(suffixes, isNotEmpty);
      expect(suffixes, contains(''));
      expect(suffixes, contains('m'));
      expect(suffixes, contains('7'));
    });

    testWidgets('getSuffixes returns empty for invalid note', (tester) async {
      expect(ChordDiagrams.getSuffixes('X'), isEmpty);
    });

    testWidgets('getSuffixes works with enharmonic notes', (tester) async {
      final sharpSuffixes = ChordDiagrams.getSuffixes('C#');
      final flatSuffixes = ChordDiagrams.getSuffixes('Db');
      expect(sharpSuffixes, isNotEmpty);
      expect(sharpSuffixes, flatSuffixes);
    });
  });

  group('settings', () {
    testWidgets('reset does not crash', (tester) async {
      ChordDiagramsSettings.reset();
    });

    testWidgets('setBackgroundColor does not crash', (tester) async {
      ChordDiagramsSettings.setBackgroundColor('#000000');
      ChordDiagramsSettings.setDotColor('#FF0000');
      ChordDiagramsSettings.reset();
    });
  });

  // --- Ukulele tests ---

  group('ukulele: known chords', () {
    testWidgets('C major has positions', (tester) async {
      expect(ChordDiagrams.getPositionCount('C', instrument: Instrument.ukulele), greaterThan(0));
    });

    testWidgets('Am has positions', (tester) async {
      expect(ChordDiagrams.getPositionCount('Am', instrument: Instrument.ukulele), greaterThan(0));
    });

    testWidgets('common ukulele chords all have positions', (tester) async {
      const chords = ['C', 'D', 'E', 'F', 'G', 'A', 'Am', 'Em', 'Dm'];
      for (final chord in chords) {
        expect(
          ChordDiagrams.getPositionCount(chord, instrument: Instrument.ukulele),
          greaterThan(0),
          reason: '$chord should have positions on ukulele',
        );
      }
    });
  });

  group('ukulele: SVG output', () {
    testWidgets('SVG has narrower viewBox (60)', (tester) async {
      expect(ChordDiagrams.ukulele('C'), contains('viewBox="0 0 60'));
    });

    testWidgets('SVG contains ukulele tuning labels', (tester) async {
      final svg = ChordDiagrams.ukulele('C');
      expect(svg, contains('G4'));
      expect(svg, contains('C4'));
      expect(svg, contains('E4'));
      expect(svg, contains('A4'));
    });

    testWidgets('SVG does not contain guitar tuning', (tester) async {
      final svg = ChordDiagrams.ukulele('C');
      expect(svg, isNot(contains('>E2</text>')));
      expect(svg, isNot(contains('>B3</text>')));
    });

    testWidgets('neck width is 30 (3 gaps of 10)', (tester) async {
      expect(ChordDiagrams.ukulele('C'), contains('H 30'));
    });

    testWidgets('different positions produce different SVGs', (tester) async {
      final count = ChordDiagrams.getPositionCount('C', instrument: Instrument.ukulele);
      if (count >= 2) {
        final svg0 = ChordDiagrams.ukulele('C', position: 0);
        final svg1 = ChordDiagrams.ukulele('C', position: 1);
        expect(svg0, isNot(equals(svg1)));
      }
    });
  });

  group('ukulele: enharmonic', () {
    testWidgets('Gb resolves on ukulele', (tester) async {
      expect(ChordDiagrams.getPositionCount('Gb', instrument: Instrument.ukulele), greaterThan(0));
      expect(
        ChordDiagrams.getPositionCount('Gb', instrument: Instrument.ukulele),
        ChordDiagrams.getPositionCount('F#', instrument: Instrument.ukulele),
      );
    });
  });

  group('ukulele: catalog query', () {
    testWidgets('getNotes returns 12 chromatic notes for ukulele', (tester) async {
      final notes = ChordDiagrams.getNotes(instrument: Instrument.ukulele);
      expect(notes, hasLength(12));
    });

    testWidgets('getSuffixes returns non-empty for C ukulele', (tester) async {
      final suffixes = ChordDiagrams.getSuffixes('C', instrument: Instrument.ukulele);
      expect(suffixes, isNotEmpty);
      expect(suffixes, contains(''));
      expect(suffixes, contains('m'));
    });
  });

  group('ukulele: input validation (native)', () {
    testWidgets('invalid chord returns empty on ukulele', (tester) async {
      expect(ChordDiagrams.ukulele('Xyz'), isEmpty);
      expect(ChordDiagrams.getPositionCount('Xyz', instrument: Instrument.ukulele), 0);
    });

    testWidgets('out of range position returns empty on ukulele', (tester) async {
      final count = ChordDiagrams.getPositionCount('C', instrument: Instrument.ukulele);
      expect(ChordDiagrams.ukulele('C', position: count), isEmpty);
    });
  });

  group('ukulele: guitar isolation', () {
    testWidgets('guitar and ukulele produce different SVGs', (tester) async {
      final guitarSvg = ChordDiagrams.guitar('G');
      final ukuleleSvg = ChordDiagrams.ukulele('G');
      expect(guitarSvg, isNotEmpty);
      expect(ukuleleSvg, isNotEmpty);
      expect(guitarSvg, contains('viewBox="0 0 80'));
      expect(ukuleleSvg, contains('viewBox="0 0 60'));
    });
  });

  // Without these exact values, a change to the barre y computation would
  // shift every published barre/capo diagram unnoticed (e.g. 26.00 -> 25.85).
  group('barre position regression', () {
    testWidgets('guitar barre y on frets 1-4', (tester) async {
      String capoBar(String y) => 'x="0" y="$y" width="50" fill-opacity="0.2"';
      expect(ChordDiagrams.guitar('Ab'), contains(capoBar('2.35')));
      expect(ChordDiagrams.guitar('B'), contains(capoBar('13.90')));
      expect(ChordDiagrams.guitar('Ab9'), contains(capoBar('26.00')));
      // No guitar voicing has a capo on fret 4; the plain barre rect uses
      // the same y.
      expect(ChordDiagrams.guitar('A13', position: 3),
          contains('x="40.0" y="38.00" width="10.0" height="8.25"'));
    });

    testWidgets('ukulele capo bar y', (tester) async {
      String capoBar(String y) => 'x="0" y="$y" width="30" fill-opacity="0.2"';
      expect(ChordDiagrams.ukulele('Ab9#11'), contains(capoBar('13.90')));
      expect(ChordDiagrams.ukulele('Abmaj9'), contains(capoBar('26.00')));
    });
  });

  // Without this guard, a catalog entry with capo=true and an open string
  // draws a capo bar across that open string, telling the player to fret it.
  group('catalog consistency', () {
    testWidgets('no capo bar on a voicing with an open string', (tester) async {
      var checked = 0;
      for (final instrument in Instrument.values) {
        for (final note in ChordDiagrams.getNotes(instrument: instrument)) {
          for (final suffix
              in ChordDiagrams.getSuffixes(note, instrument: instrument)) {
            final chord = '$note$suffix';
            final count =
                ChordDiagrams.getPositionCount(chord, instrument: instrument);
            for (var p = 0; p < count; p++) {
              final svg = switch (instrument) {
                Instrument.guitar => ChordDiagrams.guitar(chord, position: p),
                Instrument.ukulele => ChordDiagrams.ukulele(chord, position: p),
              };
              checked++;
              if (!svg.contains('fill-opacity="0.2"')) continue;
              expect(svg, isNot(contains('fill="transparent"')),
                  reason: '${instrument.name} $chord position $p');
            }
          }
        }
      }
      expect(checked, greaterThan(4000));
    });
  });

  // --- Horizontal layout ---

  // Without these exact values, a change to the horizontal geometry (string
  // order, margins, fret table) would shift every horizontal diagram
  // unnoticed.
  group('horizontal: layout', () {
    testWidgets('G pos 0: high E on top, low E at the bottom', (tester) async {
      final svg = ChordDiagrams.guitar('G', horizontal: true);
      expect(svg, contains('viewBox="0 0 70 76"'));
      // G = 3-2-0-0-0-3: low E fret 3 at the bottom, high E fret 3 on top.
      expect(svg, contains('cx="30.0" cy="50.0" r="4"'));
      expect(svg, contains('cx="18.0" cy="40.0" r="4"'));
      expect(svg, contains('cx="30.0" cy="0.0" r="4"'));
      expect(svg, contains('fill="transparent" cx="-4.0" cy="30.0" r="2"'));
      expect(svg, contains('x="-10.5" y="1.5">E4</text>'));
      expect(svg, contains('x="-10.5" y="51.5">E2</text>'));
      // Nut is a vertical line on the left.
      expect(svg, contains('stroke-width="2" stroke-linecap="round" '
          'stroke-linejoin="round" d="M 0 0 V 50"'));
    });

    testWidgets('G pos 1: capo column and fret label below', (tester) async {
      final svg = ChordDiagrams.guitar('G', position: 1, horizontal: true);
      expect(svg, contains(
          'x="2.35" y="0" width="8.25" fill-opacity="0.2" height="50"'));
      expect(svg, contains('text-anchor="middle" x="6" y="58.5">3fr</text>'));
      expect(svg, isNot(contains('d="M 0 0 V 50"/>')));
    });

    testWidgets('A13 pos 3: barre rect spans two strings', (tester) async {
      expect(ChordDiagrams.guitar('A13', position: 3, horizontal: true),
          contains('x="38.00" y="0.0" width="8.25" height="10.0"'));
    });

    testWidgets('Ab9: muted high E left of the nut', (tester) async {
      expect(ChordDiagrams.guitar('Ab9', horizontal: true),
          contains('text-anchor="middle" x="-5" y="2.6">x</text>'));
    });

    testWidgets('ukulele C: A string on top, G at the bottom', (tester) async {
      final svg = ChordDiagrams.ukulele('C', horizontal: true);
      expect(svg, contains('viewBox="0 0 70 56"'));
      expect(svg, contains('cx="30.0" cy="0.0" r="4"'));
      expect(svg, contains('x="-10.5" y="1.5">A4</text>'));
      expect(svg, contains('x="-10.5" y="31.5">G4</text>'));
    });

    testWidgets('hideTitle / hideTuning shrink the viewBox', (tester) async {
      ChordDiagramsSettings.setHideTitle(true);
      ChordDiagramsSettings.setHideTuning(true);
      final svg = ChordDiagrams.guitar('G', horizontal: true);
      ChordDiagramsSettings.reset();
      expect(svg, contains('viewBox="0 0 60 66"'));
      expect(svg, contains('<g transform="translate(8, 6)">'));
      expect(svg, isNot(contains('>G</text>')));
      expect(svg, isNot(contains('>E2</text>')));
    });

    testWidgets('invalid input returns empty', (tester) async {
      expect(ChordDiagrams.guitar('Xyz', horizontal: true), isEmpty);
      final count = ChordDiagrams.getPositionCount('G');
      expect(ChordDiagrams.guitar('G', position: count, horizontal: true), isEmpty);
    });
  });

  // Without separate cache keys, the second call would return the SVG cached
  // by the first one, i.e. a vertical diagram for horizontal: true or the
  // other way round.
  group('horizontal: cache separation', () {
    testWidgets('native cache keeps both layouts apart', (tester) async {
      final vertical = ChordDiagrams.guitar('Em7', position: 2);
      final horizontal = ChordDiagrams.guitar('Em7', position: 2, horizontal: true);
      expect(vertical, contains('viewBox="0 0 80 78"'));
      expect(horizontal, contains('viewBox="0 0 70 76"'));
      expect(ChordDiagrams.guitar('Em7', position: 2), vertical);
      expect(ChordDiagrams.guitar('Em7', position: 2, horizontal: true), horizontal);
    });

    testWidgets('vertical and horizontal ChordDiagram side by side',
        (tester) async {
      await tester.pumpWidget(const Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ChordDiagram(key: Key('v'), chord: 'Dm', width: 140),
            ChordDiagram(
                key: Key('h'), chord: 'Dm', width: 140, horizontal: true),
          ],
        ),
      ));
      expect(tester.getSize(find.byKey(const Key('v'))),
          const Size(140, 140 * 78 / 80));
      expect(tester.getSize(find.byKey(const Key('h'))),
          const Size(140, 140 * 76 / 70));
    });
  });

  // Without this check, a later fix to one renderer (barre, capo, finger or
  // muted-string logic) would leave the other one showing the chord
  // differently. Every shape in the vertical diagram must appear in the
  // horizontal one at the rotated position: vertical (x, y) ->
  // horizontal (y, neckWidth - x).
  group('horizontal: matches vertical', () {
    testWidgets('same shapes, fingers and markers for every voicing',
        (tester) async {
      var checked = 0;
      for (final instrument in Instrument.values) {
        final neckWidth = instrument == Instrument.guitar ? 50.0 : 30.0;
        for (final note in ChordDiagrams.getNotes(instrument: instrument)) {
          for (final suffix
              in ChordDiagrams.getSuffixes(note, instrument: instrument)) {
            final chord = '$note$suffix';
            final count =
                ChordDiagrams.getPositionCount(chord, instrument: instrument);
            for (var p = 0; p < count; p++) {
              final (vertical, horizontal) = switch (instrument) {
                Instrument.guitar => (
                    ChordDiagrams.guitar(chord, position: p),
                    ChordDiagrams.guitar(chord, position: p, horizontal: true),
                  ),
                Instrument.ukulele => (
                    ChordDiagrams.ukulele(chord, position: p),
                    ChordDiagrams.ukulele(chord, position: p, horizontal: true),
                  ),
              };
              final reason = '${instrument.name} $chord position $p';
              final v = _Shapes.parse(vertical);
              final h = _Shapes.parse(horizontal);
              expect(h.circles, v.rotatedCircles(neckWidth), reason: reason);
              expect(h.rects, v.rotatedRects(neckWidth), reason: reason);
              expect(h.texts, v.texts, reason: reason);
              checked++;
            }
          }
        }
      }
      expect(checked, greaterThan(4000));
    });
  });
}

/// Shapes inside the diagram's neck group, normalized for comparison.
class _Shapes {
  _Shapes(this._circles, this._rects, this.texts);

  // (cx, cy, r, fill)
  final List<(double, double, String, String)> _circles;
  // (x, y, width, height, fill-opacity)
  final List<(double, double, double, double, String)> _rects;
  // Sorted text contents (title, fingers, x, tuning, fret label).
  final List<String> texts;

  static final _circle = RegExp(
      r'<circle [^>]*fill="([^"]+)" cx="([^"]+)" cy="([^"]+)" r="([^"]+)"');
  static final _rect = RegExp(r'<rect ([^>]*)/>');
  static final _attr = RegExp(r'([\w-]+)="([^"]*)"');
  static final _text = RegExp(r'>([^<>]+)</text>');

  static _Shapes parse(String svg) {
    // Skip the background rect, which sits outside the neck group.
    final neck = svg.substring(svg.indexOf('<g transform='));
    final circles = [
      for (final m in _circle.allMatches(neck))
        (_n(m.group(2)!), _n(m.group(3)!), m.group(4)!, m.group(1)!),
    ];
    final rects = [
      for (final m in _rect.allMatches(neck))
        () {
          final a = {
            for (final am in _attr.allMatches(m.group(1)!))
              am.group(1)!: am.group(2)!,
          };
          return (
            _n(a['x']!),
            _n(a['y']!),
            _n(a['width']!),
            _n(a['height']!),
            a['fill-opacity'] ?? '1',
          );
        }(),
    ];
    final texts = [for (final m in _text.allMatches(svg)) m.group(1)!]..sort();
    return _Shapes(circles, rects, texts);
  }

  static double _n(String s) => (double.parse(s) * 100).roundToDouble() / 100;

  List<(double, double, String, String)> get circles => _sorted(_circles);
  List<(double, double, double, double, String)> get rects => _sorted(_rects);

  List<(double, double, String, String)> rotatedCircles(double neckWidth) =>
      _sorted([
        for (final (x, y, r, fill) in _circles)
          (y, _n((neckWidth - x).toString()), r, fill),
      ]);

  List<(double, double, double, double, String)> rotatedRects(
          double neckWidth) =>
      _sorted([
        for (final (x, y, w, h, opacity) in _rects)
          (y, _n((neckWidth - x - w).toString()), h, w, opacity),
      ]);

  static List<T> _sorted<T extends Record>(List<T> items) =>
      [...items]..sort((a, b) => a.toString().compareTo(b.toString()));
}
