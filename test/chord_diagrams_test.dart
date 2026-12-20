import 'dart:ffi';
import 'dart:io';

import 'package:chord_diagrams/chord_diagrams.dart';
import 'package:ffi/ffi.dart';
import 'package:flutter_test/flutter_test.dart';

// Native behavior (SVG rendering, catalog lookups) is tested via integration
// tests: cd example && flutter test integration_test/
//
// These tests cover all Dart-side validation that runs before any FFI call.
void main() {
  group('guitar() input validation', () {
    test('empty chord returns empty', () {
      expect(ChordDiagrams.guitar(''), isEmpty);
      expect(ChordDiagrams.guitar('   '), isEmpty);
    });

    test('negative position returns empty', () {
      expect(ChordDiagrams.guitar('G', position: -1), isEmpty);
      expect(ChordDiagrams.guitar('G', position: -99), isEmpty);
    });

    test('whitespace-only chord returns empty', () {
      expect(ChordDiagrams.guitar('\t'), isEmpty);
      expect(ChordDiagrams.guitar('\n'), isEmpty);
    });
  });

  group('ukulele() input validation', () {
    test('empty chord returns empty', () {
      expect(ChordDiagrams.ukulele(''), isEmpty);
      expect(ChordDiagrams.ukulele('   '), isEmpty);
    });

    test('negative position returns empty', () {
      expect(ChordDiagrams.ukulele('C', position: -1), isEmpty);
      expect(ChordDiagrams.ukulele('C', position: -99), isEmpty);
    });
  });

  // Without these guards, empty or negative input would reach the FFI lookup
  // and throw a StateError (or call native code) instead of returning ''.
  group('horizontal: true input validation', () {
    test('empty chord returns empty', () {
      expect(ChordDiagrams.guitar('', horizontal: true), isEmpty);
      expect(ChordDiagrams.guitar('   ', horizontal: true), isEmpty);
      expect(ChordDiagrams.ukulele('', horizontal: true), isEmpty);
    });

    test('negative position returns empty', () {
      expect(
        ChordDiagrams.guitar('G', position: -1, horizontal: true),
        isEmpty,
      );
      expect(
        ChordDiagrams.ukulele('C', position: -1, horizontal: true),
        isEmpty,
      );
    });
  });

  group('getPositionCount() input validation', () {
    test('empty chord returns 0', () {
      expect(ChordDiagrams.getPositionCount(''), 0);
      expect(ChordDiagrams.getPositionCount('   '), 0);
    });

    test('empty chord with ukulele returns 0', () {
      expect(
        ChordDiagrams.getPositionCount('', instrument: Instrument.ukulele),
        0,
      );
      expect(
        ChordDiagrams.getPositionCount('   ', instrument: Instrument.ukulele),
        0,
      );
    });
  });

  // Without these guards, empty or negative input would reach the FFI lookup
  // and throw a StateError instead of returning nothing to play.
  group('audio input validation', () {
    test('empty chord and negative position return nothing', () {
      expect(ChordDiagrams.getMidiNotes(''), isEmpty);
      expect(ChordDiagrams.getMidiNotes('E', position: -1), isEmpty);
      expect(ChordDiagrams.getAudio('   '), isEmpty);
      expect(ChordDiagrams.getAudio('E', position: -1), isEmpty);
    });
  });

  group('nativeLibrary access before init', () {
    test('throws StateError if not initialized', () {
      expect(() => ChordDiagrams.nativeLibrary, throwsA(isA<StateError>()));
    });
  });

  group('Instrument enum', () {
    test('has guitar and ukulele', () {
      expect(Instrument.values, hasLength(2));
      expect(Instrument.guitar.index, 0);
      expect(Instrument.ukulele.index, 1);
    });
  });

  // FFI tests — run when the native library has been built locally
  // (cmake -S src -B build && cmake --build build).
  // Skipped automatically in CI or when the dylib is not present.
  group('FFI rendering', skip: _skipIfNoDylib(), () {
    setUpAll(() {
      final lib = DynamicLibrary.open('build/libchord_diagrams.dylib');
      _getSvg = lib
          .lookupFunction<
            Pointer<Utf8> Function(Pointer<Utf8>, Int32, Int32),
            Pointer<Utf8> Function(Pointer<Utf8>, int, int)
          >('chord_diagrams_get_diagram_svg_v2');
      _getCount = lib
          .lookupFunction<
            Int32 Function(Pointer<Utf8>, Int32),
            int Function(Pointer<Utf8>, int)
          >('chord_diagrams_get_position_count_v2');
      _getNotes = lib
          .lookupFunction<
            Pointer<Utf8> Function(Int32),
            Pointer<Utf8> Function(int)
          >('chord_diagrams_get_notes_v2');
      _getSuffixes = lib
          .lookupFunction<
            Pointer<Utf8> Function(Pointer<Utf8>, Int32),
            Pointer<Utf8> Function(Pointer<Utf8>, int)
          >('chord_diagrams_get_suffixes_v2');
    });

    test('G guitar produces valid SVG', () {
      final svg = _callSvg('G', 0, 0);
      expect(svg, contains('<svg'));
      expect(svg, contains('</svg>'));
      expect(svg, contains('>G</text>'));
    });

    test('C ukulele produces valid SVG', () {
      final svg = _callSvg('C', 0, 1);
      expect(svg, contains('<svg'));
      expect(svg, contains('>C</text>'));
    });

    test('guitar has 12 chromatic notes', () {
      final raw = _getNotes!(0).toDartString();
      final notes = raw.split('\n');
      expect(notes, hasLength(12));
      expect(notes, contains('C'));
      expect(notes, contains('G'));
    });

    test('ukulele has 12 chromatic notes', () {
      final raw = _getNotes!(1).toDartString();
      expect(raw.split('\n'), hasLength(12));
    });

    test('G guitar has multiple positions', () {
      expect(_callCount('G', 0), greaterThanOrEqualTo(3));
    });

    test('C ukulele has multiple positions', () {
      expect(_callCount('C', 1), greaterThanOrEqualTo(3));
    });

    test('invalid chord returns empty SVG', () {
      expect(_callSvg('Xyz', 0, 0), isEmpty);
    });

    test('invalid chord returns count 0', () {
      expect(_callCount('Xyz', 0), 0);
    });

    test('different positions produce different SVGs', () {
      final svg0 = _callSvg('G', 0, 0);
      final svg1 = _callSvg('G', 1, 0);
      expect(svg0, isNot(equals(svg1)));
    });

    test('enharmonic Gb resolves to F# voicings', () {
      expect(_callCount('Gb', 0), _callCount('F#', 0));
      expect(_callCount('Gb', 0), greaterThan(0));
    });

    test('SVG contains tuning labels for guitar', () {
      final svg = _callSvg('G', 0, 0);
      expect(svg, contains('E2'));
      expect(svg, contains('B3'));
    });

    test('SVG contains tuning labels for ukulele', () {
      final svg = _callSvg('C', 0, 1);
      expect(svg, contains('G4'));
      expect(svg, contains('A4'));
    });

    test('getSuffixes returns suffixes for C guitar', () {
      final ptr = 'C'.toNativeUtf8();
      final raw = _getSuffixes!(ptr, 0).toDartString();
      malloc.free(ptr);
      final suffixes = raw.split('\n');
      expect(suffixes, contains(''));
      expect(suffixes, contains('m'));
      expect(suffixes, contains('7'));
    });
  });
}

// --- FFI helpers ---

Pointer<Utf8> Function(Pointer<Utf8>, int, int)? _getSvg;
int Function(Pointer<Utf8>, int)? _getCount;
Pointer<Utf8> Function(int)? _getNotes;
Pointer<Utf8> Function(Pointer<Utf8>, int)? _getSuffixes;

String? _skipIfNoDylib() {
  if (!Platform.isMacOS) return 'FFI tests only run on macOS with local build';
  final dylib = File('build/libchord_diagrams.dylib');
  if (!dylib.existsSync()) {
    return 'build/libchord_diagrams.dylib not found — run: cmake -S src -B build && cmake --build build';
  }
  return null;
}

String _callSvg(String chord, int position, int instrument) {
  final ptr = chord.toNativeUtf8();
  final result = _getSvg!(ptr, position, instrument);
  malloc.free(ptr);
  if (result == nullptr) return '';
  return result.toDartString();
}

int _callCount(String chord, int instrument) {
  final ptr = chord.toNativeUtf8();
  final count = _getCount!(ptr, instrument);
  malloc.free(ptr);
  return count;
}
