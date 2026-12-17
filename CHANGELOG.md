# Changelog

## 0.10.0

- Added: `guitarSound` on `ChordDiagram` and `ChordDiagrams.getAudio()` to play
  guitar chords with an electric guitar sound: `GuitarSound.electricClean` or
  `GuitarSound.electricCrunch`. The default sound is unchanged.

## 0.9.0

- Added: play button via `showPlayButton: true` on `ChordDiagram`. It plays
  the chord string by string and highlights the playing string. The sound is
  synthesized natively.
- Added: `ChordDiagramsSettings.setPlayButtonColor()`,
  `setPlayButtonIconColor()` and `setStringHighlightColor()` to style the
  button and the playing string.
- Added: `ChordDiagrams.getMidiNotes()` and `ChordDiagrams.getAudio()` to use
  the notes or the sound with your own player.
- Fixed: `ChordDiagramsSettings.reset()` did not update diagrams that had
  already been rendered.
- Fixed: colors with transparency (`#RRGGBBAA`, `#RGBA`) were drawn in the
  wrong color. Alpha comes last, as in CSS.
- Changed: the minimum iOS version is now 13.0, and Linux builds need the
  GStreamer development packages.

## 0.8.1

- Fixed: Flutter's warning about a missing `FlutterFramework` dependency in
  the plugin's Swift package manifests for iOS and macOS.
- Changed: the minimum versions are now Flutter 3.41 and Dart 3.11, as
  required by `FlutterFramework`.

## 0.8.0

- Added: horizontal layout via `horizontal: true` on `ChordDiagram`,
  `ChordDiagrams.guitar()` and `ChordDiagrams.ukulele()`. Frets run left to
  right, the first string is on top as in tablature, and all text stays
  upright. Vertical and horizontal diagrams can be mixed on the same screen;
  the vertical output is unchanged.
- Fixed: 20 guitar voicings drew a capo bar across a string that is played
  open (e.g. `Dmaj7` x-x-0-2-2-2, `Em` at fret 2). These now show a regular
  barre instead.

## 0.7.0

- Guitar support: 529 chord entries with finger numbers, barré, and multiple voicings per chord.
- Ukulele support: 547 chord entries in standard C tuning.
- Built-in `ChordDiagram` widget with SVG renderer — no external dependencies needed.
- Catalog query API: `getNotes()`, `getSuffixes()`, `getPositionCount()`.
- Enharmonic resolution: `Gb` → F# voicing with original name preserved in title.
- Global styling: colors, hide title/tuning, reset to defaults.
- All platforms: Android, iOS, macOS, Windows, Linux, and Web (via WebAssembly).
