import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/project_provider.dart';
import '../providers/cut_list_provider.dart';
import '../providers/notification_provider.dart';
import '../../data/models/project_model.dart';
import '../widgets/glass_card.dart';
import '../widgets/glow_input.dart';
import '../widgets/gradient_button.dart';

class ProjectDetailPage extends ConsumerStatefulWidget {
  const ProjectDetailPage({super.key, required this.projectId});
  final String projectId;

  @override
  ConsumerState<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends ConsumerState<ProjectDetailPage> {
  final _promptCtrl = TextEditingController();
  bool _hasSubmitted = false; // used to prevent double-submission

  @override
  void dispose() {
    _promptCtrl.dispose();
    super.dispose();
  }

  Project? _project() {
    try {
      return ref
          .read(projectsProvider)
          .firstWhere((p) => p.id == widget.projectId);
    } catch (_) {
      return null;
    }
  }

  void _generateCutList() {
    final prompt = _promptCtrl.text.trim();
    final project = _project();
    if (project == null || project.transcriptData == null) return;
    if (prompt.isEmpty) return;

    setState(() => _hasSubmitted = true);
    ref
        .read(projectsProvider.notifier)
        .updateStatus(widget.projectId, ProjectStatus.generatingCutList);

    ref
        .read(cutListProvider.notifier)
        .generate(project.transcriptData!, userIntent: prompt);
  }

  @override
  Widget build(BuildContext context) {
    final project = ref
        .watch(projectsProvider)
        .cast<Project?>()
        .firstWhere((p) => p?.id == widget.projectId, orElse: () => null);

    // Listen for cut list completion
    ref.listen<CutListState>(cutListProvider, (prev, next) {
      if (prev?.status != CutListStatus.done &&
          next.status == CutListStatus.done) {
        ref
            .read(projectsProvider.notifier)
            .setCutList(widget.projectId, next.cutList!);
        ref
            .read(notificationProvider.notifier)
            .addNotification(
              'Your cut list is ready — time to review!',
              projectId: widget.projectId,
            );
        setState(() {});
      }
      if (next.status == CutListStatus.error) {
        ref
            .read(projectsProvider.notifier)
            .setError(
              widget.projectId,
              next.error ?? 'Failed to generate cut list',
            );
        setState(() => _hasSubmitted = false);
      }
    });

    if (project == null) {
      return const Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(child: CircularProgressIndicator()),
      );
    }

    // If still processing (transcribing), redirect to processing page
    if (project.isProcessing &&
        project.status != ProjectStatus.generatingCutList) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go('/app/project/${widget.projectId}/processing');
      });
      return const SizedBox.shrink();
    }

    final cutListState = ref.watch(cutListProvider);
    final isGenerating = cutListState.status == CutListStatus.loading;
    final cutListReady = project.status == ProjectStatus.cutListReady;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Project header card ────────────────────────────────
            GlassCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Thumbnail
                  Container(
                    width: 160,
                    height: 100,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF1A1A2E), Color(0xFF16213E)],
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.video_file_outlined,
                        size: 32,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(project.name, style: AppTextStyles.h2),
                        if (project.description != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            project.description!,
                            style: AppTextStyles.bodySecondary,
                          ),
                        ],
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            const Icon(
                              Icons.video_file_outlined,
                              size: 13,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              project.videoFileName,
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ).animate().fadeIn(duration: 400.ms),

            const SizedBox(height: 28),

            // ── Cut list ready state ───────────────────────────────
            if (cutListReady) ...[
              _CutListReadyCard(
                project: project,
                onReview: () =>
                    context.go('/app/project/${widget.projectId}/preview'),
                onRegenerate: () => setState(() {
                  _hasSubmitted = false;
                  ref.read(cutListProvider.notifier).reset();
                  ref
                      .read(projectsProvider.notifier)
                      .updateStatus(widget.projectId, ProjectStatus.ready);
                }),
              ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.08, end: 0),
              const SizedBox(height: 24),
            ],

            // ── Prompt card ────────────────────────────────────────
            if (!cutListReady) ...[
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: AppColors.accentDim,
                          ),
                          child: const Icon(
                            Icons.auto_awesome_rounded,
                            size: 16,
                            color: AppColors.accentLight,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'What should SupaCut keep?',
                          style: AppTextStyles.h3,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Describe your intent and the AI will select the best clips.',
                      style: AppTextStyles.bodySecondary,
                    ),
                    const SizedBox(height: 20),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: GlowInput(
                            controller: _promptCtrl,
                            hint:
                                "e.g. I'm making a video about my startup — highlight the best moments and cut the dead space",
                            maxLines: 3,
                            minLines: 3,
                            enabled: !isGenerating,
                            onSubmitted: (_) => _generateCutList(),
                          ),
                        ),
                        const SizedBox(width: 12),
                        _SendButton(
                          loading: isGenerating || _hasSubmitted,
                          onPressed: _hasSubmitted ? () {} : _generateCutList,
                        ),
                      ],
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 150.ms, duration: 400.ms),
            ],

            // ── Pushback / editorial instruction ─────────────────
            if (isGenerating) ...[
              const SizedBox(height: 16),
              _GeneratingIndicator()
                  .animate()
                  .fadeIn(duration: 300.ms)
                  .slideY(begin: 0.1, end: 0),
            ],
          ],
        ),
      ),
    );
  }
}

