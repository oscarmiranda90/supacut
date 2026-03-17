/**
 * Environment variable validation.
 * Call this at the top of any route handler that needs API keys.
 * Throws a descriptive error at startup time rather than a cryptic 401 later.
 */

const REQUIRED = ['OPENAI_API_KEY', 'MINIMAX_API_KEY'] as const;

export function assertEnv(): void {
  const missing = REQUIRED.filter((key) => !process.env[key]);
  if (missing.length > 0) {
    throw new Error(
      `Missing required environment variables: ${missing.join(', ')}.\n` +
      'Copy apps/api/.env.example to apps/api/.env.local and fill in your keys.',
    );
  }
}
