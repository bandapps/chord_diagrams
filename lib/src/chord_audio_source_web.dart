import 'dart:async';
import 'dart:js_interop';

import 'package:audioplayers/audioplayers.dart';

import 'chord_diagrams_api.dart';
import 'guitar_sound.dart';
import 'instrument.dart';

/// Chords kept for playing them again, about 0.5 MB each.
const _cacheSize = 20;

/// Addresses of the rendered chords, the one played last at the end.
final _urls = <String, String>{};

/// Returns a playable source for a voicing, or `null` for unknown chords.
///
/// The audio is rendered in a web worker, so the page does not freeze.
Future<Source?> chordAudioSource(
  String chord, {
  required int position,
  required Instrument instrument,
  required GuitarSound guitarSound,
}) async {
  final key = '${instrument.index}:${guitarSound.index}:$chord:$position';
  var url = _urls.remove(key);
  if (url == null) {
    final wav = await _render(chord, position, instrument, guitarSound);
    if (wav == null) return null;
    // Not BytesSource: audioplayers would turn the bytes into a base64 address
    // on the main thread for every playback.
    url = _createObjectUrl(wav);
  }
  _urls[key] = url;
  if (_urls.length > _cacheSize) {
    _revokeObjectUrl(_urls.remove(_urls.keys.first)!);
  }
  return UrlSource(url, mimeType: 'audio/wav');
}

Future<_Blob?> _render(
  String chord,
  int position,
  Instrument instrument,
  GuitarSound guitarSound,
) async {
  try {
    return await _AudioWorker.instance.render(
      chord,
      position,
      instrument,
      guitarSound,
    );
  } on _WorkerUnavailable {
    // E.g. forbidden by the site's content security policy. A short freeze is
    // better than no sound.
    final wav = ChordDiagrams.getAudio(
      chord,
      position: position,
      instrument: instrument,
      guitarSound: guitarSound,
    );
    if (wav.isEmpty) return null;
    return _Blob([wav.toJS].toJS, _BlobOptions(type: 'audio/wav'));
  }
}

class _WorkerUnavailable implements Exception {}

/// Started by the first chord and kept for the following ones.
class _AudioWorker {
  _AudioWorker() {
    final url = Uri.base.resolve(
      'assets/packages/chord_diagrams/assets/chord_audio_worker.js',
    );
    try {
      _worker = _Worker('$url')
        ..onmessage = _onMessage.toJS
        ..onerror = _onError.toJS;
    } catch (_) {
      // The constructor throws a JavaScript error, which has no Dart type.
      _worker = null;
    }
  }

  static final instance = _AudioWorker();

  _Worker? _worker;
  final _pending = <int, Completer<_Blob?>>{};
  var _nextId = 0;

  Future<_Blob?> render(
    String chord,
    int position,
    Instrument instrument,
    GuitarSound guitarSound,
  ) {
    final worker = _worker;
    if (worker == null) throw _WorkerUnavailable();
    final id = _nextId++;
    final completer = _pending[id] = Completer();
    worker.postMessage(
      _Request(
        id: id,
        chord: chord,
        position: position,
        instrument: instrument.index,
        sound: guitarSound.index,
        interval: ChordDiagrams.stringInterval.inMilliseconds,
      ),
    );
    return completer.future;
  }

  void _onMessage(_MessageEvent event) {
    final response = event.data;
    if (response.error != null) {
      _disable();
    } else {
      _pending.remove(response.id)?.complete(response.wav);
    }
  }

  // The script could not be loaded or has crashed.
  void _onError(JSObject event) => _disable();

  void _disable() {
    _worker?.terminate();
    _worker = null;
    final pending = [..._pending.values];
    _pending.clear();
    for (final completer in pending) {
      completer.completeError(_WorkerUnavailable());
    }
  }
}

// --- Browser APIs ---

@JS('URL.createObjectURL')
external String _createObjectUrl(_Blob blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(String url);

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external _Blob(JSArray<JSUint8Array> parts, _BlobOptions options);
}

extension type _BlobOptions._(JSObject _) implements JSObject {
  external _BlobOptions({String type});
}

@JS('Worker')
extension type _Worker._(JSObject _) implements JSObject {
  external _Worker(String url);
  external void postMessage(JSObject message);
  external void terminate();
  external set onmessage(JSFunction handler);
  external set onerror(JSFunction handler);
}

extension type _MessageEvent._(JSObject _) implements JSObject {
  external _Response get data;
}

extension type _Request._(JSObject _) implements JSObject {
  external _Request({
    int id,
    String chord,
    int position,
    int instrument,
    int sound,
    int interval,
  });
}

extension type _Response._(JSObject _) implements JSObject {
  external int get id;
  external _Blob? get wav;
  external String? get error;
}
