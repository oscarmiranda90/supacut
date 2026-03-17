import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/models/notification_model.dart';

final notificationProvider =
    NotifierProvider<NotificationNotifier, List<AppNotification>>(
      NotificationNotifier.new,
    );

final unreadCountProvider = Provider<int>((ref) {
  return ref.watch(notificationProvider).where((n) => !n.isRead).length;
});

class NotificationNotifier extends Notifier<List<AppNotification>> {
  static const _key = 'notifications';

  @override
  List<AppNotification> build() {
    _load();
    return [];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    final loaded = raw
        .map((s) {
          try {
            return AppNotification.fromJson(
              jsonDecode(s) as Map<String, dynamic>,
            );
          } catch (_) {
            return null;
          }
        })
        .whereType<AppNotification>()
        .toList();
    state = loaded;
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _key,
      state.map((n) => jsonEncode(n.toJson())).toList(),
    );
  }

  void addNotification(
    String message, {
    String? projectId,
    NotificationType type = NotificationType.success,
  }) {
    final n = AppNotification(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      message: message,
      projectId: projectId,
      type: type,
      timestamp: DateTime.now(),
    );
    state = [n, ...state];
    _save();
  }

  void markRead(String id) {
    state = [
      for (final n in state)
        if (n.id == id) n.copyWith(isRead: true) else n,
    ];
    _save();
  }

  void markAllRead() {
    state = [for (final n in state) n.copyWith(isRead: true)];
    _save();
  }
}
