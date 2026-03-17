import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

// ─────────────────────────────────────────────────────────────────────────────
// JS interop bindings.
//
// ffmpeg.wasm is fully loaded in the <script type="module"> in index.html
// before Flutter boots. We call the ready instance via window-level helpers.
// ─────────────────────────────────────────────────────────────────────────────

@JS('ffmpegReady')
external bool? get _ffmpegReady;

@JS('ffmpegError')
external JSString? get _ffmpegError;

@JS('ffmpegExec')
external JSPromise _ffmpegExec(JSArray<JSString> args);

@JS('ffmpegWriteFile')
external JSPromise _ffmpegWriteFile(JSString name, JSAny data);

@JS('ffmpegReadFile')
external JSPromise<JSUint8Array> _ffmpegReadFile(JSString name);

/// Mounts a native JS File via WORKERFS and returns its in-FS path.
/// The file is never copied into JS/Wasm heap — ffmpeg reads it in chunks.
@JS('ffmpegMountFile')
external JSPromise<JSString> _ffmpegMountFile(JSObject file);

@JS('ffmpegUnmountFile')
external JSPromise _ffmpegUnmountFile();

/// Cut-and-stitch: clips JSON → rendered .mp4 bytes.
@JS('ffmpegRenderVideo')
external JSPromise<JSUint8Array> _ffmpegRenderVideo(
  JSObject jsFile,
  JSString clipsJson,
);

// Progress callback array and splice helper
@JS('_ffmpegProgressCallbacks')
external JSArray get _progressCallbacks;

@JS('_ffmpegProgressCallbacks.splice')
external void _spliceProgressCallback(int index, int deleteCount);

// ─────────────────────────────────────────────────────────────────────────────
// Progress event shape from ffmpeg.wasm
// ─────────────────────────────────────────────────────────────────────────────

@JS()
extension type _ProgressEvent._(JSObject _) implements JSObject {
  external double get progress;
}

// ─────────────────────────────────────────────────────────────────────────────
// Public service
// ─────────────────────────────────────────────────────────────────────────────

class FfmpegService {
  FfmpegService._();
  static final FfmpegService instance = FfmpegService._();

  bool _initialized = false;
  bool get isInitialized => _initialized;

  final _loadProgress = StreamController<double>.broadcast();
  Stream<double> get loadProgress => _loadProgress.stream;

  /// Checks that ffmpeg.wasm was loaded in JS. Throws if it wasn't.
  Future<void> initialize() async {
    if (_initialized) return;

    final ready = _ffmpegReady;
    if (ready == null) {
      throw StateError(
        'ffmpeg.wasm has not finished loading yet — '
        'Flutter booted before the module script completed.',
      );
    }
    if (!ready) {
      final err = _ffmpegError?.toDart ?? 'unknown error';
      throw StateError('ffmpeg.wasm failed to load in JS: $err');
    }

    _initialized = true;
    _loadProgress.add(1.0);
  }

  /// Extracts mono 16 kHz WAV from a native JS File object — truly zero-copy.
  /// The file is mounted via Emscripten WORKERFS: ffmpeg's worker reads it in
  /// small chunks using FileReaderSync, so no video bytes enter the JS or Wasm
  /// heap regardless of file size.
  Future<Uint8List> extractAudioFromJsFile(
    JSObject jsFile,
    String fileName, {
    void Function(double)? onProgress,
  }) async {
    _assertInitialized();
    void progressHandler(JSObject event) {
      final e = event as _ProgressEvent;
      onProgress?.call(e.progress.clamp(0.0, 1.0));
    }

    final callbackJs = progressHandler.toJS;
    final callbackIndex = _progressCallbacks.length;
    _progressCallbacks.add(callbackJs);

    // Mount the File via WORKERFS — returns e.g. "/input_mnt/interview.mov"
    final inputPath = (await _ffmpegMountFile(jsFile).toDart).toDart;

    try {
      await _ffmpegExec(
        <JSString>[
          '-i'.toJS,
          inputPath.toJS,
          '-vn'.toJS,
          '-ac'.toJS,
          '1'.toJS,
          '-ar'.toJS,
          '16000'.toJS,
          '-sample_fmt'.toJS,
          's16'.toJS,
          '-f'.toJS,
          'wav'.toJS,
          '-y'.toJS,
          'output.wav'.toJS,
        ].toJS,
      ).toDart;

      final result = await _ffmpegReadFile('output.wav'.toJS).toDart;
      return result.toDart;
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('does not contain any stream') ||
          msg.contains('no audio') ||
          msg.contains('Output file #0 does not')) {
        throw StateError(
          'This video has no audio track.\n'
          'Please use a video that has audio (check in QuickTime or VLC first).',
        );
      }
      rethrow;
    } finally {
      _spliceProgressCallback(callbackIndex, 1);
      await _ffmpegUnmountFile().toDart;
    }
  }

  /// Extracts mono 16 kHz WAV from [videoBytes].
  /// [onProgress] receives 0.0–1.0 during the ffmpeg run.
  Future<Uint8List> extractAudio(
    Uint8List videoBytes, {
    void Function(double)? onProgress,
  }) async {
    _assertInitialized();

    void progressHandler(JSObject event) {
      final e = event as _ProgressEvent;
      onProgress?.call(e.progress.clamp(0.0, 1.0));
    }

    final callbackIndex = _progressCallbacks.length;
    _progressCallbacks.add(progressHandler.toJS);

    try {
      await _ffmpegWriteFile('input'.toJS, videoBytes.toJS).toDart;

      await _ffmpegExec(
        <JSString>[
          '-i'.toJS,
          'input'.toJS,
          '-vn'.toJS,
          '-ac'.toJS,
          '1'.toJS,
          '-ar'.toJS,
          '16000'.toJS,
          '-sample_fmt'.toJS,
          's16'.toJS,
          '-f'.toJS,
          'wav'.toJS,
          '-y'.toJS,
          'output.wav'.toJS,
        ].toJS,
      ).toDart;

      final result = await _ffmpegReadFile('output.wav'.toJS).toDart;
      return result.toDart;
    } finally {
      _spliceProgressCallback(callbackIndex, 1);
    }
  }

  /// Cuts the selected [clips] from [jsFile] and stitches them into a new
  /// MP4 using the concat demuxer (stream-copy, no re-encode).
  /// [clips] must have `src_in` and `src_out` keys (seconds as num).
  Future<Uint8List> renderVideo(
    JSObject jsFile,
    List<Map<String, dynamic>> clips, {
    void Function(double)? onProgress,
  }) async {
    _assertInitialized();

    void progressHandler(JSObject event) {
      final e = event as _ProgressEvent;
      onProgress?.call(e.progress.clamp(0.0, 1.0));
    }

    final callbackIndex = _progressCallbacks.length;
    _progressCallbacks.add(progressHandler.toJS);

    final clipsJson = jsonEncode(
      clips
          .map((c) => {'src_in': c['src_in'], 'src_out': c['src_out']})
          .toList(),
    );

    try {
      final result = await _ffmpegRenderVideo(jsFile, clipsJson.toJS).toDart;
      return result.toDart;
    } finally {
      _spliceProgressCallback(callbackIndex, 1);
    }
  }

  void dispose() => _loadProgress.close();

  void _assertInitialized() {
    if (!_initialized) {
      throw StateError('FfmpegService: call initialize() first.');
    }
  }
}
