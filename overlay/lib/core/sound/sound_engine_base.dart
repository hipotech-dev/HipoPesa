import 'chime.dart';

/// Plays chimes. The web build makes the sound in the browser; everywhere else
/// (including tests) nothing is played.
abstract class SoundEngine {
  void play(Chime chime);
  void dispose() {}
}
