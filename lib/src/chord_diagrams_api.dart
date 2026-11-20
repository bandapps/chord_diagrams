import 'package:flutter/services.dart';

import 'proxy_ffi.dart';
import 'proxy_ffi_utf8.dart';
import 'init.dart';
import 'instrument.dart';

const _fontAsset = 'packages/chord_diagrams/assets/fonts/NotoSans-Variable.ttf';

typedef _NativeGetDiagramSvgV2C = Pointer<Utf8> Function(Pointer<Utf8>, Int32, Int32);
typedef _NativeGetDiagramSvgV2Dart = Pointer<Utf8> Function(Pointer<Utf8>, int, int);
typedef _NativeGetDiagramHorizontalSvgC = Pointer<Utf8> Function(Pointer<Utf8>, Int32, Int32);
typedef _NativeGetDiagramHorizontalSvgDart = Pointer<Utf8> Function(Pointer<Utf8>, int, int);
typedef _NativeGetPositionCountV2C = Int32 Function(Pointer<Utf8>, Int32);
typedef _NativeGetPositionCountV2Dart = int Function(Pointer<Utf8>, int);
typedef _NativeGetNotesV2C = Pointer<Utf8> Function(Int32);
typedef _NativeGetNotesV2Dart = Pointer<Utf8> Function(int);
typedef _NativeGetSuffixesV2C = Pointer<Utf8> Function(Pointer<Utf8>, Int32);
typedef _NativeGetSuffixesV2Dart = Pointer<Utf8> Function(Pointer<Utf8>, int);

/// Generates chord diagram SVGs from chord labels.
///
/// Call [ensureInitialized] once before using any other method.
/// On native platforms this is instant; on web it loads the WASM module.
class ChordDiagrams {
  ChordDiagrams._();

  static DynamicLibrary? _library;
  static _NativeGetDiagramSvgV2Dart? _nativeGetDiagramSvgV2;
  static _NativeGetPositionCountV2Dart? _nativeGetPositionCountV2;
  static _NativeGetDiagramHorizontalSvgDart? _nativeGetDiagramHorizontalSvg;
  static _NativeGetNotesV2Dart? _nativeGetNotesV2;
  static _NativeGetSuffixesV2Dart? _nativeGetSuffixesV2;

  /// Loads the native library. Must be called once before any other method.
  ///
  /// On native platforms this completes instantly. On web it loads the
  /// WebAssembly module asynchronously.
  ///
  /// Safe to call multiple times — subsequent calls are no-ops.
  static Future<void> ensureInitialized() async {
    _library ??= await loadChordDiagramsLibrary();
    if (!_fontLoaded) {
      // Pre-load the bundled font so it is available before the first render.
      await rootBundle.load(_fontAsset);
      _fontLoaded = true;
    }
  }

  static bool _fontLoaded = false;

  /// The underlying native dynamic library. Exposed for advanced use only.
  static DynamicLibrary get nativeLibrary {
    final lib = _library;
    if (lib == null) {
      throw StateError(
        'ChordDiagrams not initialized. Call ChordDiagrams.ensureInitialized() first.',
      );
    }
    return lib;
  }

  /// Returns a guitar chord diagram SVG, or `''` if unsupported.
  ///
  /// With [horizontal] set to `true`, frets run left to right with the nut
  /// on the left and the high E string on top, as in tablature.
  ///
  /// ```dart
  /// ChordDiagrams.guitar('G');
  /// ChordDiagrams.guitar('Am', position: 1);
  /// ChordDiagrams.guitar('Am', position: 1, horizontal: true);
  /// ```
  static String guitar(
    String chord, {
    int position = 0,
    bool horizontal = false,
  }) {
    if (horizontal) {
      return _getHorizontalSvg(chord, position, Instrument.guitar);
    }
    return _getSvg(chord, position, Instrument.guitar);
  }

