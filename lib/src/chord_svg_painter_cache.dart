import 'chord_svg_painter.dart';

/// Bounded cache for parsed [ChordSvgPainter] instances.
///
/// Avoids re-parsing the same SVG string on widget rebuilds.
/// The cache key encodes instrument, chord, position, and the current
/// settings generation so that entries are implicitly invalidated when
/// settings change.
class ChordSvgPainterCache {
  ChordSvgPainterCache._();

  static const _maxEntries = 256;
  // insertion-order linked map — oldest entries are first
  static final _cache = <String, ChordSvgPainter>{};

  /// Returns a cached painter or creates (and caches) a new one.
  static ChordSvgPainter get(
    String svg, {
    required String cacheKey,
  }) {
    final existing = _cache.remove(cacheKey);
    if (existing != null) {
      // Move to end (most recently used)
      _cache[cacheKey] = existing;
      return existing;
    }
    final painter = ChordSvgPainter(svg);
    if (_cache.length >= _maxEntries) {
      _cache.remove(_cache.keys.first);
    }
    _cache[cacheKey] = painter;
    return painter;
  }

  /// Removes all cached painters.
  static void clear() => _cache.clear();
}
