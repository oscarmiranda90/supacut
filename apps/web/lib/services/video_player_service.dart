import 'dart:async';
import 'dart:js_interop';
import 'package:web/web.dart' as web;

// ─────────────────────────────────────────────────────────────────────────────
// VideoPlayerService
//
// Creates and manages a hidden <video> element driven by a blob URL.
// The blob URL is created from the native JS File reference via
// URL.createObjectURL, so no video bytes are copied into Dart.
//
// Usage:
//   final svc = VideoPlayerService();
//   await svc.load(objectUrl);
//   svc.seekTo(12.5);
//   svc.play();
//   svc.pause();
//   svc.dispose(); // revokes nothing — caller owns the URL lifecycle
// ─────────────────────────────────────────────────────────────────────────────

class VideoPlayerService {
  VideoPlayerService._();
  static final VideoPlayerService instance = VideoPlayerService._();

  web.HTMLVideoElement? _video;
  final _timeController = StreamController<double>.broadcast();

  Stream<double> get onTimeUpdate => _timeController.stream;

  double get currentTime => _video?.currentTime ?? 0;
  double get duration => _video?.duration ?? 0;
  bool get isPlaying => _video != null && !(_video!.paused);

  /// Attaches the service to an existing <video> element by its DOM id.
  /// If the element does not exist yet, a new one is created and appended
  /// to document.body with `display:none` (used as a backing audio source
  /// when the UI owns its own <video> tag via HtmlElementView).
  void attach(String elementId) {
    final existing =
        web.document.getElementById(elementId) as web.HTMLVideoElement?;
    if (existing != null) {
      _video = existing;
    } else {
      final el = web.HTMLVideoElement()
        ..id = elementId
        ..style.display = 'none';
      web.document.body!.append(el);
      _video = el;
    }

    _video!.addEventListener(
      'timeupdate',
      (web.Event _) {
        _timeController.add(_video!.currentTime);
      }.toJS,
    );
  }

  /// Points the video at [objectUrl] and waits until metadata is loaded.
  Future<void> load(String objectUrl) async {
    final v = _video;
    if (v == null) throw StateError('Call attach() before load().');

    final completer = Completer<void>();

    void onMeta(web.Event _) => completer.complete();
    void onErr(web.Event _) =>
        completer.completeError(Exception('Video load error'));

    v.addEventListener('loadedmetadata', onMeta.toJS);
    v.addEventListener('error', onErr.toJS);

    v.src = objectUrl;
    v.load();

    await completer.future;

    v.removeEventListener('loadedmetadata', onMeta.toJS);
    v.removeEventListener('error', onErr.toJS);
  }

  void play() => _video?.play();
  void pause() => _video?.pause();

  void seekTo(double seconds) {
    final v = _video;
    if (v == null) return;
    v.currentTime = seconds.clamp(0, v.duration);
  }

  /// Plays the segment [start..end] then pauses.
  void playSegment(double start, double end) {
    final v = _video;
    if (v == null) return;
    seekTo(start);
    v.play();

    late final JSFunction handler;
    handler = (web.Event _) {
      if (v.currentTime >= end) {
        v.pause();
        v.removeEventListener('timeupdate', handler);
      }
    }.toJS;
    v.addEventListener('timeupdate', handler);
  }

  void dispose() {
    _video?.pause();
    _video = null;
    _timeController.close();
  }
}
