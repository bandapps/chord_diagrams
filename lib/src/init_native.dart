import 'dart:ffi';
import 'dart:io';

Future<DynamicLibrary> loadChordDiagramsLibrary() async {
  if (Platform.isAndroid) {
    return DynamicLibrary.open('libchord_diagrams.so');
  }
  if (Platform.isWindows) {
    return DynamicLibrary.open('chord_diagrams.dll');
  }
  if (Platform.isLinux) {
    return DynamicLibrary.open('libchord_diagrams.so');
  }
  if (Platform.isMacOS || Platform.isIOS) {
    final process = DynamicLibrary.process();
    if (process.providesSymbol('chord_diagrams_get_diagram_svg_v2')) {
      return process;
    }

    final executableDir = File(Platform.resolvedExecutable).parent.path;
    String bundleCandidate(String relativePath) {
      return Uri.directory(
        '$executableDir/',
      ).resolve(relativePath).toFilePath(windows: false);
    }

    final candidates = <String>[
      // Local build (flutter test context)
      'build/libchord_diagrams.dylib',
      'chord_diagrams.framework/chord_diagrams',
      bundleCandidate(
        'Contents/Frameworks/chord_diagrams.framework/chord_diagrams',
      ),
      bundleCandidate('../Frameworks/chord_diagrams.framework/chord_diagrams'),
      bundleCandidate(
        '../../../chord_diagrams/chord_diagrams.framework/chord_diagrams',
      ),
      bundleCandidate(
        '../../../chord_diagrams/chord_diagrams.framework/Versions/A/chord_diagrams',
      ),
      bundleCandidate(
        '../../../PackageFrameworks/chord_diagrams.framework/chord_diagrams',
      ),
      bundleCandidate(
        '../../../PackageFrameworks/chord_diagrams.framework/Versions/A/chord_diagrams',
      ),
      bundleCandidate(
        '../../../FlutterMacOS/PackageFrameworks/chord_diagrams.framework/chord_diagrams',
      ),
      bundleCandidate(
        '../../../FlutterMacOS/PackageFrameworks/chord_diagrams.framework/Versions/A/chord_diagrams',
      ),
    ];

    Object? lastError;
    for (final candidate in candidates) {
      try {
        return DynamicLibrary.open(candidate);
      } catch (error) {
        lastError = error;
      }
    }

    if (lastError != null) {
      throw lastError;
    }
    throw ArgumentError('Failed to load chord_diagrams dynamic library.');
  }
  throw UnsupportedError(
    'chord_diagrams is not available on ${Platform.operatingSystem}.',
  );
}
