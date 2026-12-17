// ignore_for_file: invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member
import 'package:chord_diagrams/chord_diagrams.dart';
import 'package:chord_diagrams/src/chord_audio_player.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('button resets without an audio device', (tester) async {
    await ChordDiagrams.ensureInitialized();
    await tester.pumpWidget(const Center(
      child: ChordDiagram(chord: 'E', width: 200, showPlayButton: true),
    ));
    Finder button(String label) => find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == label);

    for (var tap = 0; tap < 2; tap++) {
      final errors = <Object>[];
      final clock = Stopwatch()..start();
      final subscription =
          ChordAudioPlayer.player.eventStream.listen((_) {}, onError: (Object e) {
        debugPrint('ERROR after ${clock.elapsedMilliseconds} ms');
        errors.add(e);
      });
      await tester.tap(button('Play E'));
      await tester.pump();
      expect(button('Stop E'), findsOneWidget);
      while (ChordAudioPlayer.playback.value != null &&
          clock.elapsed < const Duration(seconds: 10)) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await tester.pump();
      debugPrint('RESET after ${clock.elapsedMilliseconds} ms, $errors');
      expect(errors, isNotEmpty);
      expect(button('Play E'), findsOneWidget);
      expect(clock.elapsed, lessThan(const Duration(seconds: 3)));
      await subscription.cancel();
    }
  });
}
