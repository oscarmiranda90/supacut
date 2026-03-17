# Security Policy

## Supported versions

| Version | Supported |
|---------|-----------|
| `main` branch | Yes |

## Reporting a vulnerability

**Do not open a public GitHub issue for security vulnerabilities.**

Please report security issues by emailing the maintainer directly. Include:

- A description of the vulnerability
- Steps to reproduce it
- Potential impact
- Any suggested mitigations (optional)

You will receive an acknowledgement within 48 hours and a resolution timeline within 7 days.

## Scope

### In scope

- API route handlers (`apps/api/app/api/`)
- Environment variable handling and secrets management
- CORS configuration
- Input validation and sanitisation in API routes
- ffmpeg.wasm integration (client-side)

### Out of scope

- Vulnerabilities in third-party dependencies (report these upstream)
- Issues requiring physical access to the machine
- Social engineering attacks

## Security design notes

- **Video files never leave the user's machine.** Only the extracted WAV audio is sent to the API for transcription.
- **API keys are never stored in source code.** They live in `.env.local` (git-ignored) for local dev and in your hosting provider's environment variable settings for production.
- **The FCPXML export embeds local `file://` paths**, not any server URLs — footage stays local.
