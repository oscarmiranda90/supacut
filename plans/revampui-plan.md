# Plan: SupaCut UI & Flow Revamp

**Stack decisions:**
- Frontend: Flutter only — redesign existing Flutter web app to match lovable.dev/shadcn aesthetic
- Backend: No new DB — local Riverpod state + shared_preferences for persistence
- Background processing: API-side in-memory job queue + client polling by job ID
- Messages button: Placeholder only for now

---

## Subplan 1 — UI Redesign (Flutter only, no logic changes)

### Phase 1A — Design System & Packages *(foundation for everything else)*
1. Add to `apps/web/pubspec.yaml`: `go_router`, `google_fonts`, `flutter_animate`, `animated_text_kit`, `shared_preferences`
2. Create `lib/core/theme/app_theme.dart` — dark theme: bg `#0A0A0F`, accent `#7C3AED` (electric purple), glass borders, blur
3. Create `lib/core/theme/app_text_styles.dart` — Inter font hierarchy via `google_fonts`
4. Create 3 shared widgets:
   - `lib/presentation/widgets/glass_card.dart` — glassmorphism container (frosted blur + semi-transparent border)
   - `lib/presentation/widgets/glow_input.dart` — text field with outer purple glow on focus (shadcn style)
   - `lib/presentation/widgets/gradient_button.dart` — filled gradient CTA + ghost/outlined variant

### Phase 1B — Routing *(parallel with 1A)*
1. Create `lib/app.dart` with GoRouter — routes:
   - `/` → landing page
   - `/app` → shell (nested)
   - `/app/dashboard`
   - `/app/library`
   - `/app/billing`
   - `/app/settings`
   - `/app/project/:id`
   - `/app/project/:id/preview`
2. Update `lib/main.dart` to use the new `App` widget instead of `HomePage`

### Phase 1C — Landing Page *(depends on 1A, 1B)*
Create `lib/presentation/pages/landing_page.dart`:
- Animated mesh gradient background (indigo → purple → dark)
- "SupaCut" wordmark + tagline: *"AI-powered rough cuts. Instantly."*
- **"Start Supacutting"** — gradient button → `/app/dashboard`
- **"About"** — ghost button → placeholder modal
- Subtle noise overlay for texture depth

### Phase 1D — App Shell *(depends on 1A, 1B)*
1. Create `lib/presentation/pages/app_shell_page.dart` — scaffold with fixed left nav + top bar + routed content area
2. Create `lib/presentation/widgets/side_nav.dart` — logo + nav items: **Dashboard, Library, Billing, Settings** with active-state glow highlight
3. Create `lib/presentation/widgets/top_bar.dart`:
   - Left: project picker dropdown (current project name, chevron)
   - Right: notification bell square button (with unread badge) + messages square button (placeholder)

### Phase 1E — Dashboard Page *(depends on 1D)*
1. Create `lib/presentation/pages/dashboard_page.dart`:
   - **Empty state:** centered glass card with "+" icon + "Create your first project" CTA button
   - **Populated state:** grid of project cards (blurred thumbnail, name, status chip, description preview)
2. Create `lib/presentation/widgets/create_project_dialog.dart`:
   - File picker (existing JS interop) → video file selection
   - Glow name input (required), optional description textarea
   - "Create Project" gradient button

### Phase 1F — Processing / Loading Page *(depends on 1D)*
Create `lib/presentation/pages/processing_page.dart`:
- Blurred video thumbnail as full-bleed background
- Gradient progress ring (indeterminate, animated stroke)
- Animated cycling text via `animated_text_kit`:
  - *"Listening to your video..."*
  - *"Mapping every word..."*
  - *"Building your timeline..."*
  - *"Polishing the details..."*
  - *"Almost there..."*
- Subtle subtitle: *"Processing continues if you navigate away"*

### Phase 1G — Project Detail Page *(depends on 1D)*
Create `lib/presentation/pages/project_detail_page.dart`:
- Top glass card: video thumbnail (blurred dark overlay) + project name + description
- Full-width `glow_input` prompt field with placeholder:
  *"Tell me what to keep — e.g. I'm making a video about my startup, highlight the best parts and cut the dead space"*
