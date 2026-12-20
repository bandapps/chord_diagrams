// ignore_for_file: invalid_use_of_internal_member

import 'dart:async' show Timer;
import 'dart:io' show File;
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart'
    show
        AudioEventType,
        AudioPlayer,
        BytesSource,
        DeviceFileSource,
        PlayerState;
import 'package:chord_diagrams/chord_diagrams.dart';
// ignore: implementation_imports
import 'package:chord_diagrams/src/chord_audio_player.dart';
// ignore: implementation_imports
import 'package:chord_diagrams/src/chord_svg_painter.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show MethodChannel, StandardMethodCodec;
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
        'C',
        'D',
        'E',
        'F',
        'G',
        'A',
        'B',
        'Am',
        'Dm',
        'Em',
        'C7',
        'G7',
        'D7',
        'A7',
        'E7',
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
      expect(
          ChordDiagrams.getPositionCount('C', instrument: Instrument.ukulele),
          greaterThan(0));
    });

    testWidgets('Am has positions', (tester) async {
      expect(
          ChordDiagrams.getPositionCount('Am', instrument: Instrument.ukulele),
          greaterThan(0));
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
      final count =
          ChordDiagrams.getPositionCount('C', instrument: Instrument.ukulele);
      if (count >= 2) {
        final svg0 = ChordDiagrams.ukulele('C', position: 0);
        final svg1 = ChordDiagrams.ukulele('C', position: 1);
        expect(svg0, isNot(equals(svg1)));
      }
    });
  });

  group('ukulele: enharmonic', () {
    testWidgets('Gb resolves on ukulele', (tester) async {
      expect(
          ChordDiagrams.getPositionCount('Gb', instrument: Instrument.ukulele),
          greaterThan(0));
      expect(
        ChordDiagrams.getPositionCount('Gb', instrument: Instrument.ukulele),
        ChordDiagrams.getPositionCount('F#', instrument: Instrument.ukulele),
      );
    });
  });

  group('ukulele: catalog query', () {
    testWidgets('getNotes returns 12 chromatic notes for ukulele',
        (tester) async {
      final notes = ChordDiagrams.getNotes(instrument: Instrument.ukulele);
      expect(notes, hasLength(12));
    });

    testWidgets('getSuffixes returns non-empty for C ukulele', (tester) async {
      final suffixes =
          ChordDiagrams.getSuffixes('C', instrument: Instrument.ukulele);
      expect(suffixes, isNotEmpty);
      expect(suffixes, contains(''));
      expect(suffixes, contains('m'));
    });
  });

  group('ukulele: input validation (native)', () {
    testWidgets('invalid chord returns empty on ukulele', (tester) async {
      expect(ChordDiagrams.ukulele('Xyz'), isEmpty);
      expect(
          ChordDiagrams.getPositionCount('Xyz', instrument: Instrument.ukulele),
          0);
    });

    testWidgets('out of range position returns empty on ukulele',
        (tester) async {
      final count =
          ChordDiagrams.getPositionCount('C', instrument: Instrument.ukulele);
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
      expect(
          svg,
          contains('stroke-width="2" stroke-linecap="round" '
              'stroke-linejoin="round" d="M 0 0 V 50"'));
    });

    testWidgets('G pos 1: capo column and fret label below', (tester) async {
      final svg = ChordDiagrams.guitar('G', position: 1, horizontal: true);
      expect(
          svg,
          contains(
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
      expect(ChordDiagrams.guitar('G', position: count, horizontal: true),
          isEmpty);
    });
  });

  // Without separate cache keys, the second call would return the SVG cached
  // by the first one, i.e. a vertical diagram for horizontal: true or the
  // other way round.
  group('horizontal: cache separation', () {
    testWidgets('native cache keeps both layouts apart', (tester) async {
      final vertical = ChordDiagrams.guitar('Em7', position: 2);
      final horizontal =
          ChordDiagrams.guitar('Em7', position: 2, horizontal: true);
      expect(vertical, contains('viewBox="0 0 80 78"'));
      expect(horizontal, contains('viewBox="0 0 70 76"'));
      expect(ChordDiagrams.guitar('Em7', position: 2), vertical);
      expect(ChordDiagrams.guitar('Em7', position: 2, horizontal: true),
          horizontal);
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

  // Without this, diagrams rendered before reset() would keep their old colors
  // and hidden titles from the native cache.
  group('settings reset', () {
    testWidgets('applies to diagrams that were already rendered',
        (tester) async {
      final vertical = ChordDiagrams.guitar('G');
      final horizontal = ChordDiagrams.guitar('G', horizontal: true);

      ChordDiagramsSettings.setDotColor('#FF0000');
      ChordDiagramsSettings.setHideTitle(true);
      expect(ChordDiagrams.guitar('G'), contains('#FF0000'));
      expect(ChordDiagrams.guitar('G', horizontal: true), contains('#FF0000'));

      ChordDiagramsSettings.reset();
      expect(ChordDiagrams.guitar('G'), vertical);
      expect(ChordDiagrams.guitar('G', horizontal: true), horizontal);
    });
  });

  // Without this, colors with transparency would be drawn in a different color
  // (alpha read as red) or opaque.
  group('transparent colors', () {
    testWidgets('follow CSS order in diagram and button', (tester) async {
      // Pixels of half-transparent red on the white background.
      Future<int> pinkPixels() async {
        final key = GlobalKey();
        await tester.pumpWidget(Center(
          child: RepaintBoundary(
            key: key,
            child: const ChordDiagram(
              chord: 'E',
              width: 200,
              showPlayButton: true,
            ),
          ),
        ));
        final boundary =
            key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final image = await boundary.toImage(pixelRatio: 2);
        final data = (await image.toByteData())!;
        image.dispose();
        var pixels = 0;
        for (var i = 0; i < data.lengthInBytes; i += 4) {
          if (data.getUint8(i) > 250 &&
              (data.getUint8(i + 1) - 127).abs() < 12 &&
              (data.getUint8(i + 2) - 127).abs() < 12) {
            pixels++;
          }
        }
        return pixels;
      }

      for (final color in ['#FF000080', '#F008']) {
        ChordDiagramsSettings.setPlayButtonColor(color);
        final onButton = await pinkPixels();
        expect(onButton, greaterThan(500), reason: 'button $color');

        ChordDiagramsSettings.setDotColor(color);
        expect(await pinkPixels(), greaterThan(onButton + 500),
            reason: 'dots $color');
        ChordDiagramsSettings.reset();
      }

      for (final color in ['#12345', '#1234567']) {
        expect(() => ChordDiagramsSettings.setDotColor(color),
            throwsArgumentError);
      }
    });
  });

  group('audio', () {
    // Without this, a wrong open-string pitch or fret offset would play a
    // different chord than the one drawn.
    testWidgets('notes match the fretted strings', (tester) async {
      expect(ChordDiagrams.getMidiNotes('E'), [40, 47, 52, 56, 59, 64]);
      expect(ChordDiagrams.getMidiNotes('G'), [43, 47, 50, 55, 59, 67]);
      // Ukulele 0003: the G string is tuned above the C string.
      expect(
        ChordDiagrams.getMidiNotes('C', instrument: Instrument.ukulele),
        [67, 60, 64, 72],
      );
      // Ukulele 1343 at base fret 5 covers the fret offset: 5, 7, 8, 7.
      expect(
        ChordDiagrams.getMidiNotes(
          'C',
          position: 3,
          instrument: Instrument.ukulele,
        ),
        [72, 67, 72, 76],
      );
    });

    // Without this, a muted string would sound as an open string.
    testWidgets('muted strings are silent', (tester) async {
      expect(ChordDiagrams.getMidiNotes('Am'), [45, 52, 57, 60, 64]);
    });

    // Without this, a wrong header or an empty buffer (e.g. a stale WASM heap
    // view) would make players reject the file or play silence.
    testWidgets('audio is a complete WAV with sound in it', (tester) async {
      for (final instrument in Instrument.values) {
        final wav = ChordDiagrams.getAudio('C', instrument: instrument);
        final data = ByteData.sublistView(wav);
        expect(String.fromCharCodes(wav, 0, 4), 'RIFF');
        expect(data.getUint32(4, Endian.little), wav.length - 8);
        expect(String.fromCharCodes(wav, 8, 16), 'WAVEfmt ');
        expect(data.getUint32(24, Endian.little), 44100);
        expect(data.getUint32(40, Endian.little), wav.length - 44);
        var peak = 0;
        for (var i = 44; i < wav.length; i += 2) {
          final value = data.getInt16(i, Endian.little).abs();
          if (value > peak) peak = value;
        }
        expect(peak, closeTo(0.89 * 32767, 2));
      }
      expect(ChordDiagrams.getAudio('Xyz'), isEmpty);
      expect(ChordDiagrams.getAudio('E', position: 99), isEmpty);
    });

    // Without this, the stop button would stay on screen long after the chord
    // has become inaudible.
    testWidgets('audio ends soon after the chord has faded', (tester) async {
      const window = 2205; // 50 ms
      for (final instrument in Instrument.values) {
        for (final chord in ['C', 'E', 'G', 'Am']) {
          final wav = ChordDiagrams.getAudio(chord, instrument: instrument);
          final data = ByteData.sublistView(wav, 44);
          final energy = <double>[];
          for (var i = 0;
              i + window * 2 <= data.lengthInBytes;
              i += window * 2) {
            var sum = 0.0;
            for (var j = i; j < i + window * 2; j += 2) {
              final value = data.getInt16(j, Endian.little);
              sum += value * value;
            }
            energy.add(sum);
          }
          final loudest = energy.reduce((a, b) => a > b ? a : b);
          // 30 dB below the loudest part.
          final audible = energy.lastIndexWhere((e) => e > loudest / 1000) + 1;
          expect((energy.length - audible) * 0.05, lessThan(0.7),
              reason: '$instrument $chord');
        }
      }
    });

    // Level in dB (full scale = 0) from [start] to [end], in seconds.
    double level(Uint8List wav, double start, double end) {
      final data = ByteData.sublistView(wav, 44);
      final first = (start * 44100).round(), last = (end * 44100).round();
      var sum = 0.0;
      for (var i = first; i < last; i++) {
        final value = data.getInt16(i * 2, Endian.little) / 32768;
        sum += value * value;
      }
      return 10 * math.log(sum / (last - first) + 1e-12) / math.ln10;
    }

    // Without this, an error in the delay lines or filters of a sound would
    // play the chord out of tune.
    testWidgets('every guitar sound is in tune', (tester) async {
      for (final sound in GuitarSound.values) {
        for (final chord in ['E', 'Am', 'D', 'G']) {
          final wav = ChordDiagrams.getAudio(chord, guitarSound: sound);
          final data = ByteData.sublistView(wav, 44);
          final note = ChordDiagrams.getMidiNotes(chord).first;
          final period = 44100 / (440 * math.pow(2, (note - 69) / 12));

          // Only the first string sounds before 0.35 s. Best match of the
          // signal with itself eight periods later.
          double match(int lag) {
            var sum = 0.0;
            for (var i = 3000; i < 15000 - lag; i++) {
              sum += data.getInt16(i * 2, Endian.little) *
                  data.getInt16((i + lag) * 2, Endian.little);
            }
            return sum / (12000 - lag);
          }

          final expected = (8 * period).round();
          final lags = [for (var l = expected - 40; l <= expected + 40; l++) l];
          final best = lags.reduce((a, b) => match(a) > match(b) ? a : b);
          final cents = 1200 * math.log(8 * period / best) / math.ln2;
          expect(cents.abs(), lessThan(5), reason: '$sound $chord');
        }
      }
    });

    // Without this, the crunch sound would get louder with every string, as if
    // each one had its own amplifier.
    testWidgets('crunch keeps its level as strings are added', (tester) async {
      for (final chord in ['E', 'Am', 'G', 'Gmaj7']) {
        final wav = ChordDiagrams.getAudio(chord,
            guitarSound: GuitarSound.electricCrunch);
        final count = ChordDiagrams.getMidiNotes(chord).length;
        final levels = [
          for (var i = 0; i < count; i++)
            level(wav, i * 0.35 + 0.08, i * 0.35 + 0.34),
        ];
        expect(levels.reduce(math.max) - levels.reduce(math.min), lessThan(3),
            reason: '$chord $levels');
      }
    });

    // Without this, the crunch sound would stay harsh while it rings out,
    // because the amplifier is driven too hard.
    testWidgets('crunch is almost clean when it fades', (tester) async {
      // Share of the overtones above 1 kHz, independent of the level.
      double overtones(Uint8List wav, double start, double end) {
        final data = ByteData.sublistView(wav, 44);
        final keep = math.exp(-2 * math.pi * 1000 / 44100);
        var once = 0.0, twice = 0.0, previousIn = 0.0, previousOnce = 0.0;
        var high = 0.0, all = 0.0;
        final first = (start * 44100).round();
        // Starts early, so the filter has settled.
        for (var i = first - 2000; i < end * 44100; i++) {
          final value = data.getInt16(i * 2, Endian.little).toDouble();
          once = keep * (once + value - previousIn);
          previousIn = value;
          twice = keep * (twice + once - previousOnce);
          previousOnce = once;
          if (i < first) continue;
          high += twice * twice;
          all += value * value;
        }
        return math.sqrt(high / all);
      }

      for (final chord in ['E', 'Am', 'Gmaj7']) {
        final lastString =
            (ChordDiagrams.getMidiNotes(chord).length - 1) * 0.35;
        final [clean, crunch] = [
          for (final sound in [
            GuitarSound.electricClean,
            GuitarSound.electricCrunch,
          ])
            overtones(ChordDiagrams.getAudio(chord, guitarSound: sound),
                lastString + 1.8, lastString + 2.2),
        ];
        expect(crunch / clean, lessThan(1.5), reason: chord);
      }
    });

    // Without this, the electric sounds would be cut off while still loud.
    testWidgets('electric sounds ring out and end silently', (tester) async {
      for (final sound in [
        GuitarSound.electricClean,
        GuitarSound.electricCrunch
      ]) {
        for (final chord in ['E', 'Am', 'D']) {
          final wav = ChordDiagrams.getAudio(chord, guitarSound: sound);
          final seconds = (wav.length - 44) / 2 / 44100;
          final lastString =
              (ChordDiagrams.getMidiNotes(chord).length - 1) * 0.35;
          expect(seconds, closeTo(lastString + 4, 0.01));
          final loud = level(wav, lastString + 0.1, lastString + 0.4);
          final reason = '$sound $chord';
          expect(level(wav, lastString + 1.4, lastString + 1.6),
              greaterThan(loud - 25),
              reason: reason);
          expect(level(wav, seconds - 0.05, seconds), lessThan(loud - 50),
              reason: reason);
        }
      }
    });

    // Without this, the ukulele would be played through a guitar amplifier.
    testWidgets('guitarSound does not change the ukulele', (tester) async {
      final standard =
          ChordDiagrams.getAudio('C', instrument: Instrument.ukulele);
      for (final sound in GuitarSound.values) {
        expect(
          ChordDiagrams.getAudio('C',
              instrument: Instrument.ukulele, guitarSound: sound),
          standard,
        );
      }
    });

    Finder button(String label) => find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == label,
        );

    Widget diagram(String chord, {bool horizontal = false}) => ChordDiagram(
          key: ValueKey(horizontal),
          chord: chord,
          width: 200,
          horizontal: horizontal,
          showPlayButton: true,
        );

    // Pumps until [condition] holds; the expectation after it reports failure.
    // Pumps once up front, so a tap is on screen before the first check.
    Future<void> pumpUntil(
        WidgetTester tester, bool Function() condition) async {
      await tester.pump();
      for (var i = 0; i < 400 && !condition(); i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
    }

    bool isPlaying() => ChordAudioPlayer.player.state == PlayerState.playing;

    // Strings with a highlight drawn on top, per diagram.
    int highlights(WidgetTester tester) => tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .where((w) => w.foregroundPainter != null)
        .length;

    // Without this, the highlight could run ahead of or behind the sound, stop
    // on a muted string, or stay on after the last one.
    testWidgets('highlight follows the sound string by string', (tester) async {
      await ChordAudioPlayer.player.setVolume(0);
      await tester.pumpWidget(Center(child: diagram('Am')));

      final strings = <int?>[];
      final times = <int>[];
      final clock = Stopwatch()..start();
      void record() {
        strings.add(ChordAudioPlayer.playback.value?.stringIndex);
        times.add(clock.elapsedMilliseconds);
      }

      ChordAudioPlayer.playback.addListener(record);
      await tester.tap(button('Play Am'));
      await pumpUntil(tester, () => strings.contains(3));
      expect(highlights(tester), 1);
      final length = await ChordAudioPlayer.player.getDuration();
      // Five sounding strings: 4 intervals plus 1.6 s of ringing.
      expect(length!.inMilliseconds, closeTo(3000, 60));
      await pumpUntil(tester, () => ChordAudioPlayer.playback.value == null);
      ChordAudioPlayer.playback.removeListener(record);
      // The button may be back a few milliseconds before the sound has ended.
      await pumpUntil(tester, () => !isPlaying());
      await tester.pump();

      // Low E (0) is muted. null: before the start, after the last string and
      // when the sound has ended.
      expect(strings, [null, 1, 2, 3, 4, 5, null, null]);
      for (var i = 2; i <= 6; i++) {
        expect(times[i] - times[1], closeTo((i - 1) * 350, 150));
      }
      expect(highlights(tester), 0);
      expect(button('Play Am'), findsOneWidget);
    });

    // Without this, two diagrams could be lit at once, or a chord could keep
    // playing after its diagram was stopped, changed or removed.
    testWidgets('only the tapped diagram plays until stopped', (tester) async {
      await ChordAudioPlayer.player.setVolume(0);
      Widget both(String first) => Directionality(
            textDirection: TextDirection.ltr,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [diagram(first), diagram('G', horizontal: true)],
              ),
            ),
          );
      await tester.pumpWidget(both('E'));

      await tester.tap(button('Play E'));
      await pumpUntil(tester, () => highlights(tester) == 1);
      expect(button('Stop E'), findsOneWidget);

      await tester.tap(button('Play G'));
      await pumpUntil(tester, () => isPlaying() && highlights(tester) == 1);
      expect(button('Play E'), findsOneWidget);
      expect(button('Stop G'), findsOneWidget);
      expect(highlights(tester), 1);

      await tester.tap(button('Stop G'));
      await pumpUntil(tester, () => !isPlaying());
      expect(isPlaying(), isFalse);
      await tester.pump();
      expect(highlights(tester), 0);

      // A different chord in the same widget.
      await tester.tap(button('Play E'));
      await pumpUntil(tester, () => highlights(tester) == 1);
      expect(isPlaying(), isTrue);
      await tester.pumpWidget(both('D'));
      await pumpUntil(tester, () => !isPlaying());
      expect(isPlaying(), isFalse);
      expect(button('Play D'), findsOneWidget);
      expect(highlights(tester), 0);

      // Stopped right after the tap, while the audio is still loading.
      await tester.tap(button('Play D'));
      await tester.pump();
      await tester.tap(button('Stop D'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(isPlaying(), isFalse);

      // Removed from the screen.
      await tester.tap(button('Play D'));
      await pumpUntil(tester, () => highlights(tester) == 1);
      expect(isPlaying(), isTrue);
      await tester.pumpWidget(const SizedBox());
      await pumpUntil(tester, () => !isPlaying());
      expect(isPlaying(), isFalse);
    });

    Widget electric(
      String chord, {
      GuitarSound sound = GuitarSound.electricCrunch,
    }) =>
        ChordDiagram(
          chord: chord,
          width: 200,
          showPlayButton: true,
          guitarSound: sound,
        );

    Future<void> ringOut(WidgetTester tester, String chord) async {
      await tester.tap(button('Play $chord'));
      await pumpUntil(tester, () => highlights(tester) == 1);
      await pumpUntil(tester, () => ChordAudioPlayer.playback.value == null);
      await tester.pump();
      expect(button('Play $chord'), findsOneWidget);
      expect(isPlaying(), isTrue);
    }

    // Without this, comparing chords would mean waiting for the long end of an
    // electric sound or tapping twice, or the old chord would ring on.
    testWidgets('a tap cuts off a chord that is ringing out', (tester) async {
      final player = ChordAudioPlayer.player;
      await player.setVolume(0);
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [electric('D'), electric('A')],
          ),
        ),
      ));
      await ringOut(tester, 'D');

      // The same chord starts over, another one takes over.
      for (final chord in ['D', 'A']) {
        await tester.tap(button('Play $chord'));
        await pumpUntil(tester, () => highlights(tester) == 1);
        expect(button('Stop $chord'), findsOneWidget);
        final position = await player.getCurrentPosition();
        expect(position!.inMilliseconds, lessThan(1000));
      }

      await tester.tap(button('Stop A'));
      await pumpUntil(tester, () => !isPlaying());
      expect(isPlaying(), isFalse);
    });

    // Without this, a chord would ring on after its diagram has disappeared.
    testWidgets('removing a diagram stops its ringing chord', (tester) async {
      await ChordAudioPlayer.player.setVolume(0);
      await tester.pumpWidget(Center(child: electric('D')));
      await ringOut(tester, 'D');
      await tester.pumpWidget(const SizedBox());
      // Much less than the two seconds it would go on by itself.
      await tester.pump(const Duration(milliseconds: 500));
      expect(isPlaying(), isFalse);
    });

    // Without this, computing the sound would freeze the app for several
    // frames after a tap.
    testWidgets('computing the sound does not block the app', (tester) async {
      await ChordAudioPlayer.player.setVolume(0);
      var shortest = double.infinity;
      // New chords every time, because played ones are cached.
      for (final chord in ['Ebm7', 'F#m7', 'Abm7', 'Bbm7', 'C#m7']) {
        await tester.pumpWidget(Center(child: electric(chord)));
        final clock = Stopwatch()..start();
        ChordDiagrams.getAudio(chord, guitarSound: GuitarSound.electricCrunch);
        final computing = clock.elapsedMicroseconds;

        // The longest time the app could not react, from the tap until the
        // sound starts.
        var longest = 0;
        var last = clock.elapsedMicroseconds;
        final timer = Timer.periodic(const Duration(milliseconds: 1), (_) {
          final now = clock.elapsedMicroseconds;
          longest = math.max(longest, now - last);
          last = now;
        });
        final owner = Object();
        await ChordAudioPlayer.play(
          chord,
          position: 0,
          instrument: Instrument.guitar,
          guitarSound: GuitarSound.electricCrunch,
          owner: owner,
        );
        timer.cancel();
        expect(isPlaying(), isTrue);
        await ChordAudioPlayer.stop(owner);
        shortest = math.min(shortest, longest / computing);
      }
      // The best of five, since the system may pause the app at any time. If
      // the sound was computed here, every attempt would take at least 1.
      expect(shortest, lessThan(0.6));
    });

    // Without this, a chord that was stopped or replaced while it was still
    // being computed would start afterwards.
    testWidgets('taps while computing are respected', (tester) async {
      final player = ChordAudioPlayer.player;
      await player.setVolume(0);
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [electric('Ebm9'), electric('Abm9')],
          ),
        ),
      ));
      final states = <PlayerState>[];
      final subscription = player.onPlayerStateChanged.listen(states.add);

      await tester.tap(button('Play Ebm9'));
      await tester.pump();
      await tester.tap(button('Stop Ebm9'));
      await tester.pump(const Duration(milliseconds: 800));
      expect(states, isNot(contains(PlayerState.playing)));

      await tester.tap(button('Play Abm9'));
      await tester.tap(button('Play Ebm9'));
      await pumpUntil(tester, () => highlights(tester) == 1);
      await subscription.cancel();
      expect(states.where((s) => s == PlayerState.playing), hasLength(1));
      expect(button('Stop Ebm9'), findsOneWidget);
      expect(button('Play Abm9'), findsOneWidget);
      expect(
        File((player.source! as DeviceFileSource).path).readAsBytesSync(),
        ChordDiagrams.getAudio('Ebm9', guitarSound: GuitarSound.electricCrunch),
      );
      await tester.tap(button('Stop Ebm9'));
      await pumpUntil(tester, () => !isPlaying());
    });

    // Without this, the audio cache would keep playing the previous sound.
    testWidgets('the button plays the chosen sound', (tester) async {
      final player = ChordAudioPlayer.player;
      await player.setVolume(0);
      for (final sound in [...GuitarSound.values, GuitarSound.standard]) {
        await tester.pumpWidget(Center(child: electric('E', sound: sound)));
        await tester.pump();
        // Changing the sound has stopped the previous one.
        await tester.tap(button('Play E'));
        await pumpUntil(tester, () => highlights(tester) == 1);
        final source = player.source! as DeviceFileSource;
        expect(
          File(source.path).readAsBytesSync(),
          ChordDiagrams.getAudio('E', guitarSound: sound),
          reason: '$sound',
        );
      }
      await tester.tap(button('Stop E'));
      await pumpUntil(tester, () => !isPlaying());
    });

    // Without this, a chord stopped while its audio is still loading would
    // start anyway and be audible until the queued stop runs.
    testWidgets('stopping while loading never starts the sound',
        (tester) async {
      final player = ChordAudioPlayer.player;
      await player.setVolume(0);
      await tester.pumpWidget(Center(child: diagram('F')));

      final states = <PlayerState>[];
      var stoppedWhileLoading = false;
      final stateSubscription = player.onPlayerStateChanged.listen(states.add);
      // "prepared" marks the gap between loading and starting.
      final eventSubscription = player.eventStream.listen((event) {
        if (event.eventType != AudioEventType.prepared ||
            event.isPrepared != true ||
            stoppedWhileLoading) {
          return;
        }
        stoppedWhileLoading = true;
        ChordAudioPlayer.stop(ChordAudioPlayer.playback.value!.owner);
      });

      await tester.tap(button('Play F'));
      await pumpUntil(tester, () => stoppedWhileLoading);
      await tester.pump(const Duration(milliseconds: 500));
      await stateSubscription.cancel();
      await eventSubscription.cancel();

      expect(stoppedWhileLoading, isTrue);
      expect(states, isNot(contains(PlayerState.playing)));
      expect(button('Play F'), findsOneWidget);
    });

    // Without this, turning a diagram while it plays could stop the sound or
    // leave the highlight in the old layout, beside the strings.
    testWidgets('highlight follows when the layout is switched',
        (tester) async {
      await ChordAudioPlayer.player.setVolume(0);
      Widget turned(bool horizontal) => Center(
            child: ChordDiagram(
              chord: 'E',
              width: 200,
              horizontal: horizontal,
              showPlayButton: true,
            ),
          );
      await tester.pumpWidget(turned(false));
      await tester.tap(button('Play E'));
      await pumpUntil(tester, () => highlights(tester) == 1);

      for (final horizontal in [true, false]) {
        await tester.pumpWidget(turned(horizontal));
        expect(isPlaying(), isTrue);
        expect(button('Stop E'), findsOneWidget);

        final string = ChordAudioPlayer.playback.value!.stringIndex!;
        final paint = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .singleWhere((w) => w.foregroundPainter != null);
        final expected = ChordSvgPainter(ChordDiagrams.getHighlightSvg(
          'E',
          position: 0,
          instrument: Instrument.guitar,
          horizontal: horizontal,
          stringIndex: string,
        ));
        // shouldRepaint compares the drawing.
        expect(
            expected.shouldRepaint(paint.foregroundPainter! as ChordSvgPainter),
            isFalse);

        // The highlight keeps moving after the switch.
        await pumpUntil(
          tester,
          () => ChordAudioPlayer.playback.value?.stringIndex == string + 1,
        );
        expect(ChordAudioPlayer.playback.value?.stringIndex, string + 1);
      }

      await tester.tap(button('Stop E'));
      await pumpUntil(tester, () => !isPlaying());
    });

    // Without this, a device that cannot play (e.g. a PC without a sound card)
    // would raise an unhandled error in the app and leave the stop button on.
    testWidgets('a playback error resets the button', (tester) async {
      final player = ChordAudioPlayer.player;
      await player.setVolume(0);
      await tester.pumpWidget(Center(child: diagram('A')));

      // The message Windows sends when there is no audio device.
      void failPlayback() => tester.binding.channelBuffers.push(
            'xyz.luan/audioplayers/events/${player.playerId}',
            const StandardMethodCodec().encodeErrorEnvelope(
              code: '4',
              message: 'MediaEngine error',
            ),
            (_) {},
          );

      for (final whileLoading in [true, false]) {
        await tester.tap(button('Play A'));
        if (whileLoading) {
          await tester.pump();
        } else {
          await pumpUntil(tester, () => highlights(tester) == 1);
        }
        expect(button('Stop A'), findsOneWidget);

        failPlayback();
        await pumpUntil(
          tester,
          () => ChordAudioPlayer.playback.value == null && !isPlaying(),
        );
        await tester.pump();
        expect(button('Play A'), findsOneWidget);
        expect(highlights(tester), 0);
        expect(isPlaying(), isFalse);
      }

      // The next tap works again.
      await tester.tap(button('Play A'));
      await pumpUntil(tester, () => highlights(tester) == 1);
      expect(isPlaying(), isTrue);
      await tester.tap(button('Stop A'));
      await pumpUntil(tester, () => !isPlaying());
    });

    // Without this, a chord would go silent when another sound takes the audio
    // focus, and playing a chord would stop the user's music for good.
    testWidgets('chords mix with other sounds on Android', (tester) async {
      final other = AudioPlayer();
      addTearDown(other.dispose);
      await other.setVolume(0);
      await ChordAudioPlayer.player.setVolume(0);
      final music = ChordDiagrams.getAudio('G');

      Future<bool> advances(AudioPlayer player) async {
        final before = await player.getCurrentPosition();
        await tester.pump(const Duration(milliseconds: 400));
        return await player.getCurrentPosition() != before;
      }

      await tester.pumpWidget(Center(child: diagram('E')));

      // The other sound starts during the chord.
      await tester.tap(button('Play E'));
      await pumpUntil(tester, () => highlights(tester) == 1);
      await other.play(BytesSource(music, mimeType: 'audio/wav'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(await advances(ChordAudioPlayer.player), isTrue);
      await tester.tap(button('Stop E'));
      await pumpUntil(tester, () => !isPlaying());

      // The chord starts during the other sound.
      await other.play(BytesSource(music, mimeType: 'audio/wav'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(button('Play E'));
      await pumpUntil(tester, () => highlights(tester) == 1);
      expect(await advances(other), isTrue);
      await tester.tap(button('Stop E'));
      await pumpUntil(tester, () => !isPlaying());
      // Still playing here, its position updates would outlive the test.
      await other.stop();
    }, skip: defaultTargetPlatform != TargetPlatform.android);

    // Without this, a sound paused by the system (another app takes over, a
    // call comes in) would leave the stop button and the highlight on forever.
    testWidgets('a silently paused sound resets the button', (tester) async {
      final player = ChordAudioPlayer.player;
      await player.setVolume(0);
      await tester.pumpWidget(Center(child: diagram('D')));
      await tester.tap(button('Play D'));
      await pumpUntil(tester, () => highlights(tester) == 1);

      // Pauses the platform player only, as the system does: no event follows.
      await const MethodChannel('xyz.luan/audioplayers')
          .invokeMethod<void>('pause', {'playerId': player.playerId});
      expect(isPlaying(), isTrue);
      await pumpUntil(tester, () => ChordAudioPlayer.playback.value == null);
      await tester.pump();
      expect(button('Play D'), findsOneWidget);
      expect(highlights(tester), 0);
      await pumpUntil(tester, () => !isPlaying());
      expect(isPlaying(), isFalse);
    });

    // Without this, a layout change in the diagram renderers would leave the
    // highlight next to the string instead of on it.
    testWidgets('highlight sits on the string of every voicing',
        (tester) async {
      final origin = RegExp(r'<g transform="translate\((\S+), (\S+)\)">');
      final viewBox = RegExp(r'viewBox="[^"]+"');
      final circle = RegExp(r'cx="(\S+)" cy="(\S+)" r="(\d)"');
      void check() {
        for (final instrument in Instrument.values) {
          for (final horizontal in [false, true]) {
            for (final note in ChordDiagrams.getNotes()) {
              for (final suffix in ['', 'm', '7', 'm7b5']) {
                final chord = '$note$suffix';
                final count = ChordDiagrams.getPositionCount(chord,
                    instrument: instrument);
                for (var position = 0; position < count; position++) {
                  final svg = instrument == Instrument.guitar
                      ? ChordDiagrams.guitar(chord,
                          position: position, horizontal: horizontal)
                      : ChordDiagrams.ukulele(chord,
                          position: position, horizontal: horizontal);
                  final dots =
                      circle.allMatches(svg).map((m) => m.group(0)).toSet();
                  final strings = ChordDiagrams.getSoundingStrings(chord,
                      position: position, instrument: instrument);
                  final lit = <String?>{};
                  for (final string in strings) {
                    final overlay = ChordDiagrams.getHighlightSvg(chord,
                        position: position,
                        instrument: instrument,
                        horizontal: horizontal,
                        stringIndex: string);
                    expect(
                        viewBox.stringMatch(overlay), viewBox.stringMatch(svg));
                    expect(
                        origin.stringMatch(overlay), origin.stringMatch(svg));
                    lit.add(circle.stringMatch(overlay));
                  }
                  expect(lit, dots, reason: '$instrument $chord $position');
                }
              }
            }
          }
        }
      }

      check();
      ChordDiagramsSettings.setHideTitle(true);
      ChordDiagramsSettings.setHideTuning(true);
      check();
      ChordDiagramsSettings.setHideTitle(false);
      ChordDiagramsSettings.setHideTuning(false);
    });

    // Raw RGBA pixels of [key]'s RepaintBoundary.
    Future<ByteData> capture(GlobalKey key) async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData();
      image.dispose();
      return bytes!;
    }

    Future<ByteData> render(WidgetTester tester, Widget diagram) async {
      final key = GlobalKey();
      await tester.pumpWidget(
        Center(child: RepaintBoundary(key: key, child: diagram)),
      );
      return capture(key);
    }

    // Without this, the color settings could be stored but not drawn, hit the
    // wrong part, or survive reset().
    testWidgets('button and highlight use the chosen colors', (tester) async {
      int count(ByteData image, int rgba) {
        var pixels = 0;
        for (var i = 0; i < image.lengthInBytes; i += 4) {
          if (image.getUint32(i) == rgba) pixels++;
        }
        return pixels;
      }

      const red = 0xFF0000FF, green = 0x00FF00FF, blue = 0x0000FFFF;
      Future<(int, int, int)> colors(ByteData image) async =>
          (count(image, red), count(image, green), count(image, blue));

      await ChordAudioPlayer.player.setVolume(0);

      // Unset, the button follows the dots.
      ChordDiagramsSettings.setDotColor('#FF0000');
      ChordDiagramsSettings.setFingerTextColor('#00FF00');
      final plain = await render(
        tester,
        const ChordDiagram(chord: 'E', width: 200),
      );
      final following = await render(tester, diagram('E'));
      expect(count(following, red), greaterThan(count(plain, red) + 500));
      expect(count(following, green), greaterThan(count(plain, green) + 50));
      ChordDiagramsSettings.reset();

      ChordDiagramsSettings.setPlayButtonColor('#FF0000');
      ChordDiagramsSettings.setPlayButtonIconColor('#00FF00');
      ChordDiagramsSettings.setStringHighlightColor('#0000FF');
      final key = GlobalKey();
      await tester.pumpWidget(
        Center(child: RepaintBoundary(key: key, child: diagram('E'))),
      );
      var (circle, icon, highlight) = await colors(await capture(key));
      expect(circle, greaterThan(500));
      expect(icon, greaterThan(50));
      expect(highlight, 0);

      await tester.tap(button('Play E'));
      await pumpUntil(tester, () => highlights(tester) == 1);
      (circle, icon, highlight) = await colors(await capture(key));
      expect(circle, greaterThan(500));
      expect(icon, greaterThan(50));
      expect(highlight, greaterThan(500));
      await tester.tap(button('Stop E'));
      await pumpUntil(tester, () => !isPlaying());

      ChordDiagramsSettings.reset();
      expect(await colors(await render(tester, diagram('E'))), (0, 0, 0));

      expect(
        () => ChordDiagramsSettings.setPlayButtonColor('red'),
        throwsArgumentError,
      );
    });

    // Without this, the button could hide a finger dot, e.g. in horizontal
    // diagrams without a title, where there is no free space at the top.
    testWidgets('button never covers the diagram', (tester) async {
      // The first voicing with a dot on the last fret of the outer string that
      // is closest to the button.
      (String, int)? cornerVoicing(
          Instrument instrument, bool horizontal, String dot) {
        for (final note in ChordDiagrams.getNotes()) {
          for (final suffix
              in ChordDiagrams.getSuffixes(note, instrument: instrument)) {
            final chord = '$note$suffix';
            final count =
                ChordDiagrams.getPositionCount(chord, instrument: instrument);
            for (var i = 0; i < count; i++) {
              final svg = instrument == Instrument.guitar
                  ? ChordDiagrams.guitar(chord,
                      position: i, horizontal: horizontal)
                  : ChordDiagrams.ukulele(chord,
                      position: i, horizontal: horizontal);
              if (svg.contains('$dot r="4"')) return (chord, i);
            }
          }
        }
        return null;
      }

      for (final hideTitle in [false, true]) {
        ChordDiagramsSettings.setHideTitle(hideTitle);
        for (final instrument in Instrument.values) {
          final neck = instrument == Instrument.guitar ? '50.0' : '30.0';
          for (final (horizontal, dot) in [
            (false, 'cx="$neck" cy="42.0"'),
            (true, 'cx="42.0" cy="0.0"'),
            (true, 'cx="42.0" cy="$neck"'),
          ]) {
            final (chord, position) =
                cornerVoicing(instrument, horizontal, dot)!;
            ChordDiagram build(bool button) => ChordDiagram(
                  chord: chord,
                  position: position,
                  instrument: instrument,
                  horizontal: horizontal,
                  width: 300,
                  showPlayButton: button,
                );
            final plain = await render(tester, build(false));
            final withButton = await render(tester, build(true));
            var drawn = 0;
            var covered = 0;
            for (var i = 0; i < plain.lengthInBytes; i += 4) {
              if (plain.getUint32(i) == withButton.getUint32(i)) continue;
              drawn++;
              if (plain.getUint32(i) != 0xFFFFFFFF) covered++;
            }
            final reason = '$instrument $chord $position '
                'horizontal: $horizontal hideTitle: $hideTitle';
            expect(drawn, greaterThan(1000), reason: reason);
            expect(covered, 0, reason: reason);
          }
        }
      }
      ChordDiagramsSettings.setHideTitle(false);
    });

    // Without this, the button would show up in (or resize) the diagrams of
    // apps that never asked for it.
    testWidgets('button is opt-in and keeps the diagram size', (tester) async {
      await tester.pumpWidget(
        const Center(child: ChordDiagram(chord: 'E', width: 300)),
      );
      final plain = tester.getSize(find.byType(ChordDiagram));
      expect(button('Play E'), findsNothing);

      await tester.pumpWidget(const Center(
        child: ChordDiagram(chord: 'E', width: 300, showPlayButton: true),
      ));
      expect(button('Play E'), findsOneWidget);
      expect(tester.getSize(find.byType(ChordDiagram)), plain);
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
