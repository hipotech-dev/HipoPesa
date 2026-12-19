import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/firebase_bootstrap.dart';
import '../finance/application/finance_providers.dart';
import 'alert_rules.dart';
import 'app_notification.dart';

CollectionReference<Map<String, dynamic>> notificationCollection(String uid) =>
    FirebaseFirestore.instance.collection('users').doc(uid).collection('notifications');

DateTime? _time(Object? value) => value is Timestamp ? value.toDate() : null;

/// Every saved alert, newest first, including dismissed ones (they are needed
/// to know what was already created).
final notificationsProvider = StreamProvider<List<AppNotification>>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null || !ref.watch(firebaseReadyProvider)) return Stream.value(const <AppNotification>[]);
  return notificationCollection(uid).snapshots().map((snapshot) {
    final list = [
      for (final doc in snapshot.docs)
        ?AppNotification.tryParse(doc.id, doc.data(), _time(doc.data()['createdAt'])),
    ];
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  });
});

/// What the bell shows. Zero while loading or signed out.
final unreadNotificationsProvider = Provider<int>((ref) {
  final all = ref.watch(notificationsProvider).value;
  return all == null ? 0 : unreadCount(all);
});

class NotificationWriter {
  const NotificationWriter(this.uid);
  final String uid;

  /// Saves new alerts in one batch. The id is fixed by what the alert is about;
  /// if another device saved it first the write is refused by the rules and the
  /// error is ignored by the caller.
  Future<void> create(Iterable<AlertCandidate> candidates) async {
    final batch = FirebaseFirestore.instance.batch();
    var count = 0;
    for (final c in candidates) {
      batch.set(notificationCollection(uid).doc(c.id), {
        'type': c.type.name,
        'data': c.data,
        'read': false,
        'dismissed': false,
        'createdAt': Timestamp.now(),
      });
      count++;
    }
    if (count > 0) await batch.commit();
  }

  Future<void> markRead(String id) => notificationCollection(uid).doc(id).update({'read': true});

  Future<void> markAllRead(Iterable<AppNotification> items) async {
    final batch = FirebaseFirestore.instance.batch();
    var count = 0;
    for (final n in items) {
      if (n.read) continue;
      batch.update(notificationCollection(uid).doc(n.id), {'read': true});
      count++;
    }
    if (count > 0) await batch.commit();
  }

  Future<void> dismiss(String id) => notificationCollection(uid).doc(id).update({'dismissed': true, 'read': true});

  Future<void> dismissAll(Iterable<AppNotification> items) async {
    final batch = FirebaseFirestore.instance.batch();
    var count = 0;
    for (final n in items) {
      if (n.dismissed) continue;
      batch.update(notificationCollection(uid).doc(n.id), {'dismissed': true, 'read': true});
      count++;
    }
    if (count > 0) await batch.commit();
  }
}

final notificationWriterProvider = Provider<NotificationWriter?>((ref) {
  final uid = ref.watch(currentUidProvider);
  if (uid == null || !ref.watch(firebaseReadyProvider)) return null;
  return NotificationWriter(uid);
});
