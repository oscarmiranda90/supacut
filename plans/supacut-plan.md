# SupaCut — Full Project Plan

## Context

SupaCut is an AI-powered video rough cut editor. The user imports a long video locally (never uploaded), ffmpeg.wasm extracts audio client-side, the audio is transcribed with word-level timestamps via **OpenAI Whisper** (`whisper-1`), then a two-model AI pipeline generates a JSON cut list of segments to keep:

1. **MiniMax** (`minimax-m2.5` via OpenRouter) — analyses the user's edit brief, converts it into a clean one-sentence editorial instruction, and optionally pushes back with a friendly heads-up if the brief is impossible or completely directionless.
2. **GPT-4o** (OpenAI) — receives the MiniMax-refined instruction plus the timestamped transcript XML and produces a structured JSON cut list using OpenAI's native `json_schema` response format.

The user reviews/edits the cut list in a timeline UI and exports an FCPXML file that DaVinci Resolve imports via File > Import Timeline, relinking to the original local video by absolute `file://` path.

---

## 1. Monorepo Folder Structure

```
supacut/
├── .github/
│   └── workflows/
│       ├── flutter-web.yml          # Build + deploy Flutter to Firebase Hosting
│       └── nextjs-api.yml           # Deploy Next.js to Vercel
├── apps/
│   ├── web/                         # Flutter Web app
│   │   ├── lib/
│   │   │   ├── main.dart
│   │   │   ├── app.dart
│   │   │   ├── core/
│   │   │   │   ├── constants/       # api_endpoints.dart, firebase_constants.dart
│   │   │   │   ├── errors/          # exceptions.dart, failures.dart
│   │   │   │   └── utils/           # timecode_utils.dart, file_utils.dart
│   │   │   ├── data/
│   │   │   │   ├── models/          # project_model, transcript_model, cut_list_model, clip_model
│   │   │   │   ├── repositories/    # project, transcript, cut_list repositories
│   │   │   │   └── datasources/     # firestore, storage, api datasources
│   │   │   ├── domain/
│   │   │   │   ├── entities/        # project, transcript, cut_list, clip
│   │   │   │   └── usecases/        # upload_video, transcribe_video, generate_cut_list, export_cut_list
│   │   │   ├── presentation/
│   │   │   │   ├── pages/           # auth, dashboard, project, editor pages
│   │   │   │   ├── widgets/         # video_dropzone, clip_card, export_dialog
│   │   │   │   └── providers/       # Riverpod: auth, project, editor, ffmpeg providers
│   │   │   └── services/
│   │   │       ├── ffmpeg_service.dart   # JS interop bridge
│   │   │       ├── export_service.dart   # FCPXML download trigger
│   │   │       └── auth_service.dart
│   │   ├── web/
│   │   │   └── index.html           # ffmpeg.wasm CDN scripts loaded here
│   │   └── pubspec.yaml
│   │
│   └── api/                         # Next.js backend
│       ├── src/
│       │   ├── app/api/
│       │   │   ├── transcribe/route.ts  # Whisper transcription endpoint
│       │   │   ├── cut/route.ts         # MiniMax intent + GPT-4o cut list
│       │   │   ├── export/route.ts
│       │   │   └── projects/route.ts
│       │   ├── lib/
│       │   │   ├── firebase-admin.ts
│       │   │   ├── openai.ts            # OpenAI client (Whisper + GPT-4o)
│       │   │   ├── minimax.ts           # MiniMax client via OpenRouter
│       │   │   ├── transcript-merger.ts # Merge chunked Whisper results
│       │   │   └── fcpxml-generator.ts  # FCPXML 1.9 generator
│       │   └── types/index.ts
│       ├── next.config.js           # COOP/COEP headers
│       └── package.json
│
├── packages/
│   └── shared-types/
│       └── schemas/                 # JSON Schema: project, transcript, cut-list, clip
│
├── firebase/
│   ├── firestore.rules
│   ├── firestore.indexes.json
│   ├── storage.rules
│   └── firebase.json               # Firebase Hosting + COOP/COEP headers config
│
├── melos.yaml                      # Flutter workspace root config
├── package.json                    # npm workspace root
└── .env.example
```

