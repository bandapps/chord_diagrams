import 'dart:io';
import 'dart:isolate';

import 'package:audioplayers/audioplayers.dart';

import 'chord_diagrams_api.dart';
import 'guitar_sound.dart';
import 'instrument.dart';

// Not BytesSource: on iOS, macOS and Linux audioplayers writes the bytes to
// the app's cache directory without creating it. A sandboxed macOS app does
// not have that directory on first launch, so playback would fail.
Directory? _directory;
final _files = <String, File>{};
var _nextFile = 0;

/// Returns a playable source for a voicing, or `null` for unknown chords.
///
/// The audio is kept in a temporary file and rendered only once. This happens
/// in an isolate of its own, so the app keeps drawing frames.
Future<Source?> chordAudioSource(
  String chord, {
  required int position,
  required Instrument instrument,
  required GuitarSound guitarSound,
}) async {
  final key = '${instrument.index}:${guitarSound.index}:$chord:$position';
  final existing = _files[key];
  if (existing != null && existing.existsSync()) {
    return DeviceFileSource(existing.path, mimeType: 'audio/wav');
  }

  // The system may clear temporary files while the app is running.
  var directory = _directory;
  if (directory == null || !directory.existsSync()) {
    directory = _directory =
        Directory.systemTemp.createTempSync('chord_diagrams_');
    _files.clear();
  }
  final path = '${directory.path}/${_nextFile++}.wav';
  final written =
      await _renderFile(path, chord, position, instrument, guitarSound);
  if (!written) return null;
  _files[key] = File(path);
  return DeviceFileSource(path, mimeType: 'audio/wav');
}

// A function of its own, so that the isolate gets nothing but these values.
Future<bool> _renderFile(
  String path,
  String chord,
  int position,
  Instrument instrument,
  GuitarSound guitarSound,
) =>
    Isolate.run(() async {
      await ChordDiagrams.loadLibrary();
      final wav = ChordDiagrams.getAudio(
        chord,
        position: position,
        instrument: instrument,
        guitarSound: guitarSound,
      );
      if (wav.isEmpty) return false;
      File(path).writeAsBytesSync(wav);
      return true;
    }, debugName: 'chord_diagrams audio');
