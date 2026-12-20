import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

export 'package:audioplayers/audioplayers.dart' show AudioPlayer;

/// Lets chords play together with other sounds.
///
/// By default audioplayers requests the audio focus: a chord would stop the
/// user's music and be paused without notice when another app plays a sound.
///
/// Android only. On iOS the setting applies to the whole app and could break
/// its own audio, e.g. a running recording, so it is left to the app.
Future<void> enableMixing(AudioPlayer player) async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  await player.setAudioContext(
    AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
  );
}

void logAudioError(Object error, StackTrace stackTrace) =>
    AudioLogger.error(error, stackTrace);