  /// Returns a ukulele chord diagram SVG, or `''` if unsupported.
  ///
  /// With [horizontal] set to `true`, frets run left to right with the nut
  /// on the left and the A string on top, as in tablature.
  ///
  /// ```dart
  /// ChordDiagrams.ukulele('C');
  /// ChordDiagrams.ukulele('Am', position: 1);
  /// ChordDiagrams.ukulele('Am', position: 1, horizontal: true);
  /// ```
  static String ukulele(
    String chord, {
    int position = 0,
    bool horizontal = false,
  }) {
    if (horizontal) {
      return _getHorizontalSvg(chord, position, Instrument.ukulele);
    }
    return _getSvg(chord, position, Instrument.ukulele);
  }

  static String _getSvg(String chord, int position, Instrument instrument) {
    final trimmed = chord.trim();
    if (trimmed.isEmpty || position < 0) return '';

    final chordPointer = trimmed.toNativeUtf8();
    try {
      final result = _getDiagramSvgV2()(chordPointer, position, instrument.index);
      if (result == nullptr) return '';
      return result.toDartString();
    } finally {
      malloc.free(chordPointer);
    }
  }

  // Separate native entry point, so the vertical path above is unchanged.
  static String _getHorizontalSvg(
    String chord,
    int position,
    Instrument instrument,
  ) {
    final trimmed = chord.trim();
    if (trimmed.isEmpty || position < 0) return '';

    final chordPointer = trimmed.toNativeUtf8();
    try {
      final result = (_nativeGetDiagramHorizontalSvg ??= nativeLibrary
          .lookupFunction<
            _NativeGetDiagramHorizontalSvgC,
            _NativeGetDiagramHorizontalSvgDart
          >('chord_diagrams_get_diagram_horizontal_svg'))(
        chordPointer,
        position,
        instrument.index,
      );
      if (result == nullptr) return '';
      return result.toDartString();
    } finally {
      malloc.free(chordPointer);
    }
  }

  /// Returns the number of available voicings for [chord].
  ///
  /// Returns `0` for unsupported or empty chords. Most chords have 3-4
  /// voicings; some have up to 5.
  static int getPositionCount(
    String chord, {
    Instrument instrument = Instrument.guitar,
  }) {
    final trimmed = chord.trim();
    if (trimmed.isEmpty) return 0;

    final chordPointer = trimmed.toNativeUtf8();
    try {
      final count = _getPositionCountV2()(chordPointer, instrument.index);
      return count < 0 ? 0 : count;
    } finally {
      malloc.free(chordPointer);
    }
  }

  /// Returns the 12 chromatic note names used by the catalog
  /// (e.g. `['C', 'C#', 'D', 'Eb', ...]`).
  static List<String> getNotes({Instrument instrument = Instrument.guitar}) {
    final result = (_nativeGetNotesV2 ??= nativeLibrary
        .lookupFunction<_NativeGetNotesV2C, _NativeGetNotesV2Dart>(
          'chord_diagrams_get_notes_v2',
        ))(instrument.index);
    return result.toDartString().split('\n');
  }

  /// Returns the available suffixes for [note]
  /// (e.g. `['', 'm', '7', 'm7', ...]`). An empty string means major.
  ///
  /// Returns an empty list if [note] is not recognized.
  static List<String> getSuffixes(
    String note, {
    Instrument instrument = Instrument.guitar,
  }) {
    final notePointer = note.toNativeUtf8();
    try {
      final result = (_nativeGetSuffixesV2 ??= nativeLibrary
          .lookupFunction<_NativeGetSuffixesV2C, _NativeGetSuffixesV2Dart>(
            'chord_diagrams_get_suffixes_v2',
          ))(notePointer, instrument.index);
      final str = result.toDartString();
      return str.isEmpty ? <String>[] : str.split('\n');
    } finally {
      malloc.free(notePointer);
    }
  }

  static _NativeGetDiagramSvgV2Dart _getDiagramSvgV2() {
    return _nativeGetDiagramSvgV2 ??= nativeLibrary
        .lookupFunction<_NativeGetDiagramSvgV2C, _NativeGetDiagramSvgV2Dart>(
          'chord_diagrams_get_diagram_svg_v2',
        );
  }

  static _NativeGetPositionCountV2Dart _getPositionCountV2() {
    return _nativeGetPositionCountV2 ??= nativeLibrary
        .lookupFunction<_NativeGetPositionCountV2C, _NativeGetPositionCountV2Dart>(
          'chord_diagrams_get_position_count_v2',
        );
  }
}
