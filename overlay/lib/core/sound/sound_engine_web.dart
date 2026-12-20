import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'chime.dart';
import 'sound_engine_base.dart';

SoundEngine createEngine() => _WebSoundEngine();

/// Makes each note with the browser's Web Audio API, so no audio files are needed.
class _WebSoundEngine implements SoundEngine {
  _WebSoundEngine() {
    // Browsers only allow sound after the user has tapped or pressed a key.
    // Wake the audio system on the first one so later chimes are not blocked.
    final wake = ((web.Event _) {
      _context();
    }).toJS;
    web.document.addEventListener('pointerdown', wake);
    web.document.addEventListener('keydown', wake);
  }

  web.AudioContext? _ctx;
  bool _unavailable = false;

  web.AudioContext? _context() {
    if (_unavailable) return null;
    try {
      final ctx = _ctx ??= web.AudioContext();
      if (ctx.state == 'suspended') ctx.resume();
      return ctx;
    } catch (_) {
      _unavailable = true;
      return null;
    }
  }

  @override
  void play(Chime chime) {
    final ctx = _context();
    if (ctx == null) return;
    try {
      final start = ctx.currentTime + 0.02;
      for (final note in chime.notes) {
        final t = start + note.at;
        if (note.metallic) {
          // Struck metal: partials that are not whole multiples of the pitch (about 1, 2.76, 5.4, 8.93)
          // give the bright, clinking ring of a coin. Higher partials die away faster.
          const ratios = [1.0, 2.76, 5.4, 8.93];
          const weights = [1.0, 0.55, 0.3, 0.15];
          for (var i = 0; i < ratios.length; i++) {
            final hz = note.hz * ratios[i];
            if (hz > 14000) continue;
            _tone(ctx, 'sine', hz, t, note.length / (1 + i * 0.7), note.level * weights[i] * 0.6);
          }
        } else {
          // A soft bell: the main tone plus a quieter, shorter tone an octave above.
          _tone(ctx, 'sine', note.hz, t, note.length, note.level);
          _tone(ctx, 'triangle', note.hz * 2, t, note.length * 0.6, note.level * 0.3);
        }
      }
    } catch (_) {
      // Sound is a nicety. Never let it break the app.
    }
  }

  void _tone(web.AudioContext ctx, String wave, double hz, double t, double length, double level) {
    final osc = ctx.createOscillator();
    final gain = ctx.createGain();
    osc.type = wave;
    osc.frequency.value = hz;
    gain.gain.setValueAtTime(0.0001, t);
    gain.gain.linearRampToValueAtTime(level, t + 0.003);
    gain.gain.exponentialRampToValueAtTime(0.0001, t + length);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(t);
    osc.stop(t + length + 0.05);
  }

  @override
  void dispose() {
    try {
      _ctx?.close();
    } catch (_) {
      // Already closed, or never opened.
    }
    _ctx = null;
  }
}
