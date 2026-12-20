import 'dart:async';
import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// The part of the audioplayers API that the plugin needs, on top of the
/// browser's audio element.
///
/// Not audioplayers itself: it imports `dart:io`, so pub.dev would rate every
/// package that uses this one as not compatible with WebAssembly.
class AudioPlayer {
  AudioPlayer() {
    _context.createMediaElementSource(_audio).connect(_context.destination);
    _audio
      ..onended = ((JSObject _) => _completed.add(null)).toJS
      ..onerror = ((JSObject _) => _completed.addError(_loadError())).toJS;
  }

  // One element for all chords: Safari allows playback per element, once a tap
  // has started it.
  final _audio = _Audio();

  // Keeps the audio output open. The element alone would open it again for
  // every chord, which delays the sound by up to 0.2 s.
  final _context = _AudioContext();

  final _completed = StreamController<void>.broadcast();
  final _position = StreamController<Duration>.broadcast();
  int? _frameCallback;

  Stream<void> get onPlayerComplete => _completed.stream;

  /// Sends the position with every frame during playback.
  Stream<Duration> get onPositionChanged => _position.stream;

  Duration get _currentPosition =>
      Duration(microseconds: (_audio.currentTime * 1e6).round());

  Future<Duration?> getCurrentPosition() async => _currentPosition;

  Future<void> setSource(String url) async => _audio.src = url;

  Future<void> resume() async {
    // Not awaited: without a tap on the page it would never complete, while
    // play() reports an error.
    if (_context.state != 'running') _context.resume();
    try {
      await _audio.play().toDart;
    } catch (error) {
      // A JavaScript error has no Dart type that callers could catch.
      throw Exception('Could not play the sound: $error');
    }
    _frameCallback ??= SchedulerBinding.instance.scheduleFrameCallback(_tick);
  }

  Future<void> stop() async {
    _audio.pause();
    final callback = _frameCallback;
    if (callback != null) {
      SchedulerBinding.instance.cancelFrameCallbackWithId(callback);
      _frameCallback = null;
    }
  }

  void _tick(Duration _) {
    _frameCallback = null;
    if (_audio.paused) return;
    _position.add(_currentPosition);
    _frameCallback = SchedulerBinding.instance.scheduleFrameCallback(_tick);
  }

  Exception _loadError() =>
      Exception('Audio error ${_audio.error?.code}: ${_audio.error?.message}');
}

/// Browsers always mix the sounds of a page with others.
Future<void> enableMixing(AudioPlayer player) async {}

void logAudioError(Object error, StackTrace stackTrace) =>
    debugPrint('chord_diagrams: $error\n$stackTrace');

@JS('Audio')
extension type _Audio._(JSObject _) implements JSObject {
  external _Audio();
  external set src(String url);
  external double get currentTime;
  external bool get paused;
  external _MediaError? get error;
  external JSPromise<JSAny?> play();
  external void pause();
  external set onended(JSFunction handler);
  external set onerror(JSFunction handler);
}

@JS('AudioContext')
extension type _AudioContext._(JSObject _) implements JSObject {
  external _AudioContext();
  external String get state;
  external JSObject get destination;
  external _AudioNode createMediaElementSource(_Audio audio);
  external JSPromise<JSAny?> resume();
}

extension type _AudioNode._(JSObject _) implements JSObject {
  external void connect(JSObject destination);
}

extension type _MediaError._(JSObject _) implements JSObject {
  external int get code;
  external String get message;
}
