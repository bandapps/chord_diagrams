import 'package:chord_diagrams/chord_diagrams.dart';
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
}
