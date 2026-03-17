import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:animated_text_kit/animated_text_kit.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/project_provider.dart';
import '../providers/ffmpeg_provider.dart';
import '../providers/transcribe_provider.dart';
import '../providers/notification_provider.dart';
import '../../data/models/project_model.dart';

class ProcessingPage extends ConsumerStatefulWidget {
  const ProcessingPage({super.key, required this.projectId});
  final String projectId;

  @override
  ConsumerState<ProcessingPage> createState() => _ProcessingPageState();
}

class _ProcessingPageState extends ConsumerState<ProcessingPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ringController;

  @override
  void initState() {
    super.initState();
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat();
  }

  @override
  void dispose() {
    _ringController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final project = ref
        .watch(projectsProvider)
        .cast<Project?>()
        .firstWhere((p) => p?.id == widget.projectId, orElse: () => null);

    // Listen for ffmpeg done → kick off transcription
    ref.listen<FfmpegState>(ffmpegProvider, (prev, next) {
      if (prev?.status != FfmpegStatus.done &&
          next.status == FfmpegStatus.done) {
        ref
            .read(projectsProvider.notifier)
            .updateStatus(widget.projectId, ProjectStatus.transcribing);
        ref
            .read(transcribeProvider.notifier)
            .transcribe(next.fileName!, next.wavBytes!);
      }
      if (prev?.status != FfmpegStatus.extracting &&
          next.status == FfmpegStatus.extracting) {
        ref
            .read(projectsProvider.notifier)
            .updateStatus(widget.projectId, ProjectStatus.extractingAudio);
      }
    });

    // Listen for transcription done → update + navigate
    ref.listen<TranscribeState>(transcribeProvider, (prev, next) {
      if (prev?.status != TranscribeStatus.done &&
          next.status == TranscribeStatus.done) {
        ref
            .read(projectsProvider.notifier)
            .setTranscript(widget.projectId, next.transcript!);
        ref
            .read(notificationProvider.notifier)
            .addNotification(
              'Hey! Your video is ready to edit',
              projectId: widget.projectId,
            );
        if (mounted) context.go('/app/project/${widget.projectId}');
      }
      if (next.status == TranscribeStatus.error) {
        ref
            .read(projectsProvider.notifier)
            .setError(widget.projectId, next.error ?? 'Transcription failed');
      }
    });

    final status = project?.status ?? ProjectStatus.idle;
    final ffmpegState = ref.watch(ffmpegProvider);

    final statusText = switch (status) {
      ProjectStatus.extractingAudio =>
        'Extracting audio — ${(ffmpegState.progress * 100).toInt()}%',
      ProjectStatus.transcribing => 'Transcribing your video...',
      _ => 'Starting up...',
    };

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background gradient
          Container(
            decoration: const BoxDecoration(
              gradient: RadialGradient(
                center: Alignment.topRight,
                radius: 1.2,
                colors: [Color(0x44E8702A), Color(0x000F0E0D)],
              ),
            ),
          ),

          // Content
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Animated gradient ring
                    SizedBox(
                      width: 100,
                      height: 100,
                      child: AnimatedBuilder(
                        animation: _ringController,
                        builder: (ctx, child) {
                          return Transform.rotate(
                            angle: _ringController.value * 6.28,
                            child: child,
                          );
                        },
                        child: CustomPaint(painter: _GradientRingPainter()),
                      ),
                    ).animate().fadeIn(duration: 500.ms),

                    const SizedBox(height: 40),

                    // Animated cycling words
                    DefaultTextStyle(
                      style: AppTextStyles.h2.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                      textAlign: TextAlign.center,
                      child: AnimatedTextKit(
                        repeatForever: true,
                        animatedTexts: [
                          FadeAnimatedText(
                            'Listening to your video...',
                            duration: const Duration(seconds: 3),
                          ),
                          FadeAnimatedText(
                            'Mapping every word...',
                            duration: const Duration(seconds: 3),
                          ),
                          FadeAnimatedText(
                            'Building your timeline...',
                            duration: const Duration(seconds: 3),
                          ),
                          FadeAnimatedText(
                            'Polishing the details...',
                            duration: const Duration(seconds: 3),
                          ),
                          FadeAnimatedText(
                            'Almost there...',
                            duration: const Duration(seconds: 3),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(delay: 200.ms, duration: 600.ms),

                    const SizedBox(height: 16),

                    // Live status
                    Text(
                          statusText,
                          style: AppTextStyles.bodySecondary,
                          textAlign: TextAlign.center,
                        )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .fadeIn(duration: 600.ms),

                    const SizedBox(height: 8),

                    Text(
                      'Processing continues if you navigate away',
                      style: AppTextStyles.caption,
                      textAlign: TextAlign.center,
                    ).animate().fadeIn(delay: 600.ms, duration: 500.ms),

                    const SizedBox(height: 40),

                    // Progress bar
                    _ProgressBar(
                      status: status,
                      progress: ffmpegState.progress,
                    ).animate().fadeIn(delay: 400.ms, duration: 400.ms),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.status, required this.progress});
  final ProjectStatus status;
  final double progress;

  @override
  Widget build(BuildContext context) {
    // extracting: 0–50%, transcribing: 50–100%
    final displayProgress = status == ProjectStatus.extractingAudio
        ? progress * 0.5
        : status == ProjectStatus.transcribing
        ? 0.5
        : 0.0;

    return Column(
      children: [
        Stack(
          children: [
            Container(
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            FractionallySizedBox(
              widthFactor: displayProgress.clamp(0.05, 1.0),
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  gradient: const LinearGradient(
                    colors: [AppColors.accent, AppColors.accentLight],
                  ),
                  boxShadow: [
                    BoxShadow(color: AppColors.accentGlow, blurRadius: 8),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GradientRingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final gradient = SweepGradient(
      colors: const [
        Colors.transparent,
        AppColors.accent,
        AppColors.accentLight,
      ],
      stops: const [0.0, 0.7, 1.0],
    );
    final paint = Paint()
      ..shader = gradient.createShader(rect)
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromLTWH(2, 2, size.width - 4, size.height - 4),
      -1.57,
      5.5,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
