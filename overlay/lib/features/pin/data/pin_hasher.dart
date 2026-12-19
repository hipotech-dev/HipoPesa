import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// Turns a PIN into the verifier that is stored in Firestore.
abstract class PinHasher {
  int get iterations;
  String newSalt();
  Future<String> hash(String pin, String saltB64, int iterations);
}

/// PBKDF2-HMAC-SHA256. In browsers the `cryptography` package uses the Web Crypto API.
///
/// Honest limit: a four-digit PIN has 10,000 possibilities, so this cannot protect
/// the PIN from someone who can read the verifier itself (for example a Firebase
/// console admin). What protects the PIN against everyone else is that the security
/// rules allow only a few guesses, with growing cooldowns.
class Pbkdf2PinHasher implements PinHasher {
  const Pbkdf2PinHasher({this.iterations = 200000});

  @override
  final int iterations;

  @override
  String newSalt() {
    final random = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => random.nextInt(256)));
  }

  @override
  Future<String> hash(String pin, String saltB64, int iterations) async {
    final algorithm = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: 256);
    final key = await algorithm.deriveKeyFromPassword(password: pin, nonce: base64Decode(saltB64));
    return base64Encode(await key.extractBytes());
  }
}
