# Plan: Video Timeline Preview + FCPXML Export

## Goal
After the cut list is generated → user clicks "Preview Cuts →" → full-width preview page showing the original video with a Remotion-inspired timeline, plays only the kept clips in sequence → "Export FCPXML" downloads a DaVinci-ready file.

---

## Phase 1 — Store JS File reference + blob URL in state

**File:** `lib/presentation/providers/ffmpeg_provider.dart`

**Problem:** `FilePicker` with `withData: true` copies the entire file into a Dart `Uint8List` AND then ffmpeg.wasm copies it again into the wasm heap → ~10 GB peak for a 5 GB video → tab crash.

**Solution — native `File` reference throughout:**

1. Switch `FilePicker.pickFiles` to `withData: false` — returns `PlatformFile` with `name` and `size` but no bytes
2. Access the underlying browser `File` object via a JS interop helper exposed from `index.html` (see Phase 1b below)
3. `ffmpeg.writeFile(fileName, jsFile)` — ffmpeg streams from disk, zero Dart heap copy
4. `URL.createObjectURL(jsFile)` immediately at pick time → store as `videoObjectUrl: String?` in `FfmpegState`
5. `FfmpegState` drops `wavBytes` public exposure for video — only the WAV bytes (typically < 100 MB) are kept for the transcription POST

**FfmpegState new fields:**
- `videoObjectUrl: String?` — blob URL for `<video src>` → free at reset via `URL.revokeObjectURL`
- `jsVideoFile: JSObject?` — native `File` reference → passed straight to `ffmpegWriteFile`
- `wavBytes: Uint8List?` — kept (WAV is small, ~10 MB/hour)

**Phase 1b — JS helper in `index.html`:**
```js
// Expose the picked File object so Dart can grab it via JS interop
window._pickedFile = null;
window._setPickedFile = (file) => { window._pickedFile = file; };
window._getPickedFile = () => window._pickedFile;
window._createObjectURL = (obj) => URL.createObjectURL(obj);
window._revokeObjectURL = (url) => URL.revokeObjectURL(url);
```

**Phase 1c — hidden `<input type=file>` in Flutter Web:**
When `_pickAndExtract` is called:
1. Create a `web.HTMLInputElement` with `type=file`, `accept=video/*`
2. Dispatch a click, listen `onChange`
3. On change: `window._setPickedFile(input.files.item(0))`
4. `videoObjectUrl = window._createObjectURL(jsFile)`
5. Pass `jsFile` to `ffmpegWriteFile` instead of bytes

---

## Phase 2 — FCPXML export API route

**File:** `apps/api/app/api/export/route.ts` *(new)*