class _SendButton extends StatefulWidget {
  const _SendButton({required this.loading, required this.onPressed});
  final bool loading;
  final VoidCallback onPressed;

  @override
  State<_SendButton> createState() => _SendButtonState();
}

class _SendButtonState extends State<_SendButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: 52,
        height: 52,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          gradient: const LinearGradient(
            colors: [AppColors.accent, AppColors.accentLight],
          ),
          boxShadow: _hovered && !widget.loading
              ? [BoxShadow(color: AppColors.accentGlow, blurRadius: 16)]
              : [],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: widget.loading ? null : widget.onPressed,
            child: Center(
              child: widget.loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.arrow_forward_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GeneratingIndicator extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.accentLight,
            ),
          ),
          const SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Analysing transcript with AI...',
                style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
              ),
              Text(
                'Picking the best timestamps based on your prompt',
                style: AppTextStyles.caption,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CutListReadyCard extends StatelessWidget {
  const _CutListReadyCard({
    required this.project,
    required this.onReview,
    required this.onRegenerate,
  });
  final Project project;
  final VoidCallback onReview;
  final VoidCallback onRegenerate;

  @override
  Widget build(BuildContext context) {
    final cutList = project.cutListData;
    final clips = (cutList?['clips'] as List?)?.length ?? 0;
    final duration = cutList?['actual_duration_seconds'] as num?;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: AppColors.success.withAlpha(30),
                ),
                child: const Icon(
                  Icons.check_circle_outline_rounded,
                  size: 16,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 12),
              Text('Cut list ready', style: AppTextStyles.h3),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _Stat(label: 'Clips', value: '$clips'),
              const SizedBox(width: 24),
              if (duration != null)
                _Stat(
                  label: 'Duration',
                  value:
                      '${(duration / 60).floor()}m ${(duration % 60).floor()}s',
                ),
            ],
          ),
          if (cutList?['pushback'] != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                color: AppColors.warning.withAlpha(20),
                border: Border.all(color: AppColors.warning.withAlpha(60)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber_rounded,
                    size: 14,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      cutList!['pushback'] as String,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.warning,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: GradientButton(
                  label: 'Review Clips →',
                  icon: Icons.play_circle_outline_rounded,
                  height: 44,
                  onPressed: onReview,
                ),
              ),
              const SizedBox(width: 12),
              GhostButton(
                label: 'Regenerate',
                icon: Icons.refresh_rounded,
                height: 44,
                width: 140,
                onPressed: onRegenerate,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: AppTextStyles.h2.copyWith(color: AppColors.accentLight),
        ),
        Text(label, style: AppTextStyles.caption),
      ],
    );
  }
}
