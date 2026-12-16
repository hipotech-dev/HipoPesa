import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';

/// True only when Firebase was initialised successfully.
final firebaseReadyProvider = Provider<bool>((ref) => false);

/// Initialises Firebase from --dart-define values. Returns false (and the app
/// still runs) when configuration is missing or initialisation fails.
Future<bool> initializeFirebase() async {
  if (!Env.hasFirebaseConfig) return false;
  try {
    await Firebase.initializeApp(options: Env.firebaseOptions);
    if (Env.useEmulators) {
      await FirebaseAuth.instance.useAuthEmulator('localhost', 9099);
      FirebaseFirestore.instance.useFirestoreEmulator('localhost', 8080);
    }
    return true;
  } catch (e) {
    // Never log user or financial data here; only the failure reason.
    debugPrint('Firebase initialisation failed: $e');
    return false;
  }
}
