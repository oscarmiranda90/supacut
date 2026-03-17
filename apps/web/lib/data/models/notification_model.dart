import 'package:flutter/foundation.dart';

enum NotificationType { info, success, warning, error }

@immutable
class AppNotification {
  const AppNotification({
    required this.id,
    required this.message,
    required this.timestamp,
    this.projectId,
    this.type = NotificationType.info,
    this.isRead = false,
  });

  final String id;
  final String message;
  final String? projectId;
  final NotificationType type;
  final DateTime timestamp;
  final bool isRead;

  AppNotification copyWith({bool? isRead}) => AppNotification(
    id: id,
    message: message,
    projectId: projectId,
    type: type,
    timestamp: timestamp,
    isRead: isRead ?? this.isRead,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'message': message,
    'projectId': projectId,
    'type': type.name,
    'timestamp': timestamp.toIso8601String(),
    'isRead': isRead,
  };

  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'] as String,
        message: json['message'] as String,
        projectId: json['projectId'] as String?,
        type: NotificationType.values.firstWhere(
          (e) => e.name == json['type'],
          orElse: () => NotificationType.info,
        ),
        timestamp: DateTime.parse(json['timestamp'] as String),
        isRead: json['isRead'] as bool? ?? false,
      );
}
