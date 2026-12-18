import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> _keys(String path) {
  final json = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return {for (final k in json.keys) if (!k.startsWith('@')) k};
}

void main() {
  test('English and Kiswahili define exactly the same strings', () {
    final en = _keys('lib/l10n/app_en.arb');
    final sw = _keys('lib/l10n/app_sw.arb');
    expect(en.difference(sw), isEmpty, reason: 'missing in Kiswahili');
    expect(sw.difference(en), isEmpty, reason: 'missing in English');
  });
}
