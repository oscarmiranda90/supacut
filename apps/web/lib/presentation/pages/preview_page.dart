import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:web/web.dart' as web;

import '../../../core/config/api_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../services/ffmpeg_service.dart';
import '../widgets/gradient_button.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Colour palette for timeline clips
// ─────────────────────────────────────────────────────────────────────────────

const List<Color> _kClipColors = [
  Color(0xFFE8702A),
  Color(0xFF3B82F6),
  Color(0xFF10B981),
  Color(0xFFF59E0B),
  Color(0xFFEF4444),
  Color(0xFF8B5CF6),
  Color(0xFF06B6D4),
  Color(0xFFEC4899),
];

// ─────────────────────────────────────────────────────────────────────────────
// PreviewPage
// ─────────────────────────────────────────────────────────────────────────────

class PreviewPage extends StatefulWidget {
  const PreviewPage({
    super.key,
    required this.videoObjectUrl,
    required this.fileName,
    required this.sourceDurationSeconds,
    required this.clips,
    required this.jsVideoFile,
    this.editorialInstruction,
  });

  final String videoObjectUrl;
  final String fileName;
  final double sourceDurationSeconds;
  final JSObject jsVideoFile;

  /// Each map has keys: clip_index, src_in (double), src_out (double),
  /// transcript_text, reason.
  final List<Map<String, dynamic>> clips;

  /// MiniMax editorial instruction, shown in AppBar chip.
  final String? editorialInstruction;

