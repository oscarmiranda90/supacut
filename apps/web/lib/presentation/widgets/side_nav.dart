import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../data/models/project_model.dart';
import '../providers/project_provider.dart';
import '../pages/create_project_dialog.dart';

class SideNav extends ConsumerWidget {
  const SideNav({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final location = GoRouterState.of(context).uri.path;

    return Container(
      width: 220,
      decoration: const BoxDecoration(
        color: AppColors.bgCard,
        border: Border(right: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Logo
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 24),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: const LinearGradient(
                      colors: [AppColors.accent, AppColors.accentLight],
                    ),
                  ),
                  child: const Icon(
                    Icons.cut_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'SupaCut',
                  style: AppTextStyles.h3.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),

          const Divider(color: AppColors.border, height: 1),

          // ── New Project button ─────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 14, 10, 4),
            child: _NewProjectButton(),
          ),

          const SizedBox(height: 4),

          // Nav items
          _NavItem(
            icon: Icons.dashboard_outlined,
            label: 'Dashboard',
            route: '/app/dashboard',
            active:
                location.startsWith('/app/dashboard') ||
                location.startsWith('/app/project'),
          ),
          _NavItem(
            icon: Icons.video_library_outlined,
            label: 'Library',
            route: '/app/library',
            active: location == '/app/library',
          ),
          _NavItem(
            icon: Icons.credit_card_outlined,
            label: 'Billing',
            route: '/app/billing',
            active: location == '/app/billing',
          ),
          _NavItem(
            icon: Icons.settings_outlined,
            label: 'Settings',
            route: '/app/settings',
            active: location == '/app/settings',
          ),

          const Spacer(),

          // Bottom brand hint
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text('SupaCut v1.0', style: AppTextStyles.caption),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 300.ms);
  }
}

class _NavItem extends ConsumerWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.route,
    required this.active,
  });

  final IconData icon;
  final String label;
  final String route;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          color: active ? AppColors.accentDim : Colors.transparent,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => context.go(route),
            hoverColor: AppColors.bgCardHover,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 18,
                    color: active ? AppColors.accentLight : AppColors.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    label,
                    style: AppTextStyles.body.copyWith(
                      color: active
                          ? AppColors.accentLight
                          : AppColors.textSecondary,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                  if (active) ...[
                    const Spacer(),
                    Container(
                      width: 4,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.accentLight,
                        boxShadow: [
                          BoxShadow(color: AppColors.accentGlow, blurRadius: 6),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// New Project button — prominent accent CTA at the top of the sidebar
// ─────────────────────────────────────────────────────────────────────────────

class _NewProjectButton extends ConsumerStatefulWidget {
  @override
  ConsumerState<_NewProjectButton> createState() => _NewProjectButtonState();
}

class _NewProjectButtonState extends ConsumerState<_NewProjectButton> {
  bool _hovered = false;

  void _open() {
    showDialog(
      context: context,
      builder: (ctx) => CreateProjectDialog(
        onCreated: (Project project) {
          ref.read(activeProjectIdProvider.notifier).set(project.id);
          context.go('/app/project/${project.id}/processing');
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: _open,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            gradient: LinearGradient(
              colors: _hovered
                  ? [AppColors.accentLight, AppColors.accent]
                  : [AppColors.accent, const Color(0xFFC05520)],
            ),
            boxShadow: _hovered
                ? [BoxShadow(color: AppColors.accentGlow, blurRadius: 14)]
                : [
                    BoxShadow(
                      color: AppColors.accentGlow.withAlpha(100),
                      blurRadius: 6,
                    ),
                  ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.add_rounded, size: 18, color: Colors.white),
              const SizedBox(width: 7),
              Text(
                'New Project',
                style: AppTextStyles.body.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
