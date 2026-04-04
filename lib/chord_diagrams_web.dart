import 'package:flutter_web_plugins/flutter_web_plugins.dart';

/// Web plugin registration for Pub.dev platform detection.
///
/// The package does not expose a platform-channel API on web, but declaring a
/// web plugin allows Flutter and Pub.dev to recognize web support correctly.
class ChordDiagramsWeb {
  /// Registers the web implementation.
  static void registerWith(Registrar registrar) {}
}
