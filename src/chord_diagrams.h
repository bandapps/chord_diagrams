#ifndef FLUTTER_PLUGIN_CHORD_DIAGRAMS_H_
#define FLUTTER_PLUGIN_CHORD_DIAGRAMS_H_

#include <stdint.h>

#if _WIN32
#define CHORD_DIAGRAMS_EXPORT __declspec(dllexport)
#else
#define CHORD_DIAGRAMS_EXPORT __attribute__((visibility("default"))) __attribute__((used))
#endif

#ifdef __cplusplus
extern "C" {
#endif

// Instrument constants: 0 = guitar (6 strings), 1 = ukulele (4 strings).

// Original API — defaults to guitar.
CHORD_DIAGRAMS_EXPORT const char* chord_diagrams_get_diagram_svg(
    const char* chord_label,
    int32_t position);

CHORD_DIAGRAMS_EXPORT int32_t chord_diagrams_get_position_count(
    const char* chord_label);

CHORD_DIAGRAMS_EXPORT const char* chord_diagrams_get_notes(void);

CHORD_DIAGRAMS_EXPORT const char* chord_diagrams_get_suffixes(
    const char* note);

// v2 API — accepts instrument parameter.
CHORD_DIAGRAMS_EXPORT const char* chord_diagrams_get_diagram_svg_v2(
    const char* chord_label,
    int32_t position,
    int32_t instrument);

CHORD_DIAGRAMS_EXPORT int32_t chord_diagrams_get_position_count_v2(
    const char* chord_label,
    int32_t instrument);

CHORD_DIAGRAMS_EXPORT const char* chord_diagrams_get_notes_v2(
    int32_t instrument);

CHORD_DIAGRAMS_EXPORT const char* chord_diagrams_get_suffixes_v2(
    const char* note,
    int32_t instrument);

// Horizontal layout: frets left to right, first string (guitar high E,
// ukulele A) on top, as in tablature.
CHORD_DIAGRAMS_EXPORT const char* chord_diagrams_get_diagram_horizontal_svg(
    const char* chord_label,
    int32_t position,
    int32_t instrument);

// MIDI note of every string of a voicing, separated by newlines, in string
// order (guitar low E, ukulele G first). Muted strings are -1. "" for unknown
// chords.
CHORD_DIAGRAMS_EXPORT const char* chord_diagrams_get_midi_notes(
    const char* chord_label,
    int32_t position,
    int32_t instrument);

// Renders the voicing as a 16-bit mono WAV file into `buffer`, one string
// after another, `interval_ms` apart. `sound`: 0 = standard, 1 = electric
// clean, 2 = electric crunch; ignored for the ukulele. Returns the size in
// bytes, or 0 for unknown chords. Nothing is written if `buffer` is null or
// `capacity` is too small, so call it twice: once for the size, once with a
// buffer.
CHORD_DIAGRAMS_EXPORT int32_t chord_diagrams_render_wav(
    const char* chord_label,
    int32_t position,
    int32_t instrument,
    int32_t sound,
    int32_t interval_ms,
    uint8_t* buffer,
    int32_t capacity);

// SVG with only string `string_index` and its finger dot in the highlight
// color, to be drawn on top of the matching diagram. Same order as
// chord_diagrams_get_midi_notes(). "" for unknown chords and muted strings.
// Valid until the next call.
CHORD_DIAGRAMS_EXPORT const char* chord_diagrams_get_highlight_svg(
    const char* chord_label,
    int32_t position,
    int32_t instrument,
    int32_t horizontal,
    int32_t string_index);

// Settings (shared across instruments).
CHORD_DIAGRAMS_EXPORT void chord_diagrams_settings_reset(void);

CHORD_DIAGRAMS_EXPORT void chord_diagrams_settings_set_number(
    const char* key,
    double value);

CHORD_DIAGRAMS_EXPORT void chord_diagrams_settings_set_color(
    const char* key,
    const char* value);

#ifdef __cplusplus
}  // extern "C"
#endif

#endif  // FLUTTER_PLUGIN_CHORD_DIAGRAMS_H_
