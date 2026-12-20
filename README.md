# chord_diagrams

Guitar and ukulele chord diagrams for Flutter — just pass a chord name
like `G`, `Em7`, or `Dsus4` and get a rendered diagram, with an optional
play button to hear it.


## Features

- 1000+ chord entries: 529 guitar and 547 ukulele, each with multiple voicings.
- Fast native C++ core for chord parsing, voicing selection, and SVG generation.
- Ready-to-use `ChordDiagram` widget with built-in SVG renderer.
- Vertical and horizontal layouts, usable side by side.
- Optional play button: plays the chord string by string and highlights the
  playing string. Guitar chords also sound like an electric guitar, clean or
  crunch.
- Query available notes and suffixes for chord pickers.
- All platforms: Android, iOS, macOS, Windows, Linux, and Web.

## Screenshots

**Guitar — G (4 voicings)**

<p>
  <img src="doc/images/g_guitar_0.png" alt="G guitar position 0" width="150" />
  <img src="doc/images/g_guitar_1.png" alt="G guitar position 1" width="150" />
  <img src="doc/images/g_guitar_2.png" alt="G guitar position 2" width="150" />
  <img src="doc/images/g_guitar_3.png" alt="G guitar position 3" width="150" />
</p>

**Ukulele — G (4 voicings)**

<p>
  <img src="doc/images/g_ukulele_0.png" alt="G ukulele position 0" width="150" />
  <img src="doc/images/g_ukulele_1.png" alt="G ukulele position 1" width="150" />
  <img src="doc/images/g_ukulele_2.png" alt="G ukulele position 2" width="150" />
  <img src="doc/images/g_ukulele_3.png" alt="G ukulele position 3" width="150" />
</p>

## Installation

Add the package to your `pubspec.yaml`:

```yaml
dependencies:
  chord_diagrams: ^0.10.0
```

Then install dependencies:

```bash
flutter pub get
```

## Quick Start

Call `await ChordDiagrams.ensureInitialized()` once before using the package.
On native platforms this is effectively instant. On web it loads the WASM
module.

If you just want to show a diagram in Flutter, use `ChordDiagram`. The SVG
rendering is already handled by this package.

```dart
import 'package:flutter/material.dart';
import 'package:chord_diagrams/chord_diagrams.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ChordDiagrams.ensureInitialized();

  runApp(const MaterialApp(
    home: Scaffold(
      body: Center(
        // position: voicing index (0 = most common).
        // Use ChordDiagrams.getPositionCount('G') to get the total.
        child: ChordDiagram(
          chord: 'G',
          instrument: Instrument.guitar,
          position: 0,
          width: 300, // height is derived automatically
        ),
      ),
    ),
  ));
}
```

## Horizontal Layout

Pass `horizontal: true` to draw the neck sideways: frets run left to right
with the nut on the left, and the first string (guitar high E, ukulele A) is
on top, as in tablature. Chord name, finger numbers and tuning labels stay
upright.

```dart
ChordDiagram(chord: 'G', width: 300, horizontal: true)

ChordDiagrams.guitar('G', position: 1, horizontal: true); // raw SVG
ChordDiagrams.ukulele('C', horizontal: true);
```

Vertical and horizontal diagrams can be used on the same screen. Styling
settings apply to both layouts.

## Play Button

Pass `showPlayButton: true` to add a button that plays the chord one string
after another. The playing string is highlighted, muted strings are skipped.
Tapping the button again stops the sound, and only one diagram plays at a time.

```dart
ChordDiagram(chord: 'E', width: 300, showPlayButton: true)
```

For the guitar you can choose between three sounds:

```dart
ChordDiagram(
  chord: 'E',
  showPlayButton: true,
  guitarSound: GuitarSound.electricCrunch, // standard, electricClean
)
```

