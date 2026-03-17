#!/usr/bin/env node
/**
 * Minimal static server for apps/html/.
 *
 * Sets Cross-Origin-Embedder-Policy and Cross-Origin-Opener-Policy on every
 * response — both headers are required for SharedArrayBuffer (ffmpeg.wasm).
 *
 * Usage: node scripts/serve-html.js [port]
 */

const http = require('http');
const fs   = require('fs');
const path = require('path');

const PORT    = parseInt(process.argv[2] || '3001', 10);
const HTML_DIR = path.resolve(__dirname, '../apps/html');

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.js':   'application/javascript; charset=utf-8',
  '.mjs':  'application/javascript; charset=utf-8',
  '.css':  'text/css; charset=utf-8',
  '.wasm': 'application/wasm',
  '.json': 'application/json; charset=utf-8',
  '.png':  'image/png',
  '.ico':  'image/x-icon',
  '.svg':  'image/svg+xml',
};

const COEP_HEADERS = {
  'Cross-Origin-Embedder-Policy': 'require-corp',
  'Cross-Origin-Opener-Policy':   'same-origin',
};

const server = http.createServer((req, res) => {
  // Strip query string and decode URI
  let urlPath = req.url.split('?')[0];
  try { urlPath = decodeURIComponent(urlPath); } catch (_) {}

  // Default to index.html
  if (urlPath === '/' || urlPath === '') urlPath = '/index.html';

  const filePath = path.join(HTML_DIR, urlPath);

  // Prevent path traversal
  if (!filePath.startsWith(HTML_DIR)) {
    res.writeHead(403, COEP_HEADERS);
    res.end('Forbidden');
    return;
  }

  fs.readFile(filePath, (err, data) => {
    if (err) {
      res.writeHead(404, COEP_HEADERS);
      res.end('Not found');
      return;
    }

    const ext      = path.extname(filePath).toLowerCase();
    const mimeType = MIME[ext] || 'application/octet-stream';

    res.writeHead(200, { 'Content-Type': mimeType, ...COEP_HEADERS });
    res.end(data);
  });
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`  SupaCut UI  →  http://localhost:${PORT}`);
});
