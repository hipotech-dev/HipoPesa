import 'alert_rules.dart';

/// A saved alert, as shown in the notification list.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.createdAt,
    required this.data,
    this.read = false,
    this.dismissed = false,
  });

  final String id;
  final AlertType type;
  final DateTime createdAt;
  final Map<String, Object?> data;
  final bool read;

  /// Hidden from the list. Kept (not deleted) so the same alert is not created again.
  final bool dismissed;

  String? text(String key) => data[key] is String ? data[key] as String : null;
  int? number(String key) => data[key] is int ? data[key] as int : null;

  /// Null when the stored document is malformed or of an unknown type, so one
  /// bad record cannot hide the rest.
  static AppNotification? tryParse(String id, Map<String, dynamic> map, DateTime? createdAt) {
    final rawType = map['type'];
    if (createdAt == null || rawType is! String) return null;
    AlertType? type;
    for (final t in AlertType.values) {
      if (t.name == rawType) type = t;
    }
    if (type == null) return null;
    final rawData = map['data'];
    return AppNotification(
      id: id,
      type: type,
      createdAt: createdAt,
      data: rawData is Map ? {for (final e in rawData.entries) '${e.key}': e.value} : const {},
      read: map['read'] == true,
      dismissed: map['dismissed'] == true,
    );
  }
}

/// Alerts the user can still see, newest first.
List<AppNotification> visibleNotifications(Iterable<AppNotification> all) {
  final list = [for (final n in all) if (!n.dismissed) n];
  list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return list;
}

int unreadCount(Iterable<AppNotification> all) => all.where((n) => !n.dismissed && !n.read).length;

/// Candidates that are not saved yet. Anything already saved (even if read or
/// dismissed) is left alone, so an alert never comes back.
List<AlertCandidate> newCandidates(Iterable<AlertCandidate> candidates, Iterable<AppNotification> existing) {
  final known = {for (final n in existing) n.id};
  return [for (final c in candidates) if (!known.contains(c.id)) c];
}