The colors of the button and the highlight can be changed, see
[Styling](#styling).

To use your own player, get the notes or the sound directly:

```dart
ChordDiagrams.getMidiNotes('E'); // [40, 47, 52, 56, 59, 64]
ChordDiagrams.getAudio('E');     // WAV file as Uint8List
```

Both take `position` and `instrument`, like `ChordDiagram`, and `getAudio`
also takes `guitarSound`.

Except on the web, playback uses
[audioplayers](https://pub.dev/packages/audioplayers). On Linux
it needs the GStreamer development packages to build, even if the play button
is not used:

```bash
sudo apt-get install libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev
```

## Build A Chord Picker

Query the catalog to drive note and suffix selectors:

```dart
await ChordDiagrams.ensureInitialized();

final notes = ChordDiagrams.getNotes();
// ['C', 'C#', 'D', 'Eb', 'E', 'F', 'F#', 'G', 'Ab', 'A', 'Bb', 'B']

final suffixes = ChordDiagrams.getSuffixes('C');
// ['', 'm', '7', 'm7', 'maj7', '6', 'm6', 'sus2', ...]

final positions = ChordDiagrams.getPositionCount('Cmaj7');
// e.g. 4
```

`position` is a zero-based voicing index. `0` is usually the most common open
or low-fret shape; higher positions move up the neck.

Enharmonic equivalents resolve automatically. For example,
`ChordDiagrams.guitar('Gb')` returns the F# voicing while preserving `"Gb"` in
the rendered title.

Supported enharmonic pairs:
`C#/Db`, `D#/Eb`, `F#/Gb`, `G#/Ab`, `A#/Bb`.

## Styling

Customize colors and visibility globally. Changes apply to all subsequent calls.

```dart
await ChordDiagrams.ensureInitialized();

ChordDiagramsSettings.setBackgroundColor('#FFFFFF');
ChordDiagramsSettings.setGridColor('#444444');
ChordDiagramsSettings.setDotColor('#444444');
ChordDiagramsSettings.setDotStrokeColor('#444444');
ChordDiagramsSettings.setFingerTextColor('#FFFFFF');
ChordDiagramsSettings.setMutedColor('#444444');
ChordDiagramsSettings.setFretNumberColor('#444444');
ChordDiagramsSettings.setTuningColor('#444444');
ChordDiagramsSettings.setTitleColor('#444444');

// Play button (showPlayButton: true)
ChordDiagramsSettings.setPlayButtonColor('#444444');
ChordDiagramsSettings.setPlayButtonIconColor('#FFFFFF');

// String that is currently playing
ChordDiagramsSettings.setStringHighlightColor('#FF8800');

ChordDiagramsSettings.setHideTitle(true);
ChordDiagramsSettings.setHideTuning(true);

ChordDiagramsSettings.reset();
```

The values shown are the defaults. Until you set them, the play button follows
the dot color and its symbol the finger number color.

## Supported Chords

**Guitar:** 529 chord entries using standard tuning `E2-A2-D3-G3-B3-E4`.

**Ukulele:** 547 chord entries using standard tuning `G4-C4-E4-A4`.

Supported suffixes include:
major, minor, 7, m7, 6, m6, 9, m9, 11, 13, maj7, maj9, dim, dim7, aug, sus2,
sus4, 7sus4, add9, m7b5, 7b5, 7b9, 7#9, alt, and slash chords.

## Platforms

Minimum requirements:

| Platform | Minimum |
|---|---|
| Android | API 24 |
| iOS | 13.0 |
| macOS | 10.15 |
| Windows | Windows 10 |
| Linux | x64, arm64 |
| Web | Modern browsers with WebAssembly |

Web uses WebAssembly. Native platforms use the bundled C++ implementation
through FFI.

## Demo App

Run the example app:

```bash
cd example
flutter run -d chrome
```

## Acknowledgements

Based on [chords-db](https://github.com/tombatossals/chords-db) and
[react-chords](https://github.com/tombatossals/react-chords) by David Rubert,
MIT License.