- Animated shimmer "Enter" send button with arrow icon
- Post-generation section: N clips selected, total duration, "Review Clips →" CTA

### Phase 1H — Notification UI *(depends on 1D)*
1. Create `lib/presentation/widgets/notification_panel.dart` — slide-in overlay panel (flutter_animate), list of notification items with timestamp + message
2. Update `top_bar.dart` bell to toggle panel + show unread count badge
3. Toast overlay — slide-in from top-right on new notification arrival

### Phase 1I — Preview Page Restyle *(depends on 1A)*
1. Apply new dark theme (glass cards, purple accents, gradient buttons) to existing `preview_page.dart`
2. Wrap in app shell — sidebar stays visible when on preview route

---

## Subplan 2 — Logic & Background Processing

### Phase 2A — Data Models *(no dependencies)*
1. Create `lib/data/models/project_model.dart`:
   ```dart
   enum ProjectStatus {
     idle, extractingAudio, transcribing, ready,
     generatingCutList, cutListReady, error
   }

   class Project {
     final String id;
     final String name;
     final String? description;
     final String videoFileName;
     final String videoObjectUrl;
     final ProjectStatus status;
     final DateTime createdAt;
     final Map<String, dynamic>? transcriptData;
     final Map<String, dynamic>? cutListData;
     final String? jobId;
     final String? errorMessage;
   }
   ```
2. Create `lib/data/models/notification_model.dart`:
   ```dart
   class AppNotification {
     final String id;
     final String message;
     final String? projectId;
     final DateTime timestamp;
     final bool isRead;
   }
   ```

### Phase 2B — Project Provider *(depends on 2A)*
Create `lib/presentation/providers/project_provider.dart`:
- `projectsProvider` — `AsyncNotifier<List<Project>>`, persists list (excluding binary blobs) to `shared_preferences`
- Methods: `createProject(name, desc)`, `updateProjectStatus(id, status)`, `setTranscript(id, data)`, `setCutList(id, data)`, `setJobId(id, jobId)`, `setError(id, message)`
- `activeProjectIdProvider` — `StateProvider<String?>` — drives top bar project picker

### Phase 2C — Notification Provider *(depends on 2A)*
Create `lib/presentation/providers/notification_provider.dart`:
- `notificationsProvider` — `AsyncNotifier<List<AppNotification>>`
- Methods: `addNotification(message, projectId)`, `markRead(id)`, `markAllRead()`
- Computed: `unreadCountProvider` — drives bell badge
- Persists to `shared_preferences`

### Phase 2D — Rewire Existing Providers to Project Context *(depends on 2B, 2C)*
1. `ffmpeg_provider.dart` — accept `projectId`, call `updateProjectStatus` on each transition (`idle → extractingAudio → transcribing`)
2. `transcribe_provider.dart` — accept `projectId`, store transcript via `setTranscript`, fire `addNotification("Hey! Your video is ready to edit", projectId)` on completion, update status to `ready`
3. `cut_list_provider.dart` — accept `projectId`, store cut list via `setCutList`, fire `addNotification("Your cut list is ready — time to review!", projectId)` on completion, update status to `cutListReady`

### Phase 2E — API Background Job System *(no Flutter dependencies)*
1. Create `apps/api/app/api/jobs/route.ts` (POST):
   - Accepts `{ type: 'transcribe' | 'cut', payload: {...} }`
   - Creates UUID job entry in `Map<string, Job>` with status `queued`
   - Starts `Promise`-based async work (calls existing transcribe/cut logic)
   - Returns `{ jobId }` immediately — client does not wait
2. Create `apps/api/app/api/jobs/[id]/route.ts` (GET):
   - Returns `{ status: 'queued' | 'processing' | 'done' | 'error', result?: any, error?: string }`
   - Client polls every 3 seconds until `done` or `error`

### Phase 2F — Flutter Job Polling Service *(depends on 2D, 2E)*
Create `lib/services/job_polling_service.dart`:
- `startPolling(jobId, projectId, onComplete, onError)` — `Timer.periodic` every 3s
- Calls `GET /api/jobs/{jobId}`; on `done` → calls `onComplete(result)` and cancels timer
- On `error` → calls `onError(message)` and cancels timer
- `cancelPolling(jobId)` — cancels running timer (called when project unloaded)
- Polling survives page navigation (singleton service)

