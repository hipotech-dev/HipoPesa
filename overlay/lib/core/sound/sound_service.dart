import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/settings_controller.dart';
import 'chime.dart';
import 'sound_engine_base.dart';
import 'sound_engine_stub.dart' if (dart.library.js_interop) 'sound_engine_web.dart';

export 'chime.dart';
export 'sound_engine_base.dart';

/// Whether sounds are on. A display-style preference kept with the other settings.
class SoundEnabledController extends Notifier<bool> {
  static const _key = 'settings.soundEnabled';

  @override
  bool build() => ref.watch(sharedPreferencesProvider).getBool(_key) ?? true;

  Future<void> set(bool enabled) async {
    state = enabled;
    await ref.read(sharedPreferencesProvider).setBool(_key, enabled);
  }
}

final soundEnabledProvider = NotifierProvider<SoundEnabledController, bool>(SoundEnabledController.new);

/// Tests replace this with a recording engine.
final soundEngineProvider = Provider<SoundEngine>((ref) {
  final engine = createEngine();
  ref.onDispose(engine.dispose);
  return engine;
});

/// The one place the app asks for a sound. Call these from anywhere with
/// `ref.read(appSoundsProvider)`. They do nothing when sounds are turned off.
class AppSounds {
  AppSounds(this._ref);
  final Ref _ref;

  void _play(Chime chime) {
    if (!_ref.read(soundEnabledProvider)) return;
    _ref.read(soundEngineProvider).play(chime);
  }

  /// The PIN was accepted or created.
  void coin() => _play(Chime.coin);

  /// The eye button was pressed. [hidden] is the new state.
  void balanceToggled({required bool hidden}) => _play(hidden ? Chime.balanceHidden : Chime.balanceShown);

  /// A card was brought to the front. Every card has its own pitch.
  void card(int index) => _play(Chime.card(index));
}

final appSoundsProvider = Provider<AppSounds>((ref) => AppSounds(ref));
