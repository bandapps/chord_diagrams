import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

// Not BytesSource: on iOS, macOS and Linux audioplayers writes the bytes to
// the app's cache directory without creating it. A sandboxed macOS app does
// not have that directory on first launch, so playback would fail.
Directory? _directory;
final _files = <String, File>{};
var _nextFile = 0;

/// Returns a playable source for [render], or `null` if it yields no audio.
///
/// The audio is kept in a temporary file per [key] and rendered only once.
Future<Source?> chordAudioSource(String key, Uint8List Function() render) async {
  final existing = _files[key];
  if (existing != null && existing.existsSync()) {
    return DeviceFileSource(existing.path, mimeType: 'audio/wav');
  }

  final wav = render();
  if (wav.isEmpty) return null;

  // The system may clear temporary files while the app is running.
  var directory = _directory;
  if (directory == null || !directory.existsSync()) {
    directory = _directory =
        Directory.systemTemp.createTempSync('chord_diagrams_');
    _files.clear();
  }
  final file = File('${directory.path}/${_nextFile++}.wav');
  file.writeAsBytesSync(wav);
  _files[key] = file;
  return DeviceFileSource(file.path, mimeType: 'audio/wav');
}
