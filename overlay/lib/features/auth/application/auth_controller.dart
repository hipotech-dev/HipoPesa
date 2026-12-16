import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/auth_repository.dart';
import '../domain/auth_models.dart';

final authControllerProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

/// Holds the current authentication state. The router and screens read this;
/// the repository is the only thing that talks to Firebase.
class AuthController extends Notifier<AuthState> {
  StreamSubscription<AuthUser?>? _subscription;

  @override
  AuthState build() {
    final repository = ref.watch(authRepositoryProvider);
    _subscription = repository.userChanges().listen(_onUser);
    ref.onDispose(() => _subscription?.cancel());
    return const AuthState.unknown();
  }

  void _onUser(AuthUser? user) {
    state = user == null ? const AuthState.signedOut() : AuthState.signedIn(user);
  }

  /// Re-reads the user from the server (e.g. after they verified their email).
  Future<void> reload() async {
    final user = await ref.read(authRepositoryProvider).reloadUser();
    _onUser(user);
  }

  Future<void> updateDisplayName(String name) async {
    await ref.read(authRepositoryProvider).updateDisplayName(name);
    await reload();
  }
}
