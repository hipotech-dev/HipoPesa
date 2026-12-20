import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hipopesa/app.dart';
import 'package:hipopesa/core/sound/sound_service.dart';
import 'package:hipopesa/features/finance/domain/finance_models.dart';
import 'package:hipopesa/features/pin/application/pin_gate_controller.dart';
import 'package:hipopesa/features/pin/data/pin_backend.dart';
import 'package:hipopesa/features/pin/domain/pin_models.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_pin_backend.dart';
import 'support/in_memory_finance_repository.dart';
import 'support/test_app.dart';

/// Remembers what was asked to play instead of making any sound.
class RecordingEngine implements SoundEngine {
  final played = <Chime>[];

  @override
  void play(Chime chime) => played.add(chime);

  @override
  void dispose() {}
}

Account _acc(String id, int opening) => Account(
      id: id,
      name: 'Acc $id',
      type: AccountType.cash,
      currency: 'TZS',
      openingBalanceMinor: opening,
      createdAt: DateTime(2026, 1, 1),
    );

Future<void> _enterPin(WidgetTester tester, String digits) async {
  for (final d in digits.split('')) {
    await tester.tap(find.widgetWithText(FilledButton, d));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  group('chimes', () {
    test('the coin is three metallic clinks, each higher than the last', () {
      expect(Chime.coin.notes, hasLength(3));
      expect(Chime.coin.notes.every((n) => n.metallic), isTrue);
      expect(Chime.coin.notes[1].hz, greaterThan(Chime.coin.notes[0].hz));
      expect(Chime.coin.notes[2].hz, greaterThan(Chime.coin.notes[1].hz));
    });

    test('showing goes up and hiding goes down', () {
      expect(Chime.balanceShown.notes[1].hz, greaterThan(Chime.balanceShown.notes[0].hz));
      expect(Chime.balanceHidden.notes[1].hz, lessThan(Chime.balanceHidden.notes[0].hz));
    });

    test('every card has its own pitch, and the same card always sounds the same', () {
      final pitches = {for (var i = 0; i < 5; i++) Chime.cardPitch(i)};
      expect(pitches, hasLength(5));
      expect(Chime.cardPitch(5), Chime.cardPitch(0));
      expect(Chime.card(2).notes.single.hz, Chime.cardPitch(2));
    });
  });

  group('in the app', () {
    testApp('a correct PIN plays the coin chime, a wrong one does not', (tester) async {
      final sounds = RecordingEngine();
      await pumpApp(tester, overrides: [
        pinModeProvider.overrideWithValue(PinMode.required),
        pinBackendProvider.overrideWithValue(FakePinBackend(hasPin: true)),
        soundEngineProvider.overrideWithValue(sounds),
      ]);
      await _enterPin(tester, '9051');
      expect(sounds.played, isEmpty);
      await _enterPin(tester, '0482');
      expect(sounds.played, hasLength(1));
      expect(identical(sounds.played.single, Chime.coin), isTrue);
    });

    testApp('creating a PIN plays the coin chime once, when it is confirmed', (tester) async {
      final sounds = RecordingEngine();
      await pumpApp(tester, overrides: [
        pinModeProvider.overrideWithValue(PinMode.required),
        pinBackendProvider.overrideWithValue(FakePinBackend()),
        soundEngineProvider.overrideWithValue(sounds),
      ]);
      await _enterPin(tester, '0482');
      expect(sounds.played, isEmpty);
      await _enterPin(tester, '0482');
      expect(sounds.played, hasLength(1));
      expect(identical(sounds.played.single, Chime.coin), isTrue);
    });

    testApp('the eye button chimes up when showing and down when hiding', (tester) async {
      final sounds = RecordingEngine();
      await pumpApp(
        tester,
        finance: InMemoryFinanceRepository(accounts: [_acc('a1', 100000)]),
        overrides: [soundEngineProvider.overrideWithValue(sounds)],
      );
      await tapAndSettle(tester, find.byTooltip('Hide balance'));
      expect(sounds.played, hasLength(1));
      expect(identical(sounds.played.last, Chime.balanceHidden), isTrue);
      await tapAndSettle(tester, find.byTooltip('Show balance'));
      expect(sounds.played, hasLength(2));
      expect(identical(sounds.played.last, Chime.balanceShown), isTrue);
    });

    testApp('bringing a card to the front plays that card\'s own chime', (tester) async {
      final sounds = RecordingEngine();
      await pumpApp(
        tester,
        finance: InMemoryFinanceRepository(accounts: [_acc('a1', 100000), _acc('a2', 250000), _acc('a3', 70000)]),
        overrides: [soundEngineProvider.overrideWithValue(sounds)],
      );
      await tapAndSettle(tester, find.text('Acc a2'));
      expect(sounds.played, hasLength(1));
      expect(sounds.played.single.notes.single.hz, Chime.cardPitch(1));
    });

    testApp('turning sounds off silences everything', (tester) async {
      final sounds = RecordingEngine();
      await pumpApp(
        tester,
        finance: InMemoryFinanceRepository(accounts: [_acc('a1', 100000)]),
        overrides: [soundEngineProvider.overrideWithValue(sounds)],
      );
      final container = ProviderScope.containerOf(tester.element(find.byType(HipoPesaApp)));
      await container.read(soundEnabledProvider.notifier).set(false);
      await tapAndSettle(tester, find.byTooltip('Hide balance'));
      expect(sounds.played, isEmpty);
    });
  });
}
