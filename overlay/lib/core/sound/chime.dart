/// One note of a chime. Pure data, so it can be tested without any audio.
class ChimeNote {
  const ChimeNote(this.hz, {this.at = 0, this.length = 0.3, this.level = 0.14, this.metallic = false});

  /// Pitch in hertz.
  final double hz;

  /// Seconds after the chime starts.
  final double at;

  /// How long the note rings, in seconds.
  final double length;

  /// Loudness from 0 to 1. Kept low: these are small confirmations, not alarms.
  final double level;

  /// Rings like struck metal (a coin) instead of a soft bell.
  final bool metallic;
}

/// A short sound made of a few notes. All of the app's sounds are defined here.
class Chime {
  const Chime(this.notes);
  final List<ChimeNote> notes;

  /// Coins: three quick metallic clinks climbing in pitch, the last one ringing out.
  /// Played when a PIN is accepted or created.
  static const coin = Chime([
    ChimeNote(1760.00, length: 0.09, level: 0.12, metallic: true),
    ChimeNote(2349.32, at: 0.065, length: 0.12, level: 0.12, metallic: true),
    ChimeNote(3135.96, at: 0.13, length: 0.8, level: 0.11, metallic: true),
  ]);

  /// Balances shown: two notes going up.
  static const balanceShown = Chime([
    ChimeNote(1174.66, length: 0.12),
    ChimeNote(1567.98, at: 0.08, length: 0.35, level: 0.11),
  ]);

  /// Balances hidden: the same two notes going down.
  static const balanceHidden = Chime([
    ChimeNote(1567.98, length: 0.12),
    ChimeNote(1174.66, at: 0.08, length: 0.35, level: 0.11),
  ]);

  /// Each account card has its own pitch (C, D, E, G, A), so cards sound different
  /// from one another and the same card always sounds the same.
  static const _cardPitches = <double>[1046.50, 1174.66, 1318.51, 1567.98, 1760.00];

  static double cardPitch(int index) => _cardPitches[index % _cardPitches.length];

  static Chime card(int index) => Chime([ChimeNote(cardPitch(index), length: 0.42, level: 0.12)]);
}
