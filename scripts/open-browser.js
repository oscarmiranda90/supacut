#!/usr/bin/env node
/**
 * Opens http://localhost:3001 in the default browser after a short delay
 * so the servers have time to start.
 */

const { exec } = require('child_process');

const URL     = 'http://localhost:3001';
const DELAY_MS = 2000;

setTimeout(() => {
  const cmd =
    process.platform === 'darwin' ? `open "${URL}"` :
    process.platform === 'win32'  ? `start "${URL}"` :
                                    `xdg-open "${URL}"`;
  exec(cmd);
  console.log(`  Opening ${URL} …`);
}, DELAY_MS);
