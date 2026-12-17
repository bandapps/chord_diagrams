import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

/// Returns a playable source for [render], or `null` if it yields no audio.
Future<Source?> chordAudioSource(String key, Uint8List Function() render) async {
  final wav = render();
  return wav.isEmpty ? null : BytesSource(wav, mimeType: 'audio/wav');
}
