import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/project_provider.dart';
import '../../data/models/project_model.dart';
import '../widgets/glass_card.dart';
import '../widgets/gradient_button.dart';
import 'create_project_dialog.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openCreateDialog(context, ref),
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        tooltip: 'New Project',
        child: const Icon(Icons.add_rounded, size: 26),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Dashboard', style: AppTextStyles.h1),
                    const SizedBox(height: 4),
                    Text(
                      'All your projects in one place',
                      style: AppTextStyles.bodySecondary,
                    ),
                  ],
                ),
                const Spacer(),
                GradientButton(
                  label: 'New Project',
                  icon: Icons.add_rounded,
                  width: 160,
                  height: 42,
                  onPressed: () => _openCreateDialog(context, ref),
                ),
              ],
            ).animate().fadeIn(duration: 400.ms),

            const SizedBox(height: 32),

            if (projects.isEmpty)
              _EmptyState(onCreateTap: () => _openCreateDialog(context, ref))
            else
              _ProjectGrid(projects: projects),
          ],
        ),
      ),
    );
  }

  void _openCreateDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => CreateProjectDialog(
        onCreated: (project) {
          // Set as active and navigate to processing
          ref.read(activeProjectIdProvider.notifier).set(project.id);
          context.go('/app/project/${project.id}/processing');
        },
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onCreateTap});
  final VoidCallback onCreateTap;

  @override
  Widget build(BuildContext context) {
    return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: GlassCard(
              padding: const EdgeInsets.all(48),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.accentDim,
                      border: Border.all(color: AppColors.accent.withAlpha(80)),
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      size: 28,
                      color: AppColors.accentLight,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Create your first project',
                    style: AppTextStyles.h2,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pick a video, give it a name, and let SupaCut do the heavy lifting.',
                    style: AppTextStyles.bodySecondary,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 28),
                  GradientButton(
                    label: 'Create Project',
                    icon: Icons.add_rounded,
                    width: 200,
                    height: 48,
                    onPressed: onCreateTap,
                  ),
                ],
              ),
            ),
          ),
        )
        .animate()
        .fadeIn(delay: 200.ms, duration: 500.ms)
        .scale(begin: const Offset(0.96, 0.96), end: const Offset(1, 1));
  }
}

class _ProjectGrid extends StatelessWidget {
  const _ProjectGrid({required this.projects});
  final List<Project> projects;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        final columns = constraints.maxWidth > 900
            ? 3
            : constraints.maxWidth > 600
            ? 2
            : 1;
        final cards = projects.map((p) => _ProjectCard(project: p)).toList();

        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: [
            for (var i = 0; i < cards.length; i++)
              SizedBox(
                width: (constraints.maxWidth - (16 * (columns - 1))) / columns,
                child: cards[i]
                    .animate()
                    .fadeIn(delay: (i * 60).ms, duration: 400.ms)
                    .slideY(begin: 0.1, end: 0),
              ),
          ],
        );
      },
    );
  }
}

class _ProjectCard extends ConsumerWidget {
  const _ProjectCard({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isActive = ref.watch(activeProjectIdProvider) == project.id;

    return GestureDetector(
      onTap: () {
        ref.read(activeProjectIdProvider.notifier).set(project.id);
        if (project.isProcessing) {
          context.go('/app/project/${project.id}/processing');
        } else {
          context.go('/app/project/${project.id}');
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isActive ? AppColors.accent : AppColors.border,
            width: isActive ? 1.5 : 1,
          ),
          boxShadow: isActive
              ? [BoxShadow(color: AppColors.accentGlow, blurRadius: 16)]
              : [],
        ),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Thumbnail placeholder
              Container(
                height: 100,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF1A1A2E), Color(0xFF16213E)],
                  ),
                ),
                child: Center(
                  child: Icon(
                    Icons.video_file_outlined,
                    size: 32,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(project.name, style: AppTextStyles.h3),
              if (project.description != null) ...[
                const SizedBox(height: 4),
                Text(
                  project.description!,
                  style: AppTextStyles.bodySecondary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 12),
              _StatusChip(status: project.status),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final ProjectStatus status;

  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (status) {
      ProjectStatus.cutListReady => (AppColors.success, 'Ready'),
      ProjectStatus.ready => (AppColors.accentLight, 'Transcribed'),
      ProjectStatus.error => (AppColors.error, 'Error'),
      ProjectStatus.extractingAudio ||
      ProjectStatus.transcribing ||
      ProjectStatus.generatingCutList => (AppColors.warning, 'Processing...'),
      _ => (AppColors.textMuted, 'Idle'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withAlpha(80)),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