---

## 2. Build Order (De-Risk First)

### Phase 0 — Spikes (Week 1)
Four critical unknowns must be proven before any product work.

**Spike 1 — ffmpeg.wasm in Flutter Web**
- Serve a minimal Flutter Web app with COOP/COEP headers
- Load ffmpeg.wasm via CDN in index.html
- Write a Dart function using `dart:js_interop` that extracts a 30-second WAV from a test MP4
- Confirm audio bytes return to Dart without SharedArrayBuffer errors
- Gate: passes on Chrome and Firefox

**Spike 2 — OpenAI Whisper transcription**
- Send a pre-recorded 3-minute WAV from a Node.js script to `POST /api/transcribe`
- Use `whisper-1` with `response_format: "verbose_json"` and `timestamp_granularities: ["word","segment"]`
- Confirm word-level timestamps appear in response and the `monotonic` gate flag is `true`
- Confirm timestamp merge logic produces monotonically increasing values across chunks when processing > 25 MB audio (max Whisper file size) split into ≤ 25 MB segments
- Gate: merged transcript accurate on manual spot-check of 10 words; all `w.start < lastEnd` checks pass

**Spike 3 — MiniMax intent analysis + GPT-4o structured output**
- Send a real edit brief ("cut to 5 minutes, keep the key arguments") with a sample 5-segment transcript to `POST /api/cut`
- Confirm MiniMax returns a well-formed `{ instruction, pushback }` JSON object without prose wrapping
- Confirm GPT-4o with `response_format: { type: "json_schema", json_schema: { strict: true } }` returns zero schema validation failures across 10 runs at temperature 0.2
- Verify pushback fires only for truly impossible targets (longer than source, sub-3% ratio) and is null for aggressive but plausible cuts
- Gate: zero schema failures; pushback logic correct in all edge cases

**Spike 4 — DaVinci Resolve FCPXML import**
- Manually author a 3-clip FCPXML 1.9 file referencing a real local video by `file:///` path
- Import via File > Import Timeline in DaVinci Resolve 17 and 18
- Gate: clips appear on timeline with correct timecodes and relink to the local file without prompting

---

### Phase 1 — Auth + Firebase Foundation (Week 2)
- Firebase project, Firestore rules, Storage rules, Auth (email + Google)
- Flutter auth screens; Next.js Firebase Admin SDK middleware
- Gate: Flutter → ID token → Next.js verify → Firestore write/Storage write all succeed under rules

### Phase 2 — Video Import + Audio Extraction (Weeks 3–4)
- Video dropzone widget in Flutter; capture `videoLocalPath` from file picker result
- `FfmpegService` extracting audio to WAV with progress stream
- WAV upload to Firebase Storage
- Firestore Project document creation (including `videoLocalPath`)
- `POST /api/projects` route
- Gate: 30-minute video extracts, uploads, and Firestore doc references correct Storage path and local path