  @override
  State<PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<PreviewPage> {
  // HtmlElementView viewType — registered once globally.
  static const _kViewType = 'supacut-video-preview';
  static bool _registered = false;

  web.HTMLVideoElement? _videoEl;
  double _currentTime = 0;
  bool _isExporting = false;
  bool _isRendering = false;

  // Which clip indices are checked for export (starts as all selected).
  late Set<int> _selectedClips;

  // Event listener handles for cleanup.
  late final JSFunction _onTimeUpdate;
  late final JSFunction _onLoadedMetadata;

  @override
  void initState() {
    super.initState();
    _selectedClips = Set.from(List.generate(widget.clips.length, (i) => i));
    _registerViewFactory();
  }

  void _registerViewFactory() {
    if (_registered) return;
    _registered = true;

    ui_web.platformViewRegistry.registerViewFactory(_kViewType, (int viewId) {
      final video = web.HTMLVideoElement()
        ..id = 'supacut-preview-video'
        ..src = widget.videoObjectUrl
        ..controls = true
        ..preload = 'metadata'
        ..setAttribute('controlsList', 'nodownload');

      video.muted = false;
      video.style
        ..width = '100%'
        ..height = '100%'
        ..objectFit = 'contain'
        ..background = '#000';

      // Store reference to wire up callbacks after Flutter mounts the view.
      _videoEl = video;

      _onTimeUpdate = (web.Event _) {
        if (_videoEl != null && mounted) {
          setState(() => _currentTime = _videoEl!.currentTime);
        }
      }.toJS;

      _onLoadedMetadata = (web.Event _) {
        // Metadata loaded — native controls display the duration automatically.
        if (mounted) setState(() {});
      }.toJS;

      video.addEventListener('timeupdate', _onTimeUpdate);
      video.addEventListener('loadedmetadata', _onLoadedMetadata);

      return video;
    });
  }

  @override
  void dispose() {
    _videoEl?.removeEventListener('timeupdate', _onTimeUpdate);
    _videoEl?.removeEventListener('loadedmetadata', _onLoadedMetadata);
    _videoEl?.pause();
    super.dispose();
  }

  // ── Playback helpers ───────────────────────────────────────────────────────

  void _seekTo(double seconds) {
    final v = _videoEl;
    if (v == null) return;
    v.currentTime = seconds.clamp(0, v.duration);
  }

  void _playSegment(double start, double end) {
    final v = _videoEl;
    if (v == null) return;
    _seekTo(start);
    v.play();

    late final JSFunction stopHandler;
    stopHandler = (web.Event _) {
      if (v.currentTime >= end) {
        v.pause();
        v.removeEventListener('timeupdate', stopHandler);
      }
    }.toJS;
    v.addEventListener('timeupdate', stopHandler);
  }

  // ── Render ─────────────────────────────────────────────────────────────────

  Future<void> _renderVideo() async {
    final selectedList = widget.clips
        .asMap()
        .entries
        .where((e) => _selectedClips.contains(e.key))
        .map((e) => e.value)
        .toList();
    if (selectedList.isEmpty) return;

    final progressNotifier = ValueNotifier<double>(0.0);
    setState(() => _isRendering = true);

    // Show a non-dismissible progress dialog.
    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => PopScope(
          canPop: false,
          child: AlertDialog(
            backgroundColor: AppColors.bgCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.border),
            ),
            title: Text('Render…', style: AppTextStyles.h3),
            content: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${selectedList.length} clip${selectedList.length == 1 ? '' : 's'} · '
                    '${selectedList.fold<double>(0, (s, c) => s + ((c['src_out'] as num).toDouble() - (c['src_in'] as num).toDouble())).toStringAsFixed(1)}s',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 16),
                  ValueListenableBuilder<double>(
                    valueListenable: progressNotifier,
                    builder: (_, p, w) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LinearProgressIndicator(
                          value: p > 0 ? p : null,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        if (p > 0) ...[
                          const SizedBox(height: 6),
                          Text(
                            '${(p * 100).toStringAsFixed(0)}%',
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    try {
      final bytes = await FfmpegService.instance.renderVideo(
        widget.jsVideoFile,
        selectedList,
        onProgress: (p) => progressNotifier.value = p,
      );

      if (mounted) Navigator.of(context).pop(); // close dialog

      final outName = '${_baseName}_rendered.mp4';
      _downloadBytes(bytes, outName, 'video/mp4');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Downloaded: $outName'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.of(context).pop(); // close dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Render failed: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      progressNotifier.dispose();
      if (mounted) setState(() => _isRendering = false);
    }
  }

  // ── Export ─────────────────────────────────────────────────────────────────

  void _showExportModal() {
    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final selectedList = widget.clips
              .asMap()
              .entries
              .where((e) => _selectedClips.contains(e.key))
              .map((e) => e.value)
              .toList();
          final selDur = selectedList.fold<double>(
            0,
            (s, c) =>
                s +
                ((c['src_out'] as num).toDouble() -
                    (c['src_in'] as num).toDouble()),
          );

          return AlertDialog(
            backgroundColor: AppColors.bgCard,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: AppColors.border),
            ),
            title: Text('Export', style: AppTextStyles.h3),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${_selectedClips.length} of ${widget.clips.length} clips selected  ·  ${selDur.toStringAsFixed(1)}s',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 20),
                  GradientButton(
                    label: 'Export to DaVinci Resolve',
                    icon: Icons.video_file_outlined,
                    width: double.infinity,
                    onPressed: _selectedClips.isEmpty || _isExporting
                        ? null
                        : () {
                            Navigator.pop(ctx);
                            _exportDaVinci(selectedList);
                          },
                  ),
                  const SizedBox(height: 10),
                  GhostButton(
                    label: 'More coming soon…',
                    icon: Icons.more_horiz,
                    width: double.infinity,
                    onPressed: null,
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                ),
                child: const Text('Cancel'),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _exportDaVinci(List<Map<String, dynamic>> clips) async {
    setState(() => _isExporting = true);
    try {
      final response = await http.post(
        Uri.parse(ApiConfig.exportUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'clips': clips,
          'source_file': widget.fileName,
          'source_duration_seconds': widget.sourceDurationSeconds,
          'frame_rate': 25,
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        _downloadBytes(
          response.bodyBytes,
          '${_baseName}_supacut.fcpxml',
          'application/xml',
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export failed (${response.statusCode})'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Export error: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  String get _baseName => widget.fileName
      .replaceAll(RegExp(r'\.[^.]+$'), '')
      .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');

  void _downloadBytes(Uint8List bytes, String filename, String mimeType) {
    final blob = web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final url = web.URL.createObjectURL(blob);
    final a = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = filename;
    a.click();
    web.URL.revokeObjectURL(url);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final totalDur = widget.sourceDurationSeconds;
    final selectedDuration = widget.clips
        .asMap()
        .entries
        .where((e) => _selectedClips.contains(e.key))
        .fold<double>(
          0,
          (s, e) =>
              s +
              ((e.value['src_out'] as num).toDouble() -
                  (e.value['src_in'] as num).toDouble()),
        );

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.bgCard,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
        title: Text(
          widget.fileName,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.h3,
        ),
        actions: [
          if (widget.editorialInstruction?.isNotEmpty == true)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: AppColors.accentDim,
                    border: Border.all(color: AppColors.accent.withAlpha(80)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome,
                        size: 12,
                        color: AppColors.accentLight,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          widget.editorialInstruction!,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.accentLight,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          GradientButton(
            label: 'Render',
            icon: _isRendering ? null : Icons.movie_creation_outlined,
            loading: _isRendering,
            height: 36,
            width: 110,
            onPressed: (_isRendering || _selectedClips.isEmpty)
                ? null
                : _renderVideo,
          ),
          const SizedBox(width: 8),
          GradientButton(
            label: 'Export',
            icon: _isExporting ? null : Icons.ios_share,
            loading: _isExporting,
            height: 36,
            width: 110,
            onPressed: _isExporting ? null : _showExportModal,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Column(
        children: [
          // ── Video player — capped so the clip list always fits ────────────
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 340),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: HtmlElementView(viewType: _kViewType),
            ),
          ),

          // ── Timeline ─────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: LayoutBuilder(
              builder: (ctx, box) => SizedBox(
                height: 36,
                child: CustomPaint(
                  size: Size(box.maxWidth, 36),
                  painter: _TimelinePainter(
                    clips: widget.clips,
                    sourceDuration: totalDur,
                    currentTime: _currentTime,
                    colors: _kClipColors,
                    onSeek: _seekTo,
                    width: box.maxWidth,
                    selectedIndices: _selectedClips,
                  ),
                ),
              ),
            ),
          ),

          // ── Stats row ────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Text(
                  '${_selectedClips.length} of ${widget.clips.length} selected · ${selectedDuration.toStringAsFixed(1)}s',
                  style: AppTextStyles.caption,
                ),
                const Spacer(),
                Text(
                  'from ${totalDur.toStringAsFixed(1)}s source',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),

          Divider(height: 20, color: AppColors.border),

          // ── Clip list ────────────────────────────────────────────────────
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: widget.clips.length,
              itemBuilder: (ctx, i) {
                final c = widget.clips[i];
                final srcIn = (c['src_in'] as num).toDouble();
                final srcOut = (c['src_out'] as num).toDouble();
                final color = _kClipColors[i % _kClipColors.length];

                return _ClipTile(
                  index: i,
                  color: color,
                  srcIn: srcIn,
                  srcOut: srcOut,
                  transcriptText: c['transcript_text'] as String? ?? '',
                  reason: c['reason'] as String? ?? '',
                  selected: _selectedClips.contains(i),
                  onToggle: (val) => setState(() {
                    if (val) {
                      _selectedClips.add(i);
                    } else {
                      _selectedClips.remove(i);
                    }
                  }),
                  onPlay: () => _playSegment(srcIn, srcOut),
                  onSeek: () => _seekTo(srcIn),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Timeline painter
// ─────────────────────────────────────────────────────────────────────────────

class _TimelinePainter extends CustomPainter {
  const _TimelinePainter({
    required this.clips,
    required this.sourceDuration,
    required this.currentTime,
    required this.colors,
    required this.onSeek,
    required this.width,
    this.selectedIndices,
  });

  final List<Map<String, dynamic>> clips;
  final double sourceDuration;
  final double currentTime;
  final List<Color> colors;
  final void Function(double) onSeek;
  final double width;
  final Set<int>? selectedIndices;

  @override
  void paint(Canvas canvas, Size size) {
    final trackH = size.height * 0.5;
    final trackTop = (size.height - trackH) / 2;

    // Background track
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, trackTop, size.width, trackH),
        const Radius.circular(3),
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.08)
        ..style = PaintingStyle.fill,
    );

    if (sourceDuration <= 0) return;

    // Clip segments
    for (int i = 0; i < clips.length; i++) {
      final c = clips[i];
      final x1 =
          ((c['src_in'] as num).toDouble() / sourceDuration) * size.width;
      final x2 =
          ((c['src_out'] as num).toDouble() / sourceDuration) * size.width;
      // Deselected clips are drawn dimmed.
      final alpha = (selectedIndices?.contains(i) ?? true) ? 0.85 : 0.18;

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x1, trackTop, (x2 - x1).clamp(2, size.width), trackH),
          const Radius.circular(2),
        ),
        Paint()
          ..color = colors[i % colors.length].withValues(alpha: alpha)
          ..style = PaintingStyle.fill,
      );
    }

    // Playhead
    final px = (currentTime / sourceDuration) * size.width;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(px - 1, 0, 2, size.height),
        const Radius.circular(1),
      ),
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill,
    );
  }

  @override
  bool shouldRepaint(_TimelinePainter old) =>
      old.currentTime != currentTime ||
      old.sourceDuration != sourceDuration ||
      old.clips.length != clips.length ||
      old.selectedIndices?.length != selectedIndices?.length;
}

// ─────────────────────────────────────────────────────────────────────────────
// Clip tile
// ─────────────────────────────────────────────────────────────────────────────

class _ClipTile extends StatelessWidget {
  const _ClipTile({
    required this.index,
    required this.color,
    required this.srcIn,
    required this.srcOut,
    required this.transcriptText,
    required this.reason,
    required this.selected,
    required this.onToggle,
    required this.onPlay,
    required this.onSeek,
  });

  final int index;
  final Color color;
  final double srcIn;
  final double srcOut;
  final String transcriptText;
  final String reason;
  final bool selected;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPlay;
  final VoidCallback onSeek;

  @override
  Widget build(BuildContext context) {
    final dur = srcOut - srcIn;

    return Opacity(
      opacity: selected ? 1.0 : 0.45,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: AppColors.bgCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Checkbox
              Checkbox(
                value: selected,
                activeColor: color,
                onChanged: (v) => onToggle(v ?? false),
              ),
              // Clip number badge
              CircleAvatar(
                radius: 16,
                backgroundColor: color.withValues(alpha: 0.18),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Main content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      transcriptText,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_fmtTime(srcIn)} → ${_fmtTime(srcOut)}  (${dur.toStringAsFixed(1)}s)',
                      style: AppTextStyles.caption.copyWith(
                        color: color,
                        fontFamily: 'monospace',
                      ),
                    ),
                    if (reason.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(reason, style: AppTextStyles.caption),
                    ],
                  ],
                ),
              ),
              // Actions
              IconButton(
                tooltip: 'Jump to',
                icon: const Icon(Icons.arrow_right_alt),
                color: AppColors.textMuted,
                onPressed: onSeek,
              ),
              IconButton(
                tooltip: 'Preview clip',
                icon: const Icon(Icons.play_circle_outline),
                color: color,
                onPressed: onPlay,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Format seconds as `mm:ss.t`
  String _fmtTime(double s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toStringAsFixed(1).padLeft(4, '0');
    return '$m:$sec';
  }
}
