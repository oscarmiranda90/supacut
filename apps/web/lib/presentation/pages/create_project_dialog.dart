import 'dart:js_interop';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_text_styles.dart';
import '../providers/project_provider.dart';
import '../providers/ffmpeg_provider.dart';
import '../../data/models/project_model.dart';
import '../widgets/glass_card.dart';
import '../widgets/glow_input.dart';
import '../widgets/gradient_button.dart';

// JS interop — reuse the same file picker registered in index.html
@JS('_openFilePicker')
external void _jsOpenFilePicker(JSFunction callback);

@JS('_getFileName')
external JSString _getFileName(JSObject file);

class CreateProjectDialog extends ConsumerStatefulWidget {
  const CreateProjectDialog({super.key, required this.onCreated});
  final void Function(Project project) onCreated;

  @override
  ConsumerState<CreateProjectDialog> createState() =>
      _CreateProjectDialogState();
}

class _CreateProjectDialogState extends ConsumerState<CreateProjectDialog> {
  final _nameCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  JSObject? _jsVideoFile;
  String? _videoFileName;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _pickVideo() {
    _jsOpenFilePicker(
      ((JSObject jsFile) {
        final name = _getFileName(jsFile).toDart;
        setState(() {
          _jsVideoFile = jsFile;
          _videoFileName = name;
          // Pre-fill project name from filename (strip extension)
          if (_nameCtrl.text.isEmpty) {
            _nameCtrl.text = name.replaceAll(RegExp(r'\.[^.]+$'), '');
          }
        });
      }).toJS,
    );
  }

  Future<void> _create() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Project name is required');
      return;
    }
    if (_jsVideoFile == null) {
      setState(() => _error = 'Please select a video file');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Create the project entry in state
      final project = ref
          .read(projectsProvider.notifier)
          .createProject(
            name: name,
            description: _descCtrl.text.trim().isEmpty
                ? null
                : _descCtrl.text.trim(),
            videoFileName: _videoFileName!,
          );

      // Start audio extraction immediately (keeps going in background)
      await ref.read(ffmpegProvider.notifier).initialize();
      // Fire and forget — processing page will show progress
      ref.read(ffmpegProvider.notifier).extractAudioFromJsFile(_jsVideoFile!);

      if (mounted) {
        Navigator.of(context).pop();
        widget.onCreated(project);
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: GlassCard(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                children: [
                  Text('New Project', style: AppTextStyles.h2),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: AppColors.textMuted,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 32,
                      minHeight: 32,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Video picker
              _VideoPickerArea(fileName: _videoFileName, onPick: _pickVideo),
              const SizedBox(height: 20),

              // Project name
              GlowInput(
                controller: _nameCtrl,
                label: 'Project Name',
                hint: 'My Startup Pitch Video',
                onChanged: (_) => setState(() => _error = null),
              ),
              const SizedBox(height: 16),

              // Description (optional)
              GlowInput(
                controller: _descCtrl,
                label: 'Description (optional)',
                hint: 'What is this video about?',
                maxLines: 3,
              ),
              const SizedBox(height: 24),

              if (_error != null) ...[
                Text(
                  _error!,
                  style: AppTextStyles.caption.copyWith(color: AppColors.error),
                ),
                const SizedBox(height: 12),
              ],

              // Actions
              Row(
                children: [
                  Expanded(
                    child: GhostButton(
                      label: 'Cancel',
                      onPressed: () => Navigator.of(context).pop(),
                      height: 44,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GradientButton(
                      label: 'Create Project',
                      loading: _loading,
                      height: 44,
                      onPressed: _create,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoPickerArea extends StatefulWidget {
  const _VideoPickerArea({required this.fileName, required this.onPick});
  final String? fileName;
  final VoidCallback onPick;

  @override
  State<_VideoPickerArea> createState() => _VideoPickerAreaState();
}

class _VideoPickerAreaState extends State<_VideoPickerArea> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final picked = widget.fileName != null;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onPick,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 100,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: picked
                  ? AppColors.accent
                  : _hovered
                  ? AppColors.border
                  : AppColors.borderSubtle,
              style: BorderStyle.solid,
            ),
            color: picked
                ? AppColors.accentDim
                : _hovered
                ? AppColors.bgCardHover
                : AppColors.bgCard,
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  picked
                      ? Icons.check_circle_outline_rounded
                      : Icons.upload_file_rounded,
                  size: 24,
                  color: picked ? AppColors.accentLight : AppColors.textMuted,
                ),
                const SizedBox(height: 8),
                Text(
                  picked ? widget.fileName! : 'Click to pick a video file',
                  style: AppTextStyles.body.copyWith(
                    color: picked
                        ? AppColors.accentLight
                        : AppColors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                if (!picked)
                  Text('MP4, MOV, MKV, AVI', style: AppTextStyles.caption),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
