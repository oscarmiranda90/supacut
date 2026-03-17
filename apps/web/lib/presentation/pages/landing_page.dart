import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_text_styles.dart';
import '../widgets/gradient_button.dart';

class LandingPage extends StatefulWidget {
  const LandingPage({super.key});

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _gradientController;

  @override
  void initState() {
    super.initState();
    _gradientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _gradientController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ── Animated mesh gradient background ──────────────────────
          AnimatedBuilder(
            animation: _gradientController,
            builder: (context, _) {
              final t = _gradientController.value;
              return Container(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(-0.6 + t * 0.4, -0.8 + t * 0.6),
                    radius: 1.4,
                    colors: const [
                      Color(0x88E8702A),
                      Color(0x554A1E08),
                      Color(0x220F0E0D),
                      AppColors.bg,
                    ],
                    stops: const [0.0, 0.3, 0.6, 1.0],
                  ),
                ),
              );
            },
          ),

          // ── Second blob ─────────────────────────────────────────────
          AnimatedBuilder(
            animation: _gradientController,
            builder: (context, _) {
              final t = _gradientController.value;
              return Container(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0.8 - t * 0.5, 0.6 - t * 0.4),
                    radius: 1.0,
                    colors: const [
                      Color(0x44EFA060),
                      Color(0x22301208),
                      Colors.transparent,
                    ],
                    stops: const [0.0, 0.4, 1.0],
                  ),
                ),
              );
            },
          ),

          // ── Subtle dot grid overlay ───────────────────────────────
          Opacity(
            opacity: 0.04,
            child: CustomPaint(painter: _DotGridPainter()),
          ),

          // ── Main content ───────────────────────────────────────────
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Logo badge
                    Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppColors.accent.withAlpha(100),
                            ),
                            color: AppColors.accentDim,
                          ),
                          child: Text(
                            'AI-powered video editing',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.accentLight,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        )
                        .animate()
                        .fadeIn(delay: 100.ms, duration: 500.ms)
                        .slideY(begin: -0.2, end: 0),

                    const SizedBox(height: 24),

                    // Wordmark
                    Text(
                          'SupaCut',
                          style: AppTextStyles.displayLg.copyWith(
                            foreground: Paint()
                              ..shader =
                                  const LinearGradient(
                                    colors: [
                                      Color(0xFFF5EFE8),
                                      Color(0xFFEFA060),
                                      Color(0xFFE8702A),
                                    ],
                                  ).createShader(
                                    const Rect.fromLTWH(0, 0, 300, 80),
                                  ),
                          ),
                        )
                        .animate()
                        .fadeIn(delay: 200.ms, duration: 600.ms)
                        .slideY(begin: 0.2, end: 0),

                    const SizedBox(height: 16),

                    // Tagline
                    Text(
                      'AI-powered rough cuts. Instantly.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.h2.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w400,
                      ),
                    ).animate().fadeIn(delay: 350.ms, duration: 500.ms),

                    const SizedBox(height: 12),

                    Text(
                      'Drop in your raw footage. Tell SupaCut what to keep.\nGet a precise cut list — ready for DaVinci Resolve or Final Cut.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySecondary,
                    ).animate().fadeIn(delay: 450.ms, duration: 500.ms),

                    const SizedBox(height: 48),

                    // CTA buttons
                    Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            GradientButton(
                              label: 'Start Supacutting',
                              icon: Icons.cut_rounded,
                              width: 220,
                              height: 52,
                              onPressed: () => context.go('/app/dashboard'),
                            ),
                            const SizedBox(width: 16),
                            GhostButton(
                              label: 'About',
                              icon: Icons.info_outline_rounded,
                              width: 140,
                              height: 52,
                              onPressed: () => _showAbout(context),
                            ),
                          ],
                        )
                        .animate()
                        .fadeIn(delay: 550.ms, duration: 500.ms)
                        .slideY(begin: 0.3, end: 0),

                    const SizedBox(height: 64),

                    // Bottom hint
                    Text(
                      'No upload required • DaVinci Resolve + Final Cut export • Private by default',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.caption,
                    ).animate().fadeIn(delay: 700.ms, duration: 500.ms),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAbout(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: AppColors.bgCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: AppColors.border),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('About SupaCut', style: AppTextStyles.h1),
                const SizedBox(height: 16),
                Text(
                  'SupaCut is a private, AI-assisted rough cut editor.\n\n'
                  'Your video never leaves your machine — we extract small audio chunks locally using ffmpeg.wasm, transcribe with Whisper, then use AI to generate a precise cut list based on your intent.\n\n'
                  'Export as FCPXML for DaVinci Resolve or Final Cut Pro, or render directly in the browser.',
                  style: AppTextStyles.bodySecondary,
                ),
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: GhostButton(
                    label: 'Close',
                    onPressed: () => Navigator.of(ctx).pop(),
                    width: 100,
                    height: 40,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 28.0;
    final paint = Paint()
      ..color = const Color(0xFFE8702A)
      ..style = PaintingStyle.fill;
    for (double x = 0; x < size.width; x += spacing) {
      for (double y = 0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), 0.8, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
