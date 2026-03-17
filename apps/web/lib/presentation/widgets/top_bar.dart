import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/project_provider.dart';
import '../providers/notification_provider.dart';
import '../../data/models/notification_model.dart';

// Controls notification panel visibility
final _notificationPanelOpen = NotifierProvider<_PanelNotifier, bool>(
  _PanelNotifier.new,
);

class _PanelNotifier extends Notifier<bool> {
  @override
  bool build() => false;
  // ignore: avoid_setters_without_getters
  set value(bool v) => state = v;
}

class TopBar extends ConsumerWidget {
  const TopBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider);
    final activeId = ref.watch(activeProjectIdProvider);
    final activeProject = ref.watch(activeProjectProvider);
    final unread = ref.watch(unreadCountProvider);

    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: AppColors.bgCard,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          // ── Project picker ────────────────────────────────────────
          if (projects.isEmpty)
            Text('No projects yet', style: AppTextStyles.bodySecondary)
          else
            _ProjectPicker(
              projects: projects,
              activeId: activeId,
              activeLabel: activeProject?.name ?? 'Select project',
              onSelect: (id) {
                ref.read(activeProjectIdProvider.notifier).set(id);
                context.go('/app/project/$id');
              },
            ),

          const Spacer(),

          // ── Messages button ───────────────────────────────────────
          _TopBarIconButton(
            icon: Icons.chat_bubble_outline_rounded,
            tooltip: 'Messages (coming soon)',
            onPressed: () {},
          ),
          const SizedBox(width: 8),

          // ── Notifications bell ────────────────────────────────────
          Stack(
            clipBehavior: Clip.none,
            children: [
              _TopBarIconButton(
                icon: Icons.notifications_outlined,
                tooltip: 'Notifications',
                onPressed: () {
                  final open = ref.read(_notificationPanelOpen);
                  ref.read(_notificationPanelOpen.notifier).value = !open;
                  if (!open) {
                    ref.read(notificationProvider.notifier).markAllRead();
                  }
                },
              ),
              if (unread > 0)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: [
                        BoxShadow(color: AppColors.accentGlow, blurRadius: 6),
                      ],
                    ),
                    constraints: const BoxConstraints(
                      minWidth: 16,
                      minHeight: 16,
                    ),
                    child: Text(
                      '$unread',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ).animate().scale(),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TopBarIconButton extends StatefulWidget {
  const _TopBarIconButton({
    required this.icon,
    required this.onPressed,
    this.tooltip,
  });
  final IconData icon;
  final VoidCallback onPressed;
  final String? tooltip;

  @override
  State<_TopBarIconButton> createState() => _TopBarIconButtonState();
}

class _TopBarIconButtonState extends State<_TopBarIconButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: widget.tooltip ?? '',
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: _hovered ? AppColors.bgCardHover : Colors.transparent,
              border: Border.all(
                color: _hovered ? AppColors.border : Colors.transparent,
              ),
            ),
            child: Icon(widget.icon, size: 18, color: AppColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _ProjectPicker extends StatelessWidget {
  const _ProjectPicker({
    required this.projects,
    required this.activeId,
    required this.activeLabel,
    required this.onSelect,
  });

  final List projects;
  final String? activeId;
  final String activeLabel;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Switch project',
      color: AppColors.bgCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      offset: const Offset(0, 40),
      onSelected: onSelect,
      itemBuilder: (ctx) => [
        for (final p in projects)
          PopupMenuItem<String>(
            value: p.id,
            child: Row(
              children: [
                Icon(
                  Icons.folder_outlined,
                  size: 15,
                  color: p.id == activeId
                      ? AppColors.accentLight
                      : AppColors.textMuted,
                ),
                const SizedBox(width: 8),
                Text(
                  p.name,
                  style: AppTextStyles.body.copyWith(
                    color: p.id == activeId
                        ? AppColors.accentLight
                        : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.border),
          color: AppColors.surface,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.folder_outlined,
              size: 15,
              color: AppColors.textMuted,
            ),
            const SizedBox(width: 8),
            Text(
              activeLabel,
              style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w500),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.expand_more_rounded,
              size: 15,
              color: AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// Notification slide-in panel — overlaid by the AppShell
class NotificationPanel extends ConsumerWidget {
  const NotificationPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(_notificationPanelOpen);
    final notifications = ref.watch(notificationProvider);

    return AnimatedSlide(
      offset: open ? Offset.zero : const Offset(1.1, 0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: open ? 1 : 0,
        duration: const Duration(milliseconds: 220),
        child: Container(
          width: 340,
          constraints: const BoxConstraints(maxHeight: 480),
          decoration: BoxDecoration(
            color: AppColors.bgCard,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                color: Color(0x44000000),
                blurRadius: 32,
                offset: Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    Text('Notifications', style: AppTextStyles.h3),
                    const Spacer(),
                    if (notifications.isNotEmpty)
                      GestureDetector(
                        onTap: () => ref
                            .read(notificationProvider.notifier)
                            .markAllRead(),
                        child: Text(
                          'Mark all read',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.accentLight,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(color: AppColors.border, height: 1),
              if (notifications.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'No notifications yet',
                    style: AppTextStyles.bodySecondary,
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: notifications.length,
                    separatorBuilder: (_, i) =>
                        const Divider(color: AppColors.borderSubtle, height: 1),
                    itemBuilder: (ctx, i) {
                      final n = notifications[i];
                      return _NotificationTile(
                        notification: n,
                        onTap: () {
                          ref
                              .read(notificationProvider.notifier)
                              .markRead(n.id);
                          ref.read(_notificationPanelOpen.notifier).value =
                              false;
                          if (n.projectId != null) {
                            context.go('/app/project/${n.projectId}');
                          }
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});
  final AppNotification notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = switch (notification.type) {
      NotificationType.success => AppColors.success,
      NotificationType.warning => AppColors.warning,
      NotificationType.error => AppColors.error,
      _ => AppColors.accentLight,
    };
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(top: 5),
              decoration: BoxDecoration(
                color: notification.isRead ? Colors.transparent : color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: notification.isRead ? AppColors.border : color,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.message,
                    style: AppTextStyles.body.copyWith(
                      color: notification.isRead
                          ? AppColors.textSecondary
                          : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _timeAgo(notification.timestamp),
                    style: AppTextStyles.caption,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}
