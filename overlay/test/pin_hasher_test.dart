import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/features/pin/data/pin_hasher.dart';

void main() {
  const hasher = Pbkdf2PinHasher(iterations: 1000);

  test('salts are 16 random bytes in base64 (24 characters) and unique', () {
    final a = hasher.newSalt();
    final b = hasher.newSalt();
    expect(a.length, 24);
    expect(a, isNot(b));
  });

  test('verifier is 44 characters, deterministic, and depends on PIN and salt', () async {
    final salt = hasher.newSalt();
    final one = await hasher.hash('0482', salt, 1000);
    expect(one.length, 44);
    expect(await hasher.hash('0482', salt, 1000), one);
    expect(await hasher.hash('0483', salt, 1000), isNot(one));
    expect(await hasher.hash('0482', hasher.newSalt(), 1000), isNot(one));
  });
}
