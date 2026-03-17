# SupaCut

Drop a long video, describe your edit in plain English, and get a ready-to-import cut list back in seconds — no upload, no cloud storage, your footage stays on your machine.

SupaCut extracts audio in the browser, transcribes it with OpenAI Whisper, and uses a two-model AI pipeline to select the best segments. The result is an **FCPXML file** you import directly into DaVinci Resolve or Final Cut Pro — your NLE opens it as a pre-cut timeline, already linked to your local video.

> **Browser requirement:** Chrome or Edge 92+. Safari and Firefox are not supported (SharedArrayBuffer restriction).

---

## Prerequisites

- **Chrome or Edge** 92+
- **Node.js** 20+
- An **OpenAI** API key (Whisper + GPT-4o) — [platform.openai.com/api-keys](https://platform.openai.com/api-keys)
- An **OpenRouter** API key (MiniMax) — [openrouter.ai/keys](https://openrouter.ai/keys)

> Flutter 3.8+ is only needed if you want to run `apps/web` (the extended Flutter UI).

---

## Setup

### 1. Clone the repo

```bash
git clone https://github.com/oscarmiranda90/supacut.git
cd supacut
```

### 2. Add your API keys

```bash
cp .env.example .env.local
```

Open `.env.local` and fill in your two keys:

```env
OPENAI_API_KEY=sk-...        # https://platform.openai.com/api-keys
MINIMAX_API_KEY=sk-or-...    # https://openrouter.ai/keys
```

`.env.local` is git-ignored and never committed.

### 3. Start

```bash
npm start
```

That's it. The browser opens automatically at `http://localhost:3001`.

`npm start` will:
- Check your Node.js version
- Validate your `.env.local` keys with a clear error if anything is missing
- Install API dependencies on the first run
- Start the API on `http://localhost:3000`
- Start the UI server on `http://localhost:3001` with the required COEP/COOP headers
- Open Chrome automatically

---

### Alternative: Flutter frontend

If you want to run the full Flutter UI (e.g. to contribute to the frontend), start the API first with `npm start`, then in a second terminal:

```bash
cd apps/web
flutter pub get
flutter run -d chrome
```

---

## How it works

1. **Drop a video** — Flutter Web reads the file locally; the video is never uploaded.
2. **Extract audio** — ffmpeg.wasm runs in the browser and extracts a WAV from the video.
3. **Transcribe** — The WAV is sent to your API server, which forwards it to OpenAI Whisper and returns word-level timestamps.
4. **Generate cut list** — A two-model pipeline builds a structured cut list:
   - **MiniMax** (`minimax-m2.5` via OpenRouter) — interprets your edit brief and flags impossible requests.
   - **GPT-4o** — selects segments from the transcript using strict JSON schema output.
5. **Export** — Download the FCPXML file and import it into DaVinci Resolve (*File > Import Timeline*) or Final Cut Pro. Clips relink to your local video automatically.

---

## Tech stack

| Layer | Technology |
|---|---|
| Frontend | Flutter Web (Dart), Riverpod, go_router |
| Video processing | ffmpeg.wasm (client-side, self-hosted) |
| Backend | Next.js 16 (Node.js, TypeScript) |
| Transcription | OpenAI Whisper (`whisper-1`) |
| AI cut list | MiniMax via OpenRouter + GPT-4o |
| Export | FCPXML 1.9 (DaVinci Resolve / Final Cut Pro) |

## Project structure

```
supacut/
├── apps/
│   ├── api/          # Next.js backend — transcription, cut list, FCPXML export
│   ├── html/         # Default frontend — single index.html, zero dependencies
│   └── web/          # Flutter frontend — full UI, for contributors
├── plans/            # Architecture & design documents
├── CONTRIBUTING.md
├── CODE_OF_CONDUCT.md
├── SECURITY.md
└── LICENSE
```

There are two frontends:

| | `apps/html` | `apps/web` |
|---|---|---|
| What it is | Single `index.html` | Flutter Web app |
| Setup | Open the file in Chrome | Install Flutter + build |
| Best for | Quickly using the tool | Contributing / extending the UI |

---

## Development workflow

Before pushing a branch, run the linters:

```bash
# API
cd apps/api && npm run lint

# Flutter (if you changed apps/web)
cd apps/web && flutter analyze
```

Both must pass before opening a pull request. See [CONTRIBUTING.md](CONTRIBUTING.md) for the full guide.

---

## Deploying

### API (Vercel)

```bash
cd apps/api
npx vercel deploy
```

Set `OPENAI_API_KEY` and `MINIMAX_API_KEY` in *Project Settings > Environment Variables* in the Vercel dashboard — never in the repo.

### HTML frontend (any static host)

Copy `apps/html/` to any static host. No build step.

ffmpeg.wasm requires SharedArrayBuffer, which only works when the host serves these two headers on **every** response. Without them the app will open but audio extraction will silently fail.

```
Cross-Origin-Embedder-Policy: require-corp
Cross-Origin-Opener-Policy: same-origin
```

**Netlify / Cloudflare Pages** — add a `_headers` file inside `apps/html/`:

```
/*
  Cross-Origin-Embedder-Policy: require-corp
  Cross-Origin-Opener-Policy: same-origin
```

**Firebase Hosting** — add to `firebase.json`:

```json
{
  "hosting": {
    "headers": [
      {
        "source": "**",
        "headers": [
          { "key": "Cross-Origin-Embedder-Policy", "value": "require-corp" },
          { "key": "Cross-Origin-Opener-Policy", "value": "same-origin" }
        ]
      }
    ]
  }
}
```

### Flutter frontend (optional)

```bash
cd apps/web
flutter build web --release --dart-define=API_BASE_URL=https://your-api.vercel.app
```

The built output is in `apps/web/build/web/`. Deploy it to the same hosts above with the same COEP/COOP headers.

### Advanced: model and URL overrides

These are optional. Only change them if you want to swap out the AI models or point MiniMax at a different OpenRouter-compatible endpoint.

| Variable | Default | Description |
|---|---|---|
| `WHISPER_MODEL` | `whisper-1` | Whisper model |
| `OPENAI_MODEL` | `gpt-4o` | GPT model for cut list |
| `MINIMAX_MODEL` | `minimax/minimax-m2.5` | MiniMax model |
| `OPENROUTER_BASE_URL` | `https://openrouter.ai/api/v1` | Use a different OpenRouter-compatible base URL |

Add any overrides to `apps/api/.env.local` (local) or your hosting provider's env settings (production).

---

## Security & privacy

- **Video files never leave your machine.** Only the extracted WAV audio is sent to the API for transcription.
- **Audio goes to your server, then to OpenAI.** If you self-host the API, audio passes through your own infrastructure. If you use a third-party deployment, it passes through theirs — choose accordingly.
- **The FCPXML export uses local `file://` paths**, so DaVinci Resolve relinks to your footage without any cloud upload.
- **API keys** live in `.env.local` (git-ignored) for local development and in your hosting provider's env settings for production.

See [SECURITY.md](SECURITY.md) to report a vulnerability.

---

## Contributing

Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.

---

## License

[MIT](LICENSE)