### Phase 3 — Transcription Pipeline (Weeks 5–6)
- `POST /api/transcribe` route
- Chunker (split WAV into ≤ 25 MB segments — Whisper's file size limit)
- OpenAI Whisper `whisper-1` client with retry (`verbose_json`, `timestamp_granularities: ['word','segment']`)
- Transcript merger (offset timestamps across chunks)
- `monotonic` gate validation on merged result
- Firestore Transcript document write
- Flutter real-time status listener (Firestore onSnapshot)
- Gate: 45-minute audio produces merged transcript with monotonically increasing timestamps

### Phase 4 — MiniMax + GPT-4o Cut List (Week 7)
- `POST /api/cut` route
- MiniMax intent analysis step (OpenRouter): brief → `{ instruction, pushback }`
- GPT-4o prompt construction (system + editorial instruction + XML-wrapped transcript)
- GPT-4o structured output with `json_schema` strict mode and feasibility assessment
- `pushback` surfaced to Flutter as a pre-cut amber banner; `feasibilityWarning` surfaced post-cut if `is_achievable: false`
- Firestore CutList document write
- Flutter editor UI: transcript panel + cut list panel
- Gate: 60-minute transcript → valid JSON → all src_in/src_out within range; pushback fires only for truly impossible targets; feasibility warning fires when GPT-4o deems target unachievable

### Phase 5 — FCPXML Export (Week 8)
- `POST /api/export` route (server-side FCPXML generation)
- FCPXML 1.9 generator using `Project.videoLocalPath` as `file:///` URI in `<asset src>`
- Export dialog in Flutter → browser file download via JS interop Blob URL
- Gate: generated FCPXML imports into DaVinci Resolve 17 and 18; clips relink to local file correctly; timecodes correct at 24fps, 25fps, 29.97fps

### Phase 6 — Hardening (Week 9)
- Error states and retry UI
- Firebase Storage lifecycle rules
- Rate limiting on API routes
- Claude token usage logging
- Load test: 5 concurrent transcription jobs

---

## 3. Firebase Setup

### Firestore Collections

```
users/{userId}
  - email, displayName, createdAt, plan ("free"|"pro")

projects/{projectId}
  - ownerId, name, createdAt, updatedAt
  - status: "uploading"|"extracting"|"transcribing"|"ready"|"error"
  - videoFileName       // display only (original local filename)
  - videoLocalPath      // absolute local path e.g. "/Users/alice/Movies/interview.mp4"
                        // used as file:// URI in FCPXML <asset src> at export time
  - audioStoragePath    // GCS path for extracted WAV
  - durationSeconds
  - frameRate           // 23.976 | 24 | 25 | 29.97 | 30
  - transcriptId        // null until transcribed
  - latestCutListId
  - errorMessage

transcripts/{transcriptId}
  - projectId, ownerId, createdAt
  - language, totalDurationSeconds, chunkCount
  - segments: [{segmentIndex, text, startTime, endTime,
                words: [{word, startTime, endTime, confidence}]}]
  // If transcript doc > 1MB, move segments to sub-collection
  // transcripts/{id}/segments/{n}

cutLists/{cutListId}
  - projectId, transcriptId, ownerId, createdAt
  - targetDurationSeconds, actualDurationSeconds
  - feasibilityAssessment: {isAchievable, minAchievableDurationSeconds, explanation}
  - clips: [{clipIndex, srcIn, srcOut, durationSeconds, transcriptText, reason}]
  - exportHistory: [{format: "fcpxml", exportedAt}]
```

**Required Indexes:**
- `projects`: composite `(ownerId ASC, createdAt DESC)`
- `cutLists`: composite `(projectId ASC, createdAt DESC)`

### Storage Bucket Structure

```
gs://supacut-app.appspot.com/
└── users/{userId}/
    └── audio/{projectId}/
        ├── extracted.wav
        └── chunks/
            ├── chunk_000.wav
            └── chunk_001.wav ...
```

The original video never leaves the user's machine. Only extracted audio is stored.

### Security Rules

**firestore.rules**
```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{userId} {
      allow read, write: if request.auth.uid == userId;
    }
    match /projects/{projectId} {
      allow read, write: if request.auth.uid == resource.data.ownerId;
      allow create: if request.auth.uid == request.resource.data.ownerId;
    }
    match /transcripts/{transcriptId} {
      allow read: if request.auth.uid == resource.data.ownerId;
      // writes: Admin SDK only (bypasses rules)
    }
    match /cutLists/{cutListId} {
      allow read: if request.auth.uid == resource.data.ownerId;
      // writes: Admin SDK only (bypasses rules)
    }
  }
}
```

**storage.rules**
```
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /users/{userId}/audio/{allPaths=**} {
      allow read: if request.auth.uid == userId;
      allow write: if request.auth.uid == userId
                   && request.resource.contentType.matches('audio/.*')
                   && request.resource.size < 524288000; // 500 MB
    }
  }
}
```

### Lifecycle Rules (GCS bucket policies)
- `users/*/audio/*/chunks/*` — delete after 1 day (transient chunking artifacts)
- `users/*/audio/*/extracted.wav` — delete after 7 days
- Original videos: never stored; no rule needed

### Firebase Configuration Checklist
- [ ] Enable Auth: Email/Password + Google
- [ ] Create Firestore in production mode
- [ ] Deploy rules: `firebase deploy --only firestore,storage`
- [ ] Enable Firebase Hosting with COOP/COEP headers in `firebase.json`
- [ ] Generate Admin SDK service account → store in Vercel env vars (never commit)
- [ ] Configure GCS lifecycle policies on the underlying bucket
- [ ] Use `signInWithRedirect` (not popup) — COOP header breaks Firebase Auth popup flow

---

## 4. AI Pipeline Design

The cut pipeline uses two models in sequence. MiniMax handles editorial intelligence (brief interpretation, tone calibration, honest pushback). GPT-4o handles structured data generation (the actual cut list, constrained by JSON schema).

### Step 1 — MiniMax Editorial Intent Analysis

**Model:** `minimax/minimax-m2.5` via OpenRouter (`https://openrouter.ai/api/v1`)
**Temperature:** 0.3 | **Max tokens:** 300

**Purpose:** Convert a free-form user brief into a tight one-sentence editorial direction that GPT-4o can follow reliably. Surface a gentle pushback only when the request is physically impossible or completely directionless.

**System prompt (conceptual):**
> You are a senior video editor reviewing a client's edit brief before starting work. Respond ONLY with a JSON object — no markdown, no prose outside the JSON.

**Pushback triggers (only these three cases):**
- Target duration > source duration (impossible)
- Target < 3% of source (e.g., 1 min from 60 min) — suggest a slightly longer target
- Brief has zero editorial direction (literally "make it good" with no topic/context)
- All other cuts — including aggressive but plausible — return `pushback: null`

**Output schema:**
```json
{ "instruction": "<one sentence>", "pushback": "<one friendly sentence | null>" }
```

**Error handling:** if JSON parsing fails (model wraps response in markdown), strip code fences and retry parse once; on second failure fall back to `{ instruction: userPrompt, pushback: null }`.

---

### Step 2 — GPT-4o Cut List Generation

**Model:** `gpt-4o`
**Temperature:** 0.2 | **Response format:** `json_schema` (strict: true)

**System Prompt (conceptual):**

1. **Role:** expert video editor experienced in documentary, interview, corporate, and podcast editing
2. **Objective:** given a timestamped transcript and target duration, select segments to keep that preserve narrative coherence and natural speech flow
3. **Hard constraints:**
   - Never invent content; only select from existing transcript
   - Preserve chronological order (no reordering)
   - All `src_in`/`src_out` must fall within total source duration
   - Minimum clip duration: 1.0 second
   - Start/end clips past filler words (um, uh, repeated phrases)
4. **Output:** respond exclusively with the JSON object matching the schema — no prose outside the JSON
5. **Consistency:** prefer fewer longer clips over many short clips when duration allows

**User Prompt Structure:**

```xml
<task>
  Generate a rough cut list for the following transcript.
  Target duration: {targetDurationSeconds} seconds ({targetDurationMinutes} minutes).
  Total source duration: {totalDurationSeconds} seconds.
  Editorial intent: {minimax_instruction}
</task>

<transcript language="{lang}" total_duration_seconds="{total}">
  <segment index="{n}" start="{s}" end="{e}">
    <words>
      <w s="{wordStart}" e="{wordEnd}">{word}</w>
    </words>
  </segment>
</transcript>

<output_schema>
  {JSON schema as string}
</output_schema>
```

Abbreviated XML attributes (`s`, `e`) reduce token count for long transcripts. When `targetDurationSeconds` is omitted the task line instructs GPT-4o to use editorial judgment.

### JSON Output Schema (GPT-4o `json_schema`)

```json
{
  "type": "object",
  "required": ["cut_list", "feasibility_assessment", "actual_duration_seconds"],
  "additionalProperties": false,
  "properties": {
    "cut_list": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["clip_index", "src_in", "src_out", "transcript_text", "reason"],
        "additionalProperties": false,
        "properties": {
          "clip_index":      { "type": "integer", "minimum": 0 },
          "src_in":          { "type": "number",  "minimum": 0 },
          "src_out":         { "type": "number",  "minimum": 0 },
          "transcript_text": { "type": "string" },
          "reason":          { "type": "string" }
        }
      }
    },
    "actual_duration_seconds": { "type": "number" },
    "feasibility_assessment": {
      "type": "object",
      "required": ["is_achievable", "min_achievable_duration_seconds", "explanation"],
      "additionalProperties": false,
      "properties": {
        "is_achievable":                   { "type": "boolean" },
        "min_achievable_duration_seconds": { "type": "number" },
        "explanation":                     { "type": "string" }
      }
    }
  }
}
```

`strict: true` in the `json_schema` wrapper enforces this at the OpenAI API level — no post-validation needed.

### Feasibility Handling

MiniMax and GPT-4o both contribute feasibility signals:
- **MiniMax `pushback`** — surfaces before the cut is generated; shown as a dismissible amber banner in Flutter so the user can adjust the brief before spending tokens
- **GPT-4o `is_achievable: false`** — GPT-4o always returns a best-effort cut list regardless; Next.js sets `feasibilityWarning: true` in the response
- Flutter shows the `explanation` and `minAchievableDurationSeconds` so the user can adjust target and re-POST to `/api/cut` without re-transcribing

### Long Transcript Token Budget

A 60-min transcript ≈ 15,000–18,000 tokens — well within GPT-4o's 128K context window. Chunking rarely needed in practice.

Chunking only triggers if transcript XML exceeds 100,000 tokens:
1. Divide into 30-min windows with 2-min overlap
2. Send each to GPT-4o with proportionally scaled target duration
3. Merge results; deduplicate overlap zone (prefer earlier window's selection)
4. Final reconciliation pass with global target

In practice not needed for any video under ~4 hours. Implement as a fallback with a `tiktoken` token-count threshold check.

### Environment Variables

```
OPENAI_API_KEY=sk-...          # Whisper + GPT-4o
MINIMAX_API_KEY=...             # MiniMax via OpenRouter
```

---

## 5. Data Models

All time fields are decimal seconds (float). FCPXML rational notation computed at export time.

### Project
| Field | Type | Notes |
|---|---|---|
| id | string | Firestore doc ID |
| ownerId | string | Firebase Auth UID |
| name | string | |
| createdAt / updatedAt | timestamp | |
| status | enum | uploading → extracting → transcribing → ready → error |
| videoFileName | string | Display only |
| videoLocalPath | string | Absolute path e.g. `/Users/alice/Movies/interview.mp4` — becomes `file:///Users/alice/Movies/interview.mp4` in FCPXML |
| audioStoragePath | string | GCS path for extracted WAV |
| durationSeconds | number | |
| frameRate | number | 23.976 / 24 / 25 / 29.97 / 30 |
| transcriptId | string or null | |
| latestCutListId | string or null | |
| errorMessage | string or null | |

### Transcript
| Field | Type | Notes |
|---|---|---|
| id | string | |
| projectId / ownerId | string | |
| createdAt | timestamp | |
| language | string | BCP-47 |
| totalDurationSeconds | number | |
| chunkCount | integer | |
| segments | array | [{segmentIndex, text, startTime, endTime, words: [{word, startTime, endTime, confidence}]}] |

### CutList
| Field | Type | Notes |
|---|---|---|
| id | string | |
| projectId / transcriptId / ownerId | string | |
| createdAt | timestamp | |
| targetDurationSeconds | number | |
| actualDurationSeconds | number | |
| feasibilityAssessment | object | {isAchievable, minAchievableDurationSeconds, explanation} |
| clips | Clip[] | Ordered array |
| exportHistory | array | [{format: "fcpxml", exportedAt}] |

### Clip
| Field | Type | Notes |
|---|---|---|
| clipIndex | integer | 0-based, determines playback order |
| srcIn | number | Seconds float |
| srcOut | number | Seconds float |
| durationSeconds | number | srcOut − srcIn |
| transcriptText | string | Words spoken in this clip |
| reason | string | Claude's editorial rationale |

---

## 6. Next.js API Routes

All routes require `Authorization: Bearer {firebaseIdToken}`. Middleware verifies via Firebase Admin SDK.

### POST /api/projects
Create Firestore Project document before upload.

**Request:** `{ name, videoFileName, videoLocalPath, frameRate }`
**Response:** `{ projectId, audioUploadPath }` (GCS path for WAV upload)

### POST /api/transcribe
Receive a WAV/MP3 file as `multipart/form-data`, call OpenAI Whisper, return a structured transcript with word-level timestamps.

**Request:** `multipart/form-data` — `file: File`, `frameRate: string` (default `"25"`)

**How it works:**
- Calls `openai.audio.transcriptions.create({ model: 'whisper-1', response_format: 'verbose_json', timestamp_granularities: ['word', 'segment'] })`
- For audio > 25 MB (Whisper's file limit): split into ≤ 25 MB segments client-side (ffmpeg.wasm) before upload, call the route per chunk, offset timestamps on reassembly
- Validates monotonically increasing `word.start` timestamps; returns a `monotonic: boolean` gate flag
- Maps raw Whisper segments/words into the Transcript data model; includes `startFrame`/`endFrame` per word at the given `frameRate`

**Response:**
```json
{
  "text": "...",
  "language": "en",
  "durationSeconds": 1823.4,
  "monotonic": true,
  "segments": [
    {
      "segmentIndex": 0,
      "text": "Welcome to...",
      "startTime": 0.0,
      "endTime": 4.2,
      "words": [
        { "word": "Welcome", "startTime": 0.0, "endTime": 0.6, "startFrame": 0, "endFrame": 15 }
      ]
    }
  ]
}
```

### POST /api/cut
Two-model pipeline: MiniMax refines the edit brief → GPT-4o generates the structured cut list.

**Request:**
```json
{
  "transcript": { "durationSeconds": 1823.4, "language": "en", "segments": [...] },
  "targetDurationSeconds": 300,
  "userIntent": "Keep the key arguments and drop the Q&A filler"
}
```
`targetDurationSeconds` is optional — if omitted, GPT-4o uses editorial judgment.
`userIntent` is optional — if omitted, the MiniMax step is skipped.

**How it works:**

**Step 1 — MiniMax intent analysis** (when `userIntent` is provided):
- Calls `minimax/minimax-m2.5` via OpenRouter at `temperature: 0.3, max_tokens: 300`
- Returns `{ instruction: string, pushback: string | null }`
- `pushback` is only non-null for truly impossible targets (longer than source, < 3% source length) or a completely directionless brief — never for aggressive-but-plausible cuts
- Markdown code fences stripped from response before `JSON.parse`

**Step 2 — GPT-4o cut list generation:**
- Model: `gpt-4o`, `temperature: 0.2`
- `response_format: { type: "json_schema", json_schema: { name: "cut_list", strict: true, schema: cutListSchema } }`
- System prompt: expert video editor with hard constraints (no invented content, chronological order, min 1s clips, cut past filler words)
- User prompt: target duration line + MiniMax editorial instruction + transcript XML (abbreviated `<w s="..." e="...">` attributes to minimise tokens)

**Response:**
```json
{
  "cutListId": "...",
  "clips": [...],
  "actualDurationSeconds": 298,
  "feasibilityAssessment": { "isAchievable": true, "minAchievableDurationSeconds": 210, "explanation": "..." },
  "feasibilityWarning": false,
  "pushback": null
}
```
Synchronous — GPT-4o responds in ~5–15 s for a 60-min transcript with `strict` JSON schema enforcement.

### POST /api/export
Generate FCPXML 1.9 server-side, return as JSON for Flutter to trigger browser download.

**Request:** `{ cutListId, format: "fcpxml" }`
**Response:** `{ content: string, filename: "supacut-export.fcpxml" }`

Flutter creates a Blob URL via JS interop and triggers `<a download>`.

### GET /api/projects/{projectId}/cut-lists
Fetch cut list history for editor sidebar.

**Response:** `{ cutLists: [{cutListId, createdAt, targetDurationSeconds, actualDurationSeconds, clipCount}] }`

---

## 7. JS Interop Bridge (Flutter ↔ ffmpeg.wasm)

### index.html Setup
Load before Flutter bootstrap; pin to exact versions:
```html
<script src="https://unpkg.com/@ffmpeg/ffmpeg@0.12.x/dist/umd/ffmpeg.js"></script>
<script src="https://unpkg.com/@ffmpeg/util@0.12.x/dist/umd/index.js"></script>
```
Self-host these in production — do not depend on unpkg.

### COOP/COEP Headers (required for SharedArrayBuffer)

**Firebase Hosting (`firebase.json`):**
```json
"headers": [{
  "source": "/**",
  "headers": [
    { "key": "Cross-Origin-Embedder-Policy", "value": "require-corp" },
    { "key": "Cross-Origin-Opener-Policy",   "value": "same-origin"  }
  ]
}]
```

**Local dev:** Serve `flutter build web` output via a local server with these headers, or configure `next.config.js` to serve Flutter's `build/web` as static assets.

**Auth popup conflict:** `signInWithPopup` is broken by COOP. Use `signInWithRedirect` everywhere.

**Alternative:** Single-threaded ffmpeg.wasm (no SharedArrayBuffer needed) — simpler deployment but slower extraction. Evaluate in Phase 0 spike based on benchmark times.

### FfmpegService Dart Interface

```
FfmpegService
  ├── Future<void> initialize()
  │     Loads WASM binary; emits loading progress via Stream<double>
  ├── Future<Uint8List> extractAudio(Uint8List videoBytes, {void Function(double)? onProgress})
  │     Writes video to ffmpeg virtual FS, runs audio extraction, returns WAV bytes
  ├── Future<double> getDuration(Uint8List videoBytes)
  │     Returns video duration in seconds
  ├── bool get isInitialized
  └── void dispose()
```

### Byte Passing (Dart ↔ JS)
Using `dart:js_interop` (Dart 3+):
1. Dart `Uint8List` → `.toJS` → JS `Uint8Array`
2. Pass to ffmpeg virtual FS write via `@JS()` external binding
3. Run ffmpeg command via `@JS()` external binding
4. Read output JS `Uint8Array` from virtual FS
5. JS `Uint8Array` → `.toDart` → Dart `Uint8List`

All `dart:js_interop` usage stays inside `FfmpegService`. No other Dart file touches JS interop.

### Progress Callbacks
ffmpeg.wasm fires `{ ratio: 0.0–1.0 }` events. Bridge: convert a Dart function to JS via `.toJS`, register as ffmpeg's progress handler, write ratio to a `StreamController<double>`. Flutter widgets listen to the stream for progress bar updates.

---

## 8. FCPXML 1.9 Export Specification

DaVinci Resolve import: **File > Import Timeline > Import AAF, EDL, XML** — supports FCPXML 1.9 (Resolve 17.4.2+) and 1.10 (Resolve 18+). Use 1.9 for maximum compatibility.

### Local Video Reference
The `<asset src>` attribute is an absolute `file://` URI built from `Project.videoLocalPath`:
```
src="file:///Users/alice/Movies/interview.mp4"
```
This path is captured from the Flutter file picker result and stored in Firestore at project creation. DaVinci Resolve uses it to relink automatically on import. If the file has moved, Resolve prompts the user to locate it.

### FCPXML 1.9 Structure

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE fcpxml>
<fcpxml version="1.9">
  <resources>
    <format id="r1"
            name="{formatName}"
            frameDuration="{frameDuration}"
            width="{width}"
            height="{height}" />
    <asset id="r2"
           name="{videoFileName}"
           src="file://{videoLocalPath}"
           start="0s"
           duration="{totalSourceDuration}"
           hasVideo="1"
           hasAudio="1" />
  </resources>
  <library>
    <event name="SupaCut Export">
      <project name="{projectName}">
        <sequence duration="{totalCutDuration}" format="r1">
          <spine>
            <!-- one <clip> per CutList clip, in clipIndex order -->
            <clip name="Clip {n}" ref="r2"
                  offset="{recordIn}"
                  start="{srcIn}"
                  duration="{clipDuration}" />
          </spine>
        </sequence>
      </project>
    </event>
  </library>
</fcpxml>
```

- `offset` = record in-point (cumulative sum of prior clip durations, starting at `0s`)
- `start` = `srcIn` expressed as rational time
- `duration` = `srcOut − srcIn` expressed as rational time

### Time Value Format (Rational Notation)

FCPXML requires `{frames}/{fps_denominator}s` format. Conversion:
```
frames = round(seconds * fps)
rational = "{frames}/{fps_denominator}s"
```

| Frame Rate | frameDuration | fps_denominator |
|---|---|---|
| 23.976 | `1001/24000s` | 24000 |
| 24 | `1/24s` | 24 |
| 25 | `1/25s` | 25 |
| 29.97 | `1001/30000s` | 30000 |
| 30 | `1/30s` | 30 |

Use `round()` not `floor()` — `floor()` causes cumulative drift over long timelines.

### Format Name Strings (must match Resolve exactly)

| Resolution + FPS | name attribute |
|---|---|
| 1080p23.976 | `FFVideoFormat1080p2398` |
| 1080p24 | `FFVideoFormat1080p24` |
| 1080p25 | `FFVideoFormat1080p25` |
| 1080p29.97 | `FFVideoFormat1080p2997` |
| 1080p30 | `FFVideoFormat1080p30` |

Width/height defaults to 1920×1080 if not detectable. Expose a project-setup screen for the user to confirm resolution and frame rate before transcription begins.

### Server-Side Generation
FCPXML is generated in `apps/api/src/lib/fcpxml-generator.ts` (Node.js string construction). Returned to Flutter as:
```json
{ "content": "<?xml version...", "filename": "supacut-export.fcpxml" }
```
Flutter triggers the browser download via a JS interop Blob URL + `<a download>` element.

---

## Critical Files

| File | Risk |
|---|---|
| `apps/web/web/index.html` | ffmpeg.wasm CDN scripts + COOP/COEP — entry point |
| `apps/web/lib/services/ffmpeg_service.dart` | Highest-risk: dart:js_interop complexity + SharedArrayBuffer |
| `apps/api/app/api/transcribe/route.ts` | Whisper chunk size limit (25 MB); timestamp offset errors corrupt every exported FCPXML |
| `apps/api/app/api/cut/route.ts` | Core value route; MiniMax + GPT-4o integration; prompt most likely to need iterative tuning |
| `apps/api/src/lib/fcpxml-generator.ts` | Rational time arithmetic bugs produce silently wrong timecodes |
| `firebase/firestore.rules` | Mistakes lock users out or expose all user data |
| `firebase/firebase.json` | COOP/COEP headers required for production Firebase Hosting |

---

## Verification Plan

1. **Phase 0 spikes** — all four gates pass (ffmpeg.wasm, Whisper timestamp merge + monotonic check, MiniMax JSON + GPT-4o strict schema × 10 runs, Resolve FCPXML import)
2. **Auth E2E** — Flutter → ID token → Next.js → Firestore R/W under security rules
3. **Extraction** — 30-min video → WAV in Firebase Storage → Firestore doc has correct paths
4. **Transcription** — 45-min audio → merged transcript, all timestamps monotonically increasing, `monotonic: true` in response
5. **Intent + cut list** — real edit brief → MiniMax pushback fires only for impossible targets; GPT-4o 60-min transcript + 10-min target → valid JSON, all times in range; feasibility warning fires on impossible target
6. **FCPXML import** — generated file imports into DaVinci Resolve 17 and 18; clips relink to local video via `file://` path automatically; timecodes verified correct at 23.976fps, 25fps, 29.97fps
