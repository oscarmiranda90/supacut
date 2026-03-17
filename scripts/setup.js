#!/usr/bin/env node
/**
 * Pre-start checks. Runs before servers launch.
 *
 * 1. Checks Node.js version (20+)
 * 2. Checks .env.local exists and has required keys
 * 3. Copies .env.local to apps/api/.env.local if not already there
 * 4. Runs npm install in apps/api if node_modules is missing
 */

const fs   = require('fs');
const path = require('path');
const { execSync } = require('child_process');

const ROOT    = path.resolve(__dirname, '..');
const ENV_SRC = path.join(ROOT, '.env.local');
const ENV_DST = path.join(ROOT, 'apps', 'api', '.env.local');

// ── Colours ────────────────────────────────────────────────────────────────
const red    = (s) => `\x1b[31m${s}\x1b[0m`;
const yellow = (s) => `\x1b[33m${s}\x1b[0m`;
const green  = (s) => `\x1b[32m${s}\x1b[0m`;
const bold   = (s) => `\x1b[1m${s}\x1b[0m`;

function fail(msg) {
  console.error('\n' + red('✖ ' + msg) + '\n');
  process.exit(1);
}

function warn(msg) {
  console.warn(yellow('⚠ ' + msg));
}

function ok(msg) {
  console.log(green('✔ ') + msg);
}

console.log('\n' + bold('SupaCut — pre-start checks') + '\n');

// ── 1. Node version ────────────────────────────────────────────────────────
const [major] = process.versions.node.split('.').map(Number);
if (major < 20) {
  fail(`Node.js 20+ is required. You have ${process.version}.\nInstall it from https://nodejs.org`);
}
ok(`Node.js ${process.version}`);

// ── 2. .env.local exists ───────────────────────────────────────────────────
if (!fs.existsSync(ENV_SRC)) {
  // Check if it's in apps/api instead (legacy location)
  if (fs.existsSync(ENV_DST)) {
    warn('.env.local found in apps/api/ — copying to repo root for convenience.');
    fs.copyFileSync(ENV_DST, ENV_SRC);
  } else {
    console.error(red('\n✖ .env.local not found.\n'));
    console.error('  Create it by running:\n');
    console.error(bold('    cp .env.example .env.local'));
    console.error('\n  Then open .env.local and fill in your API keys:\n');
    console.error('    OPENAI_API_KEY=sk-...      # https://platform.openai.com/api-keys');
    console.error('    MINIMAX_API_KEY=sk-or-...  # https://openrouter.ai/keys\n');
    process.exit(1);
  }
}
ok('.env.local found');

// ── 3. Required keys present ───────────────────────────────────────────────
const envContent = fs.readFileSync(ENV_SRC, 'utf8');

const REQUIRED_KEYS = ['OPENAI_API_KEY', 'MINIMAX_API_KEY'];
const missing = REQUIRED_KEYS.filter((key) => {
  const match = envContent.match(new RegExp(`^${key}=(.+)$`, 'm'));
  return !match || match[1].trim() === '' || match[1].startsWith('sk-...');
});

if (missing.length > 0) {
  console.error(red(`\n✖ Missing or unfilled keys in .env.local: ${missing.join(', ')}\n`));
  console.error('  Open .env.local and replace the placeholders with your real keys:\n');
  if (missing.includes('OPENAI_API_KEY')) {
    console.error('    OPENAI_API_KEY=sk-...   →  https://platform.openai.com/api-keys');
  }
  if (missing.includes('MINIMAX_API_KEY')) {
    console.error('    MINIMAX_API_KEY=sk-or-... →  https://openrouter.ai/keys');
  }
  console.error();
  process.exit(1);
}
ok('API keys look good');

// ── 4. Sync .env.local to apps/api/ ───────────────────────────────────────
fs.copyFileSync(ENV_SRC, ENV_DST);
ok('Synced .env.local → apps/api/.env.local');

// ── 5. Install API deps if needed ──────────────────────────────────────────
const apiModules = path.join(ROOT, 'apps', 'api', 'node_modules');
if (!fs.existsSync(apiModules)) {
  console.log(yellow('\n  Installing API dependencies (first run only)…\n'));
  execSync('npm install', { cwd: path.join(ROOT, 'apps', 'api'), stdio: 'inherit' });
}
ok('API dependencies ready');

console.log('\n' + green('All checks passed — starting SupaCut…') + '\n');
