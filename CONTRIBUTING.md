# Contributing to SupaCut

Thank you for taking the time to contribute. Here's everything you need to get started.

---

## Table of contents

- [Code of conduct](#code-of-conduct)
- [How to report a bug](#how-to-report-a-bug)
- [How to request a feature](#how-to-request-a-feature)
- [Development setup](#development-setup)
- [Making a pull request](#making-a-pull-request)
- [Coding conventions](#coding-conventions)
- [Commit style](#commit-style)

---

## Code of conduct

This project follows the [Contributor Covenant](CODE_OF_CONDUCT.md). By participating you agree to abide by its terms.

---

## How to report a bug

1. Search [existing issues](../../issues) first — someone may have already reported it.
2. Open a **Bug report** using the issue template.
3. Include:
   - OS and browser version
   - Steps to reproduce (minimal, if possible)
   - What you expected vs what happened
   - Console output / screenshots if relevant

**Security vulnerabilities:** do not open a public issue. Read [SECURITY.md](SECURITY.md) instead.

---

## How to request a feature

Open a **Feature request** using the issue template. Describe the problem you are trying to solve, not just the solution — it helps us understand the context.

---

## Development setup

### Prerequisites

| Tool | Version |
|---|---|
| Node.js | 20+ |
| Flutter | 3.8+ (web enabled) |
| Dart | 3.0+ |

### 1. Fork and clone

```bash
git clone https://github.com/<your-username>/supacut.git
cd supacut
```

### 2. Set up the API

```bash
cd apps/api
cp .env.example .env.local   # fill in your API keys
npm install
npm run dev                   # runs on http://localhost:3000
```

### 3. Set up the Flutter app

```bash
cd apps/web
flutter pub get
flutter run -d chrome
```

The Flutter app connects to the API via `API_BASE_URL` (defaults to `http://localhost:3000`). To point at a different host:

```bash
flutter run -d chrome --dart-define=API_BASE_URL=https://your-api.example.com
```

---

## Making a pull request

1. Create a branch from `main`:
   ```bash
   git checkout -b feat/my-feature
   ```
2. Make your changes — keep them focused on a single concern.
3. Run the linters before pushing:
   ```bash
   # API
   cd apps/api && npm run lint

   # Flutter
   cd apps/web && flutter analyze
   ```
4. Open a PR against `main`. Fill in the PR template.
5. A maintainer will review within a few days.

### PR checklist

- [ ] The branch is up to date with `main`
- [ ] `npm run lint` passes (API)
- [ ] `flutter analyze` passes (Flutter)
- [ ] New behaviour is covered by tests (if applicable)
- [ ] `.env.example` is updated if new env vars are added
- [ ] Documentation is updated if the public interface changes

---

## Coding conventions

### TypeScript (apps/api)

- Strict mode is on — no implicit `any`.
- Keep route handlers thin; extract logic into helper functions.
- Error responses always return `{ error: string }` JSON.
- All routes must handle `OPTIONS` for CORS preflight.

### Dart (apps/web)

- Follow the [Effective Dart](https://dart.dev/guides/language/effective-dart) style guide.
- State lives in Riverpod providers — do not use `setState` outside of `StatefulWidget` leaf nodes.
- Services (`lib/services/`) must never import Flutter widgets.
- All `@JS()` interop stays inside `ffmpeg_service.dart`.

---

## Commit style

We use [Conventional Commits](https://www.conventionalcommits.org/):

```
feat: add frame rate selector to project setup
fix: remove progress callback after audio extraction
docs: add deployment guide to README
chore: bump openai to 6.30.0
```

Types: `feat`, `fix`, `docs`, `chore`, `refactor`, `test`, `perf`.

Scope is optional but helpful: `feat(api): …`, `fix(web): …`.
