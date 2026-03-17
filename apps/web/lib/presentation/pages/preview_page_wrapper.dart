import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/project_provider.dart';
import '../providers/ffmpeg_provider.dart';
import '../providers/cut_list_provider.dart';
import '../widgets/gradient_button.dart';
import 'preview_page.dart';

/// Bridges the GoRouter → existing PreviewPage.
/// Pulls video/cut-list data from Riverpod providers.
class PreviewPageWrapper extends ConsumerWidget {
  const PreviewPageWrapper({super.key, required this.projectId});
  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = ref
        .watch(projectsProvider)
        .cast()
        .firstWhere((p) => p.id == projectId, orElse: () => null);
    final ffmpegState = ref.watch(ffmpegProvider);
    final cutListState = ref.watch(cutListProvider);

    // Prefer the live provider state; fall back to persisted project data.
    final cutListData = cutListState.cutList ?? project?.cutListData;

    // Need video file + cut list
    if (project == null ||
        ffmpegState.jsVideoFile == null ||
        cutListData == null) {
      return Scaffold(
        backgroundColor: AppColors.bg,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Project data not loaded.',
                style: AppTextStyles.bodySecondary,
              ),
              const SizedBox(height: 16),
              GhostButton(
                label: '← Back to project',
                onPressed: () => context.go('/app/project/$projectId'),
                width: 180,
                height: 42,
              ),
            ],
          ),
        ),
      );
    }

    final cutList = cutListData;
    final rawClips =
        (cutList['cut_list'] as List?)
            ?.map((c) => Map<String, dynamic>.from(c as Map))
            .toList() ??
        [];
    final sourceDuration =
        (cutList['source_duration_seconds'] as num?)?.toDouble() ??
        (cutList['actual_duration_seconds'] as num?)?.toDouble() ??
        0.0;

    return PreviewPage(
      videoObjectUrl: ffmpegState.videoObjectUrl ?? '',
      fileName: project.videoFileName,
      sourceDurationSeconds: sourceDuration,
      clips: rawClips,
      jsVideoFile: ffmpegState.jsVideoFile!,
      editorialInstruction: cutList['editorialInstruction'] as String?,
    );
  }
}
