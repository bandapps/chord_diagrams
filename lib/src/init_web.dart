import 'package:flutter/services.dart';
import 'package:wasm_ffi/ffi.dart';

Future<DynamicLibrary> loadChordDiagramsLibrary() async {
  const jsAsset = 'packages/chord_diagrams/assets/chord_diagrams.js';
  const wasmAsset = 'packages/chord_diagrams/assets/chord_diagrams.wasm';

  await _verifyGeneratedAsset(jsAsset);
  await _verifyGeneratedAsset(wasmAsset);

  return DynamicLibrary.open(
    'assets/$jsAsset',
    moduleName: 'ChordDiagramsModule',
  );
}

Future<void> _verifyGeneratedAsset(String assetPath) async {
  final asset = await rootBundle.load(assetPath);
  final bytes = asset.buffer.asUint8List();
  const placeholder = 'GENERATE_WITH_TOOL_BUILD_WEB_WASM';
  final marker = placeholder.codeUnits;
  if (bytes.length == marker.length) {
    var matches = true;
    for (var i = 0; i < marker.length; i++) {
      if (bytes[i] != marker[i]) {
        matches = false;
        break;
      }
    }
    if (matches) {
      throw StateError(
        'Web support is scaffolded but the WASM artifacts were not generated. '
        'Run `tool/build_web_wasm.sh` after installing Emscripten.',
      );
    }
  }
}
