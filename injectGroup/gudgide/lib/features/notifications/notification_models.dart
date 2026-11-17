import 'package:cloud_firestore/cloud_firestore.dart';

/// One durable in-app notification inbox row.
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.createdAt,
    this.readAt,
    this.deepLink,
    this.sourceId,
    this.schemaVersion = 1,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final DateTime? createdAt;
  final DateTime? readAt;
  final String? deepLink;
  final String? sourceId;
  final int schemaVersion;

  bool get isUnread => readAt == null;

  factory AppNotification.fromFirestore(
    String id,
    Map<String, dynamic> data,
  ) {
    return AppNotification(
      id: id,
      type: '${data['type'] ?? ''}',
      title: '${data['title'] ?? ''}',
      body: '${data['body'] ?? ''}',
      createdAt: _parseTs(data['createdAt']),
      readAt: _parseTs(data['readAt']),
      deepLink: data['deepLink'] == null ? null : '${data['deepLink']}',
      sourceId: data['sourceId'] == null ? null : '${data['sourceId']}',
      schemaVersion: (data['schemaVersion'] as num?)?.toInt() ?? 1,
    );
  }

  static DateTime? _parseTs(Object? value) {
    if (value is Timestamp) return value.toDate().toUtc();
    if (value is DateTime) return value.toUtc();
    if (value is String) {
      return DateTime.tryParse(value)?.toUtc();
    }
    return null;
  }
}

/// Aggregate unread counter for the Profile bell badge.
class NotificationMeta {
  const NotificationMeta({this.unreadCount = 0});

  final int unreadCount;

  factory NotificationMeta.fromFirestore(Map<String, dynamic>? data) {
    if (data == null) return const NotificationMeta();
    final raw = data['unreadCount'];
    final count = raw is num ? raw.toInt() : int.tryParse('$raw') ?? 0;
    return NotificationMeta(unreadCount: count < 0 ? 0 : count);
  }
}
