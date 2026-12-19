/// One note of a chime. Pure data, so it can be tested without any audio.
class ChimeNote {
  const ChimeNote(this.hz, {this.at = 0, this.length = 0.3, this.level = 0.14});

  /// Pitch in hertz.
  final double hz;

  /// Seconds after the chime starts.
  final double at;

  /// How long the note rings, in seconds.
  final double length;

  /// Loudness from 0 to 1. Kept low: these are small confirmations, not alarms.
  final double level;
}

/// A short sound made of a few notes. All of the app's sounds are defined here.
class Chime {
  const Chime(this.notes);
  final List<ChimeNote> notes;

  /// The coin: a quick B5 then a longer E6. Played when a PIN is accepted or created.
  static const coin = Chime([
    ChimeNote(987.77, length: 0.09),
    ChimeNote(1318.51, at: 0.075, length: 0.6),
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
