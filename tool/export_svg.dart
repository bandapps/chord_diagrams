import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

typedef GetDiagramSvgV2C = Pointer<Utf8> Function(Pointer<Utf8>, Int32, Int32);
typedef GetDiagramSvgV2Dart = Pointer<Utf8> Function(Pointer<Utf8>, int, int);
typedef GetPositionCountV2C = Int32 Function(Pointer<Utf8>, Int32);
typedef GetPositionCountV2Dart = int Function(Pointer<Utf8>, int);

void main() {
  final lib = DynamicLibrary.open('build/libchord_diagrams.dylib');
  final getSvg = lib.lookupFunction<GetDiagramSvgV2C, GetDiagramSvgV2Dart>(
    'chord_diagrams_get_diagram_svg_v2',
  );
  final getCount = lib
      .lookupFunction<GetPositionCountV2C, GetPositionCountV2Dart>(
        'chord_diagrams_get_position_count_v2',
      );

  final dir = Directory('/Users/peter/Desktop/fret_test');
  if (!dir.existsSync()) dir.createSync();

  // Guitar (instrument=0), Ukulele (instrument=1)
  final tests = <Map<String, dynamic>>[
    // Ukulele - the problematic C,3
    {'chord': 'C', 'pos': 3, 'inst': 1, 'label': 'uke_C_3'},
    // Ukulele - other voicings with base_fret > 1
    {'chord': 'C', 'pos': 2, 'inst': 1, 'label': 'uke_C_2'},
    {'chord': 'G', 'pos': 1, 'inst': 1, 'label': 'uke_G_1'},
    {'chord': 'G', 'pos': 2, 'inst': 1, 'label': 'uke_G_2'},
    {'chord': 'G', 'pos': 3, 'inst': 1, 'label': 'uke_G_3'},
    {'chord': 'A', 'pos': 2, 'inst': 1, 'label': 'uke_A_2'},
    {'chord': 'A', 'pos': 3, 'inst': 1, 'label': 'uke_A_3'},
    // Guitar - barre voicings
    {'chord': 'G', 'pos': 1, 'inst': 0, 'label': 'guitar_G_1'},
    {'chord': 'G', 'pos': 2, 'inst': 0, 'label': 'guitar_G_2'},
    {'chord': 'G', 'pos': 3, 'inst': 0, 'label': 'guitar_G_3'},
    {'chord': 'C', 'pos': 1, 'inst': 0, 'label': 'guitar_C_1'},
    {'chord': 'C', 'pos': 2, 'inst': 0, 'label': 'guitar_C_2'},
    {'chord': 'F', 'pos': 0, 'inst': 0, 'label': 'guitar_F_0'},
    {'chord': 'F', 'pos': 1, 'inst': 0, 'label': 'guitar_F_1'},
    // Guitar - high fret numbers (10+)
    {'chord': 'A', 'pos': 3, 'inst': 0, 'label': 'guitar_A_3'},
    {'chord': 'E', 'pos': 2, 'inst': 0, 'label': 'guitar_E_2'},
  ];

  for (final t in tests) {
    final name = t['chord'] as String;
    final pos = t['pos'] as int;
    final inst = t['inst'] as int;
    final label = t['label'] as String;
    final c = name.toNativeUtf8();
    final svg = getSvg(c, pos, inst).toDartString();
    malloc.free(c);
    File('${dir.path}/$label.svg').writeAsStringSync(svg);
    print('Wrote $label.svg');
  }
}