- Accept `POST { cutList: CutClip[], fileName: string, frameRate: number, sourceDurationSeconds: number }`
- Emit FCPXML 1.9:
  - `<resources>`: one `<asset>` — path = filename only (browser can't expose full path; DaVinci prompts relink on import, which is the intended approach)
  - `<library>` → `<event>` → `<project>` → `<sequence>` → `<spine>`
  - Each clip: `offset` = cumulative duration of previous clips, `start`/`duration` in frame notation `{frames}/{fps}s` (e.g. 25fps, 2.5s = `62/25s`)
- Return `Content-Type: application/xml`

---

## Phase 3 — Video player service

**File:** `lib/services/video_player_service.dart` *(new)*

- Create `web.HTMLVideoElement` via `package:web`
- `init(String objectUrl)`: set `video.src = objectUrl` (zero memory — browser streams from OS), register platform view via `ui_web.platformViewRegistry.registerViewFactory('supacut-video-player', (_) => videoElement)`
- Expose: `play()`, `pause()`, `seekTo(double seconds)`, `currentTime` getter, `duration` getter
- `Stream<double> timeUpdates` — listens to `video.onTimeUpdate`, emits `currentTime`
- `dispose()`: does NOT revoke blob URL (owned by `FfmpegState`, revoked on reset)

---

## Phase 4 — Preview page

**File:** `lib/presentation/pages/preview_page.dart` *(new)*

### Layout (Remotion-inspired, full-width — no `maxWidth` constraint)
```
AppBar: ← back | "Preview" | [Export FCPXML]
──────────────────────────────────────────────
280px  │ HtmlElementView('supacut-video-player')
──────────────────────────────────────────────
       │ ▶  0:32 / 2:00
──────────────────────────────────────────────
64px   │ Timeline (CustomPainter)
──────────────────────────────────────────────
∞      │ Clip list (scrollable)
```

### Timeline (`CustomPainter`)
- Full width = source duration
- Primary-color bands = kept/enabled clips, proportional `x = src_in/total * width`
- Dark bands = cut / disabled regions
- White vertical playhead at `currentTime/total * width`
- `GestureDetector`: tap to seek to tapped time position

### Cut playback logic
- `_clips`: list of `{src_in, src_out, enabled, transcriptText, reason}` built from cut list ([all enabled by default])
- `_currentClipIdx`: tracks which enabled clip is playing
- On play: `seekTo(enabledClips[0].src_in)` → `video.play()`
- `timeUpdates` stream listener: when `currentTime >= enabledClips[_currentClipIdx].src_out` → `seekTo(next.src_in)` or `pause()` if last clip

### Clip list
`ListView` of cards:
- Toggle switch (enabled / disabled)
- Timestamp `0:12 → 0:35`
- `transcript_text` excerpt
- `reason` from GPT-4o in muted style

---

## Phase 5 — Wire into main.dart + FCPXML download

**File:** `lib/main.dart`

- In `_DoneCard`: add `FilledButton("Preview Cuts →")` when `cl.status == done` → `Navigator.push(PreviewPage)`
  - Pass: `videoObjectUrl` (from `FfmpegState`), `fileName`, `cutList`, `sourceDurationSeconds`

**In `PreviewPage`, Export FCPXML button:**
1. `POST /api/export` with `{ cutList: enabledClips, fileName, frameRate: 25, sourceDurationSeconds }`
2. Receive XML string
3. Create `text/xml` blob URL → trigger download (same pattern as WAV download)

---

## File summary

| File | Action |
|---|---|
| `lib/presentation/providers/ffmpeg_provider.dart` | Edit — add `videoObjectUrl`, `jsVideoFile` fields; switch to `withData: false` |
| `web/index.html` | Edit — add `_setPickedFile`, `_getPickedFile`, `_createObjectURL`, `_revokeObjectURL` helpers |
| `lib/main.dart` | Edit — switch file picker to hidden input + add Preview button to `_DoneCard` |
| `lib/services/video_player_service.dart` | Create |
| `lib/presentation/pages/preview_page.dart` | Create |
| `apps/api/app/api/export/route.ts` | Create |

---

## Decisions / scope

- **Native `File` reference** — zero Dart heap copy for video; supports files up to browser quota (~several GB)
- **Blob URL** owned by `FfmpegState`, revoked in `notifier.reset()` via `URL.revokeObjectURL`
- **WAV bytes** still held in state (< 100 MB for a 30-min video at 16 kHz mono)
- **Clip toggle** in this pass — quick on/off; no trim handles yet
- **No reordering** — clips stay chronological (FCPXML constraint)
- **Frame rate** 25fps default — not user-configurable yet
- **Always start paused** on preview page entry

---

## Verification checklist

- [ ] Import short video → pipeline runs → "Preview Cuts →" appears
- [ ] Preview page opens, video renders in Flutter layout
- [ ] Press play → video skips through only kept segments, skips cut regions automatically
- [ ] Timeline playhead advances in real time; tap seeks correctly
- [ ] Toggle clip off → it is skipped during playback
- [ ] Export FCPXML → file downloads
- [ ] Import `.fcpxml` into DaVinci Resolve → sequence matches clip timestamps
