import 'dart:js_interop';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/ffmpeg_service.dart';

// ─────────────────────────────────────────────────────────────────────────────
// State
// ─────────────────────────────────────────────────────────────────────────────

enum FfmpegStatus { idle, loadingWasm, pickingFile, extracting, done, error }

class FfmpegState {
  const FfmpegState({
    this.status = FfmpegStatus.idle,
    this.progress = 0,
    this.fileName,
    this.fileSize,
    this.videoObjectUrl,
    this.jsVideoFile,
    this.wavBytes,
    this.error,
  });

  final FfmpegStatus status;
  final double progress;
  final String? fileName;
  final int? fileSize;
  // Blob URL for <video src> — zero memory, browser streams from OS.
  // Revoked on reset via URL.revokeObjectURL.
  final String? videoObjectUrl;
  // Native JS File reference passed directly to ffmpeg.writeFile().
  // Never copied into Dart/wasm heap — safe for 5 GB+ files.
  final JSObject? jsVideoFile;
  // WAV audio bytes (< 100 MB for a 30-min clip at 16 kHz mono).
  final Uint8List? wavBytes;
  final String? error;

  FfmpegState copyWith({
    FfmpegStatus? status,
    double? progress,
    String? fileName,
    int? fileSize,
    String? videoObjectUrl,
    JSObject? jsVideoFile,
    Uint8List? wavBytes,
    String? error,
  }) => FfmpegState(
    status: status ?? this.status,
    progress: progress ?? this.progress,
    fileName: fileName ?? this.fileName,
    fileSize: fileSize ?? this.fileSize,
    videoObjectUrl: videoObjectUrl ?? this.videoObjectUrl,
    jsVideoFile: jsVideoFile ?? this.jsVideoFile,
    wavBytes: wavBytes ?? this.wavBytes,
    error: error ?? this.error,
  );
}

// ─────────────────────────────────────────────────────────────────────────────
// JS interop helpers (mirrors what index.html exposes on window)
// ─────────────────────────────────────────────────────────────────────────────

@JS('_createObjectURL')
external JSString _createObjectURL(JSObject file);

@JS('_revokeObjectURL')
external void _revokeObjectURL(JSString url);

@JS('_getFileName')
external JSString _getFileName(JSObject file);

@JS('_getFileSize')
external JSNumber _getFileSize(JSObject file);

// ─────────────────────────────────────────────────────────────────────────────
// Notifier
// ─────────────────────────────────────────────────────────────────────────────

class FfmpegNotifier extends Notifier<FfmpegState> {
  final _service = FfmpegService.instance;

  @override
  FfmpegState build() => const FfmpegState();

  Future<void> initialize() async {
    if (_service.isInitialized) return;

    state = state.copyWith(status: FfmpegStatus.loadingWasm, progress: 0);

    _service.loadProgress.listen((p) {
      state = state.copyWith(progress: p);
    });

    try {
      await _service.initialize();
      state = state.copyWith(status: FfmpegStatus.idle, progress: 0);
    } catch (e) {
      state = state.copyWith(
        status: FfmpegStatus.error,
        error: 'Failed to load ffmpeg.wasm: $e',
      );
    }
  }

  void startPicking() =>
      state = state.copyWith(status: FfmpegStatus.pickingFile);

  void cancelPick() => state = state.copyWith(status: FfmpegStatus.idle);

  /// Called after the hidden <input type=file> fires onChange.
  /// [jsFile] is the native browser File object — never copied into Dart heap.
  Future<void> extractAudioFromJsFile(JSObject jsFile) async {
    final fileName = _getFileName(jsFile).toDart;
    final fileSize = _getFileSize(jsFile).toDartInt;
    final objectUrl = _createObjectURL(jsFile).toDart;

    state = state.copyWith(
      status: FfmpegStatus.extracting,
      fileName: fileName,
      fileSize: fileSize,
      videoObjectUrl: objectUrl,
      jsVideoFile: jsFile,
      wavBytes: null,
      error: null,
      progress: 0,
    );

    try {
      final wav = await _service.extractAudioFromJsFile(
        jsFile,
        fileName,
        onProgress: (p) => state = state.copyWith(progress: p),
      );
      state = state.copyWith(
        status: FfmpegStatus.done,
        wavBytes: wav,
        progress: 1,
      );
    } catch (e) {
      state = state.copyWith(
        status: FfmpegStatus.error,
        error: 'Audio extraction failed: $e',
      );
    }
  }

  void reset() {
    // Revoke blob URL to free browser resources.
    final url = state.videoObjectUrl;
    if (url != null) _revokeObjectURL(url.toJS);
    state = const FfmpegState(status: FfmpegStatus.idle);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Provider
// ─────────────────────────────────────────────────────────────────────────────

final ffmpegProvider = NotifierProvider<FfmpegNotifier, FfmpegState>(
  FfmpegNotifier.new,
);