### Phase 2G — Navigation & Flow Wiring *(depends on all above)*
1. "Create Project" submit → `createProject()` → start ffmpeg extraction → `context.go('/app/project/$id/processing')`
2. Transcription done → status → `ready` → notification added → Processing page auto-navigates to `/app/project/$id`
3. Notification bell tap → `notificationPanel` opens; tapping a notification → `context.go('/app/project/$projectId')`
4. Project detail prompt submit → `generateCutList(projectId, prompt)` → status → `generatingCutList` → show inline loading
5. Cut list done → status → `cutListReady` → notification + "Review Clips →" button appears
6. "Review Clips" → `context.go('/app/project/$id/preview')`

---

## Verification Checklist

1. Landing page hero renders: gradient background, wordmark, "Start Supacutting" + "About" buttons visible
2. "Start Supacutting" → `/app/dashboard` with sidebar + top bar visible
3. Dashboard empty state → "Create Project" dialog opens → pick video + enter name → project card appears
4. Processing page shows animated text cycle; navigate to Dashboard and back → shows still-processing state
5. Notification bell badge increments when transcription completes; toast slides in
6. Project detail opens: thumbnail card + glow prompt input visible
7. Entering prompt + pressing enter → triggers cut list generation (loading state shown)
8. Second notification fires when cut list is ready; "Review Clips" button appears
9. "Review Clips" → preview page with new dark theme applied, sidebar still visible

---

## Files Modified (existing)

| File | Change |
|---|---|
| `apps/web/pubspec.yaml` | Add 5 packages |
| `apps/web/lib/main.dart` | Point to new `App` widget |
| `apps/web/lib/presentation/pages/preview_page.dart` | Apply new theme + shell wrap |
| `apps/web/lib/presentation/providers/ffmpeg_provider.dart` | Project-aware + status callbacks |
| `apps/web/lib/presentation/providers/transcribe_provider.dart` | Project-aware + notification trigger |
| `apps/web/lib/presentation/providers/cut_list_provider.dart` | Project-aware + notification trigger |
| `apps/api/app/api/transcribe/route.ts` | Hook into job system (optional Phase 2E refactor) |
| `apps/api/app/api/cut/route.ts` | Hook into job system (optional Phase 2E refactor) |

## New Files Created (Subplan 1)

- `lib/app.dart`
- `lib/core/theme/app_theme.dart`
- `lib/core/theme/app_text_styles.dart`
- `lib/presentation/pages/landing_page.dart`
- `lib/presentation/pages/app_shell_page.dart`
- `lib/presentation/pages/dashboard_page.dart`
- `lib/presentation/pages/processing_page.dart`
- `lib/presentation/pages/project_detail_page.dart`
- `lib/presentation/widgets/glass_card.dart`
- `lib/presentation/widgets/glow_input.dart`
- `lib/presentation/widgets/gradient_button.dart`
- `lib/presentation/widgets/side_nav.dart`
- `lib/presentation/widgets/top_bar.dart`
- `lib/presentation/widgets/create_project_dialog.dart`
- `lib/presentation/widgets/notification_panel.dart`

## New Files Created (Subplan 2)

- `lib/data/models/project_model.dart`
- `lib/data/models/notification_model.dart`
- `lib/presentation/providers/project_provider.dart`
- `lib/presentation/providers/notification_provider.dart`
- `lib/services/job_polling_service.dart`
- `apps/api/app/api/jobs/route.ts`
- `apps/api/app/api/jobs/[id]/route.ts`

---

## Recommended Execution Order

Subplan 1: **1A → 1B** (parallel) **→ 1C → 1D → 1E → 1F → 1G → 1H → 1I**
Subplan 2: **2A → 2B → 2C → 2D → 2E → 2F → 2G**

Each phase produces a visible, testable result before advancing. Subplan 2 can begin in parallel with Subplan 1 phases 1F onward.
