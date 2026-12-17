import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

import 'chord_audio_source.dart';
import 'chord_diagrams_api.dart';
import 'guitar_sound.dart';
import 'instrument.dart';

/// What the diagrams show of the current playback.
@immutable
class ChordPlayback {
  const ChordPlayback(this.owner, [this.stringIndex]);

  /// Identifies the diagram that started the playback.
  final Object owner;

  /// The string picked last, or `null` before the first and after the last
  /// string had its turn.
  final int? stringIndex;

  @override
  bool operator ==(Object other) =>
      other is ChordPlayback &&
      identical(other.owner, owner) &&
      other.stringIndex == stringIndex;

  @override
  int get hashCode => Object.hash(identityHashCode(owner), stringIndex);
}

/// Plays chords for the play button of `ChordDiagram`.
///
/// All diagrams share one player, so starting a chord stops the previous one.
class ChordAudioPlayer {
  ChordAudioPlayer._();

  static final _playback = ValueNotifier<ChordPlayback?>(null);

  /// The current playback, or `null` when nothing plays or the chord is only
  /// ringing out.
  static ValueListenable<ChordPlayback?> get playback => _playback;

  static AudioPlayer? _player;

  // How long the diagram counts as playing after its last string. Electric
  // sounds ring longer, but the next tap should already start them again.
  static const _showRinging = Duration(milliseconds: 1600);

  /// Who started the sound. Unlike [playback] it stays set until the sound has
  /// ended, so that a chord can still be stopped while it is ringing out.
  static Object? _owner;

  /// Incremented by every [play] and [stop], so that outdated steps of an
  /// earlier request can tell they have been replaced.
  static int _request = 0;

  /// Commands run one at a time: starting a source while another one is still
  /// loading would leave it open which of them ends up playing.
  static Future<void> _queue = Future<void>.value();

  /// Strings in playing order, empty until the audio has really started.
  static List<int> _strings = const [];

  static Timer? _watchdog;

  static bool _mixingEnabled = false;

  // By default audioplayers requests the audio focus: a chord would stop the
  // user's music and be paused without notice when another app plays a sound.
  //
  // Android only. On iOS the setting applies to the whole app and could break
  // its own audio, e.g. a running recording, so it is left to the app.
  static Future<void> _enableMixing() async {
    if (_mixingEnabled ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    await player.setAudioContext(
      AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
    );
    _mixingEnabled = true;
  }

  /// The shared player, created on first use.
  @visibleForTesting
  static AudioPlayer get player => _player ??= _createPlayer();

  static AudioPlayer _createPlayer() {
    final player = AudioPlayer();
    player.onPositionChanged.listen(_onPosition);
    player.onPlayerComplete.listen(
      (_) {
        if (_strings.isEmpty) return;
        _watchdog?.cancel();
        _strings = const [];
        _owner = null;
        _playback.value = null;
      },
      onError: _onError,
    );
    return player;
  }

  // Errors of the platform player, e.g. when there is no audio device.
  // audioplayers has already logged them.
  static void _onError(Object error) {
    final owner = _owner;
    if (owner != null) stop(owner);
  }

  static void _onPosition(Duration position) {
    final current = _playback.value;
    if (current == null || _strings.isEmpty) return;
    // Players report "playing" about 0.2 s before the sound starts and stay at
    // zero until then. The first string must not light up ahead of its sound.
    if (position <= Duration.zero) return;
    final end =
        ChordDiagrams.stringInterval * (_strings.length - 1) + _showRinging;
    if (position >= end) {
      _playback.value = null;
      return;
    }
    final step =
        position.inMilliseconds ~/ ChordDiagrams.stringInterval.inMilliseconds;
    _playback.value = ChordPlayback(
      current.owner,
      step < _strings.length ? _strings[step] : null,
    );
  }

  // Safety net: the system can still pause the sound without any event, e.g.
  // on iOS when a call comes in. Asks the player directly instead of using
  // onPositionChanged, which also stands still while the app draws no frames.
  static void _watch(Object owner) {
    Duration? last;
    _watchdog?.cancel();
    _watchdog = Timer.periodic(const Duration(seconds: 1), (timer) async {
      Duration? position;
      try {
        position = await player.getCurrentPosition();
      } on Exception catch (error, stackTrace) {
        // Counts as standing still.
        AudioLogger.error(error, stackTrace);
        position = last;
      }
      if (!timer.isActive) return;
      if (position == last) {
        await stop(owner);
      } else {
        last = position;
      }
    });
  }

  static Future<void> play(
    String chord, {
    required int position,
    required Instrument instrument,
    required GuitarSound guitarSound,
    required Object owner,
  }) {
    final request = ++_request;
    _watchdog?.cancel();
    _strings = const [];
    _owner = owner;
    _playback.value = ChordPlayback(owner);

    return _enqueue(() async {
      if (request != _request) return;
      var started = false;
      try {
        final source = await chordAudioSource(
          '${instrument.index}:${guitarSound.index}:${chord.trim()}:$position',
          () => ChordDiagrams.getAudio(
            chord,
            position: position,
            instrument: instrument,
            guitarSound: guitarSound,
          ),
        );
        if (source == null) return;
        await _enableMixing();
        await player.stop();
        if (request != _request) return;
        // Not play(): it loads and starts in one go, so a stop that arrives
        // while loading would only take effect after the sound has started.
        await player.setSource(source);
        if (request != _request) return;
        await player.resume();
        started = true;
      } finally {
        if (request == _request) {
          if (started) {
            _strings = ChordDiagrams.getSoundingStrings(
              chord,
              position: position,
              instrument: instrument,
            );
            _watch(owner);
          } else {
            _owner = null;
            _playback.value = null;
          }
        }
      }
    });
  }

  /// Stops the playback if [owner] started it.
  static Future<void> stop(Object owner) {
    if (!identical(_owner, owner)) return Future<void>.value();
    ++_request;
    _watchdog?.cancel();
    _strings = const [];
    _owner = null;
    _playback.value = null;
    return _enqueue(() => player.stop());
  }

  static Future<void> _enqueue(Future<void> Function() command) {
    final result = _queue.then((_) async {
      try {
        await command();
      } on Exception catch (error, stackTrace) {
        // Playback can fail on any device. A tap on the play button has no
        // caller that could handle it, so it is logged instead of thrown.
        AudioLogger.error(error, stackTrace);
      }
    });
    // The caller gets the error; the next command must still run.
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }
}
