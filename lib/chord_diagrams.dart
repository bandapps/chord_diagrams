/// Native-first Flutter plugin for generating chord diagram SVGs.
///
/// Supports guitar (6 strings) and ukulele (4 strings).
///
/// ```dart
/// await ChordDiagrams.ensureInitialized();
/// final guitarSvg = ChordDiagrams.guitar('G');
/// final ukuleleSvg = ChordDiagrams.ukulele('C');
/// final horizontalSvg = ChordDiagrams.guitar('G', horizontal: true);
/// ```
library;

export 'src/chord_diagrams_api.dart';
export 'src/chord_diagrams_settings.dart';
export 'src/chord_diagrams_widget.dart';
export 'src/guitar_sound.dart';
export 'src/instrument.dart';
