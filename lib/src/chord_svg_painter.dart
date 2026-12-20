import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/widgets.dart';

const _diagramFontFamily = 'packages/chord_diagrams/ChordDiagramsNotoSans';

/// Renders a chord diagram SVG string directly on a Flutter Canvas.
///
/// All parsing happens once in the constructor. [paint] only executes
/// pre-built draw commands — no string processing, no regex, no allocation.
class ChordSvgPainter extends CustomPainter {
  ChordSvgPainter(this._svg) {
    if (_svg.isEmpty) return;
    _parse(_svg);
  }

  final String _svg;
  double _viewBoxWidth = 80;
  double _viewBoxHeight = 78;
  final List<_DrawCommand> _commands = [];

  Size get viewBoxSize => Size(_viewBoxWidth, _viewBoxHeight);

  double get aspectRatio => _viewBoxWidth / _viewBoxHeight;

  @override
  void paint(Canvas canvas, Size size) {
    if (_commands.isEmpty) return;

    // xMinYMin meet: scale uniformly, align top-left
    final scale = math.min(
      size.width / _viewBoxWidth,
      size.height / _viewBoxHeight,
    );
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, size.height));
    canvas.scale(scale, scale);

    for (final cmd in _commands) {
      cmd.draw(canvas);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(ChordSvgPainter oldDelegate) => _svg != oldDelegate._svg;

  // --- Parsing (runs once in constructor) ---

  void _parse(String svg) {
    final vbMatch = _reViewBox.firstMatch(svg);
    if (vbMatch != null) {
      final parts = vbMatch.group(1)!.split(_reWhitespace);
      if (parts.length == 4) {
        _viewBoxWidth = double.tryParse(parts[2]) ?? 80;
        _viewBoxHeight = double.tryParse(parts[3]) ?? 78;
      }
    }
    _parseElements(svg, Float64List.fromList(_identityMatrix));
  }

  void _parseElements(String content, Float64List transform) {
    var pos = 0;
    while (pos < content.length) {
      final tagStart = content.indexOf('<', pos);
      if (tagStart < 0 || tagStart + 1 >= content.length) break;

      if (content[tagStart + 1] == '/') {
        pos = content.indexOf('>', tagStart) + 1;
        if (pos == 0) break;
        continue;
      }

      final tagEnd = content.indexOf('>', tagStart);
      if (tagEnd < 0) break;

      final tagName = _readTagName(content, tagStart + 1);

      switch (tagName) {
        case 'rect':
          _parseRect(content.substring(tagStart, tagEnd + 1), transform);
          pos = tagEnd + 1;
          break;
        case 'circle':
          _parseCircle(content.substring(tagStart, tagEnd + 1), transform);
          pos = tagEnd + 1;
          break;
        case 'path':
          _parsePath(content.substring(tagStart, tagEnd + 1), transform);
          pos = tagEnd + 1;
          break;
        case 'text':
          final closeTag = content.indexOf('</text>', tagStart);
          if (closeTag < 0) {
            pos = tagEnd + 1;
            break;
          }
          _parseText(content.substring(tagStart, closeTag + 7), transform);
          pos = closeTag + 7;
          break;
        case 'g':
          final closeG = _findClosingG(content, tagStart);
          if (closeG < 0) {
            pos = tagEnd + 1;
            break;
          }
          final attrs = _readAttrs(content, tagStart, tagEnd);
          final childTransform = _multiplyMatrix(
            transform,
            _parseTransformAttr(attrs['transform'] ?? ''),
          );
          _parseElements(content.substring(tagEnd + 1, closeG), childTransform);
          pos = closeG + 4;
          break;
        default:
          pos = tagEnd + 1;
          break;
      }
    }
  }

  // --- Element parsers ---

  void _parseRect(String tag, Float64List transform) {
    final a = _readAttrsFromTag(tag);
    final x = _d(a['x']);
    final y = _d(a['y']);
    final w = _d(a['width']);
    final h = _d(a['height']);
    final fill = a['fill'];
    if (fill == null) return;
    final paint = Paint()..color = _paintColor(fill, _opacity(a));
    // Convert rect to path
    final path = Path()..addRect(Rect.fromLTWH(x, y, w, h));
    _commands.add(_TransformedPathCmd(path, paint, transform));
  }

  void _parseCircle(String tag, Float64List transform) {
    final a = _readAttrsFromTag(tag);
    final cx = _d(a['cx']);
    final cy = _d(a['cy']);
    final r = _d(a['r']);

    // Convert circle to path with addOval
    final oval = Rect.fromCircle(center: Offset(cx, cy), radius: r);

    final fill = a['fill'];
    if (fill != null && fill != 'transparent') {
      final path = Path()..addOval(oval);
      final paint = Paint()..color = _paintColor(fill, _opacity(a));
      _commands.add(_TransformedPathCmd(path, paint, transform));
    }
    final stroke = a['stroke'];
    final sw = _d(a['stroke-width']);
    if (stroke != null && sw > 0) {
      final path = Path()..addOval(oval);
      final paint = Paint()
        ..color = _paintColor(stroke, _opacity(a, 'stroke-opacity'))
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw;
      _commands.add(_TransformedPathCmd(path, paint, transform));
    }
  }

  void _parsePath(String tag, Float64List transform) {
    final a = _readAttrsFromTag(tag);
    final d = a['d'];
    if (d == null) return;

    // Path-level transform (e.g. on capo endcap paths)
    final pathTransform = _multiplyMatrix(
      transform,
      _parseTransformAttr(a['transform'] ?? ''),
    );

    final path = _buildPath(d);
    final hasStroke = a.containsKey('stroke');
    final hasFill = a.containsKey('fill') && a['fill'] != 'none';

    if (hasFill) {
      final paint = Paint()..color = _paintColor(a['fill']!, _opacity(a));
      _commands.add(_TransformedPathCmd(path, paint, pathTransform));
    }

    if (hasStroke) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..color = _paintColor(a['stroke']!, _opacity(a, 'stroke-opacity'))
        ..strokeWidth = _d(a['stroke-width'], 1.0);
      switch (a['stroke-linecap']) {
        case 'round':
          paint.strokeCap = StrokeCap.round;
        case 'square':
          paint.strokeCap = StrokeCap.square;
      }
      if (a['stroke-linejoin'] == 'round') {
        paint.strokeJoin = StrokeJoin.round;
      }
      _commands.add(_TransformedPathCmd(path, paint, pathTransform));
    }
  }

  void _parseText(String tag, Float64List transform) {
    final attrEnd = tag.indexOf('>');
    final textContent = tag.substring(attrEnd + 1, tag.indexOf('</text>'));
    final a = _readAttrsFromTag(tag.substring(0, attrEnd + 1));

    final x = _d(a['x']);
    final y = _d(a['y']);
    final fill = a['fill'] ?? '#000';
    final anchor = a['text-anchor'] ?? 'start';
    final fontSize = _parseFontSize(a['font-size'] ?? '5');

    // Use Paragraph API for accurate baseline positioning
    final style = ui.ParagraphStyle(
      fontFamily: _diagramFontFamily,
      fontSize: fontSize,
      textAlign: TextAlign.left,
    );
    final builder = ui.ParagraphBuilder(style)
      ..pushStyle(
        ui.TextStyle(
          color: _paintColor(fill, _opacity(a)),
          fontSize: fontSize,
          fontFamily: _diagramFontFamily,
        ),
      )
      ..addText(textContent)
      ..pop();
    final paragraph = builder.build()
      ..layout(const ui.ParagraphConstraints(width: double.infinity));

    // Text anchor: offset by width * multiplier
    final anchorMultiplier = anchor == 'middle'
        ? 0.5
        : anchor == 'end'
        ? 1.0
        : 0.0;
    final dx = x - paragraph.maxIntrinsicWidth * anchorMultiplier;
    // SVG y = alphabetic baseline
    final dy = y - paragraph.alphabeticBaseline;

    _commands.add(_TextCmd(paragraph, Offset(dx, dy), transform));
  }

  // --- Path builder ---

  Path _buildPath(String d) {
    final path = Path();
    final tokens = _rePathToken.allMatches(d).map((m) => m.group(0)!).toList();
    var i = 0;
    var cx = 0.0, cy = 0.0;

    while (i < tokens.length) {
      final t = tokens[i];
      switch (t) {
        case 'M':
          cx = double.parse(tokens[++i]);
          cy = double.parse(tokens[++i]);
          path.moveTo(cx, cy);
          break;
        case 'm':
          cx += double.parse(tokens[++i]);
          cy += double.parse(tokens[++i]);
          path.moveTo(cx, cy);
          break;
        case 'H':
          cx = double.parse(tokens[++i]);
          path.lineTo(cx, cy);
          break;
        case 'h':
          cx += double.parse(tokens[++i]);
          path.lineTo(cx, cy);
          break;
        case 'V':
          cy = double.parse(tokens[++i]);
          path.lineTo(cx, cy);
          break;
        case 'v':
          cy += double.parse(tokens[++i]);
          path.lineTo(cx, cy);
          break;
        case 'L':
          cx = double.parse(tokens[++i]);
          cy = double.parse(tokens[++i]);
          path.lineTo(cx, cy);
          break;
        case 'l':
          cx += double.parse(tokens[++i]);
          cy += double.parse(tokens[++i]);
          path.lineTo(cx, cy);
          break;
        case 'a':
          final rx = double.parse(tokens[++i]);
          final ry = double.parse(tokens[++i]);
          i++; // x-rotation
          final largeArc = tokens[++i] == '1';
          final sweep = tokens[++i] == '1';
          final adx = double.parse(tokens[++i]);
          final ady = double.parse(tokens[++i]);
          path.arcToPoint(
            Offset(cx + adx, cy + ady),
            radius: Radius.elliptical(rx, ry),
            largeArc: largeArc,
            clockwise: sweep,
          );
          cx += adx;
          cy += ady;
          break;
        case 'A':
          final rx = double.parse(tokens[++i]);
          final ry = double.parse(tokens[++i]);
          i++; // x-rotation
          final largeArc = tokens[++i] == '1';
          final sweep = tokens[++i] == '1';
          cx = double.parse(tokens[++i]);
          cy = double.parse(tokens[++i]);
          path.arcToPoint(
            Offset(cx, cy),
            radius: Radius.elliptical(rx, ry),
            largeArc: largeArc,
            clockwise: sweep,
          );
          break;
        case 'Z' || 'z':
          path.close();
          break;
        default:
          break;
      }
      i++;
    }
    return path;
  }

  // --- Affine matrix helpers ---

  static const _identityMatrix = <double>[
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
  ];

  static Float64List _parseTransformAttr(String s) {
    if (s.isEmpty) return Float64List.fromList(_identityMatrix);

    var result = Float64List.fromList(_identityMatrix);

    final translateMatch = _reTranslate.firstMatch(s);
    if (translateMatch != null) {
      final tx = double.tryParse(translateMatch.group(1)!) ?? 0;
      final ty = double.tryParse(translateMatch.group(2) ?? '0') ?? 0;
      result = _multiplyMatrix(result, _translateMatrix(tx, ty));
    }

    final rotateMatch = _reRotate.firstMatch(s);
    if (rotateMatch != null) {
      final deg = double.tryParse(rotateMatch.group(1)!) ?? 0;
      final rad = deg * math.pi / 180;
      result = _multiplyMatrix(result, _rotateMatrix(rad));
    }

    return result;
  }

  static Float64List _translateMatrix(double tx, double ty) {
    return Float64List.fromList([
      1,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      1,
      0,
      tx,
      ty,
      0,
      1,
    ]);
  }

  static Float64List _rotateMatrix(double radians) {
    final c = math.cos(radians);
    final s = math.sin(radians);
    return Float64List.fromList([
      c,
      s,
      0,
      0,
      -s,
      c,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      1,
    ]);
  }

  static Float64List _multiplyMatrix(Float64List a, Float64List b) {
    // Check if either is identity to skip multiplication
    if (_isIdentity(b)) return a;
    if (_isIdentity(a)) return b;

    final result = Float64List(16);
    for (var row = 0; row < 4; row++) {
      for (var col = 0; col < 4; col++) {
        var sum = 0.0;
        for (var k = 0; k < 4; k++) {
          sum += a[row + k * 4] * b[k + col * 4];
        }
        result[row + col * 4] = sum;
      }
    }
    return result;
  }

  static bool _isIdentity(Float64List m) {
    return m[0] == 1 &&
        m[1] == 0 &&
        m[4] == 0 &&
        m[5] == 1 &&
        m[12] == 0 &&
        m[13] == 0 &&
        m[15] == 1;
  }

  // --- Shared helpers ---

  static String _readTagName(String content, int start) {
    var end = start;
    while (end < content.length) {
      final c = content[end];
      if (c == ' ' || c == '>' || c == '/') break;
      end++;
    }
    return content.substring(start, end);
  }

  static Map<String, String> _readAttrs(
    String content,
    int tagStart,
    int tagEnd,
  ) {
    return _readAttrsFromTag(content.substring(tagStart, tagEnd + 1));
  }

  static Map<String, String> _readAttrsFromTag(String tag) {
    final attrs = <String, String>{};
    for (final m in _reAttr.allMatches(tag)) {
      attrs[m.group(1)!] = m.group(2)!;
    }
    return attrs;
  }

  static int _findClosingG(String content, int start) {
    var depth = 0;
    var pos = start;
    while (pos < content.length) {
      final nextOpen = content.indexOf('<g', pos + 1);
      final nextClose = content.indexOf('</g>', pos + 1);
      if (nextClose < 0) return -1;
      if (nextOpen >= 0 && nextOpen < nextClose) {
        final afterG = nextOpen + 2;
        if (afterG < content.length &&
            (content[afterG] == ' ' || content[afterG] == '>')) {
          depth++;
        }
        pos = nextOpen + 1;
      } else {
        if (depth == 0) return nextClose;
        depth--;
        pos = nextClose + 1;
      }
    }
    return -1;
  }

  // Font size defaults: root em = 14px, 1pt = 96/72 px.
  // SvgTheme.fontSize = 14, points-to-pixels = 96/72.
  static const _rootFontSize = 14.0;
  static const _ptToPixel = 96.0 / 72.0;

  static double _parseFontSize(String s) {
    if (s.endsWith('rem')) {
      return (double.tryParse(s.substring(0, s.length - 3)) ?? 1) *
          _rootFontSize;
    }
    if (s.endsWith('em')) {
      return (double.tryParse(s.substring(0, s.length - 2)) ?? 1) *
          _rootFontSize;
    }
    if (s.endsWith('pt')) {
      return (double.tryParse(s.substring(0, s.length - 2)) ?? 1) * _ptToPixel;
    }
    if (s.endsWith('px')) {
      return double.tryParse(s.substring(0, s.length - 2)) ?? 5.0;
    }
    return double.tryParse(s) ?? 5.0;
  }

  /// Parses the CSS hex colors used in diagrams and settings.
  static Color parseColor(String hex) {
    if (hex == 'transparent') return const Color(0x00000000);
    hex = hex.replaceFirst('#', '');
    // Short forms: #RGB and #RGBA.
    if (hex.length == 3 || hex.length == 4) {
      hex = hex.split('').map((digit) => '$digit$digit').join();
    }
    // CSS puts alpha last (#RRGGBBAA), Color expects it first.
    if (hex.length == 6) {
      hex = 'FF$hex';
    } else if (hex.length == 8) {
      hex = hex.substring(6) + hex.substring(0, 6);
    }
    final value = int.tryParse(hex, radix: 16);
    if (value == null) return const Color(0xFF000000);
    return Color(value);
  }

  static double _d(String? s, [double fallback = 0]) =>
      s == null ? fallback : (double.tryParse(s) ?? fallback);

  // Combines the color's own transparency with the SVG opacity.
  static Color _paintColor(String hex, double opacity) {
    final color = parseColor(hex);
    return color.withValues(alpha: color.a * opacity);
  }

  static double _opacity(
    Map<String, String> attrs, [
    String key = 'fill-opacity',
  ]) {
    final opacity = _d(attrs['opacity'], 1.0);
    final specific = _d(attrs[key], 1.0);
    return (opacity * specific).clamp(0.0, 1.0);
  }

  static final _reViewBox = RegExp(r'viewBox="([^"]+)"');
  static final _reWhitespace = RegExp(r'\s+');
  static final _reAttr = RegExp(r'([\w-]+)="([^"]*)"');
  static final _reTranslate = RegExp(r'translate\(([^,)]+),?\s*([^)]*)\)');
  static final _reRotate = RegExp(r'rotate\(([^)]+)\)');
  static final _rePathToken = RegExp(r'[MmHhVvLlAaZz]|[-+]?[0-9]*\.?[0-9]+');
}

// --- Draw commands ---

sealed class _DrawCommand {
  void draw(Canvas canvas);
}

class _TransformedPathCmd extends _DrawCommand {
  _TransformedPathCmd(this.path, this.paint, this.transform);
  final Path path;
  final Paint paint;
  final Float64List transform;

  @override
  void draw(Canvas canvas) {
    canvas.save();
    canvas.transform(transform);
    canvas.drawPath(path, paint);
    canvas.restore();
  }
}

class _TextCmd extends _DrawCommand {
  _TextCmd(this.paragraph, this.offset, this.transform);
  final ui.Paragraph paragraph;
  final Offset offset;
  final Float64List transform;

  @override
  void draw(Canvas canvas) {
    canvas.save();
    canvas.transform(transform);
    canvas.drawParagraph(paragraph, offset);
    canvas.restore();
  }
}
