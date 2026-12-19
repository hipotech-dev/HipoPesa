import 'chime.dart';
import 'sound_engine_base.dart';

SoundEngine createEngine() => _SilentEngine();

class _SilentEngine implements SoundEngine {
  @override
  void play(Chime chime) {}

  @override
  void dispose() {}
}
