import 'package:flutter/foundation.dart' show internal;

import 'proxy_ffi.dart';
import 'proxy_ffi_utf8.dart';

import 'chord_diagrams_api.dart';

typedef _NativeSettingsResetC = Void Function();
typedef _NativeSettingsResetDart = void Function();
typedef _NativeSettingsSetNumberC = Void Function(Pointer<Utf8>, Double);
typedef _NativeSettingsSetNumberDart = void Function(Pointer<Utf8>, double);
typedef _NativeSettingsSetColorC = Void Function(Pointer<Utf8>, Pointer<Utf8>);
typedef _NativeSettingsSetColorDart =
    void Function(Pointer<Utf8>, Pointer<Utf8>);

/// Controls the visual style of generated chord diagrams.
///
/// All color values are CSS hex strings (e.g. `'#FF0000'`).
/// Defaults are white background with `#444` lines and markers.
/// Changing any setting invalidates the native SVG cache.
class ChordDiagramsSettings {
  ChordDiagramsSettings._();

  /// Incremented on every settings change. Used as part of the Dart-side
  /// painter cache key so that cached painters are invalidated automatically.
  static int generation = 0;

  static const _defaultDotColor = '#444444';
  static const _defaultFingerTextColor = '#FFFFFF';

  /// Current dot colors, so the play button matches the diagram.
  @internal
  static String dotColor = _defaultDotColor;
  @internal
  static String fingerTextColor = _defaultFingerTextColor;

  /// Whether the title is hidden, which decides where the play button fits.
  @internal
  static bool hideTitle = false;

  static _NativeSettingsResetDart? _reset;
  static _NativeSettingsSetNumberDart? _setNumber;
  static _NativeSettingsSetColorDart? _setColor;

  /// Resets all colors to their defaults.
  static void reset() {
    (_reset ??= ChordDiagrams.nativeLibrary
        .lookupFunction<_NativeSettingsResetC, _NativeSettingsResetDart>(
          'chord_diagrams_settings_reset',
        ))();
    dotColor = _defaultDotColor;
    fingerTextColor = _defaultFingerTextColor;
    hideTitle = false;
    generation++;
  }

  /// Sets the diagram background color. Default: `'#FFFFFF'`.
  static void setBackgroundColor(String hex) => _color('backgroundColor', hex);

  /// Sets the fret/string grid line color. Default: `'#444444'`.
  static void setGridColor(String hex) => _color('gridColor', hex);

  /// Sets the fretted-note dot fill color. Default: `'#444444'`.
  static void setDotColor(String hex) {
    _color('dotColor', hex);
    dotColor = hex;
  }

  /// Sets the dot outline stroke color. Default: `'#444444'`.
  static void setDotStrokeColor(String hex) => _color('dotStrokeColor', hex);

  /// Sets the finger number text color inside dots. Default: `'#FFFFFF'`.
  static void setFingerTextColor(String hex) {
    _color('fingerTextColor', hex);
    fingerTextColor = hex;
  }

  /// Sets the muted string marker (x) color. Default: `'#444444'`.
  static void setMutedColor(String hex) => _color('mutedColor', hex);

  /// Sets the fret position number color. Default: `'#444444'`.
  static void setFretNumberColor(String hex) => _color('fretNumberColor', hex);

  /// Sets the tuning label color below the strings. Default: `'#444444'`.
  static void setTuningColor(String hex) => _color('tuningColor', hex);

  /// Sets the chord title color above the diagram. Default: `'#444444'`.
  static void setTitleColor(String hex) => _color('titleColor', hex);

  /// Sets the color of the string that is playing, see
  /// `ChordDiagram.showPlayButton`. Default: `'#FF8800'`.
  static void setHighlightColor(String hex) => _color('highlightColor', hex);

  /// Hides the chord title above the diagram. Default: `false`.
  static void setHideTitle(bool hide) {
    _number('hideTitle', hide ? 1 : 0);
    hideTitle = hide;
  }

  /// Hides the tuning labels below the strings. Default: `false`.
  static void setHideTuning(bool hide) => _number('hideTuning', hide ? 1 : 0);

  static void _number(String key, double value) {
    final keyPointer = key.toNativeUtf8();
    try {
      (_setNumber ??= ChordDiagrams.nativeLibrary
          .lookupFunction<
            _NativeSettingsSetNumberC,
            _NativeSettingsSetNumberDart
          >('chord_diagrams_settings_set_number'))(keyPointer, value);
    } finally {
      malloc.free(keyPointer);
    }
    generation++;
  }

  static final _hexColor = RegExp(r'^#[0-9A-Fa-f]{3,8}$');

  static void _color(String key, String value) {
    if (!_hexColor.hasMatch(value)) {
      throw ArgumentError.value(value, 'value', 'Must be a CSS hex color (e.g. "#FF0000")');
    }
    final keyPointer = key.toNativeUtf8();
    final valuePointer = value.toNativeUtf8();
    try {
      (_setColor ??= ChordDiagrams.nativeLibrary
          .lookupFunction<
            _NativeSettingsSetColorC,
            _NativeSettingsSetColorDart
          >('chord_diagrams_settings_set_color'))(keyPointer, valuePointer);
    } finally {
      malloc.free(keyPointer);
      malloc.free(valuePointer);
    }
    generation++;
  }
}
