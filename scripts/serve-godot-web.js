'use strict';

const fs = require('node:fs');
const http = require('node:http');
const path = require('node:path');

const PROJECT_ROOT = path.resolve(process.cwd());
const GODOT_EXPORT_ROOT = path.resolve(PROJECT_ROOT, 'build', 'godot');
const HOST = '127.0.0.1';
const PORT = 4173;
const DOOR_SOUND_URL = '/godot/door-keys.wav';
const ROOT_GODOT_FILES = new Set([
  '/godot/nullroom_godot_host.js','/godot/furniture-editor.js',
  '/godot/nullroom_events.css','/godot/nullroom_story.css','/godot/nullroom_text_preview.js',
  '/godot/dialogue-ui/dialogue_backdrop.webp','/godot/dialogue-ui/speaker_ribbon.png'
]);

const CONTENT_TYPES = new Map([
  ['.html', 'text/html; charset=utf-8'],
  ['.js', 'text/javascript; charset=utf-8'],
  ['.wasm', 'application/wasm'],
  ['.pck', 'application/octet-stream'],
  ['.json', 'application/json; charset=utf-8'],
  ['.css', 'text/css; charset=utf-8'],
  ['.png', 'image/png'],
  ['.jpg', 'image/jpeg'],
  ['.jpeg', 'image/jpeg'],
  ['.webp', 'image/webp'],
  ['.gif', 'image/gif'],
  ['.svg', 'image/svg+xml'],
  ['.mp4', 'video/mp4'],
  ['.wav', 'audio/wav'],
  ['.ogg', 'audio/ogg'],
  ['.ttf', 'font/ttf'],
  ['.woff', 'font/woff'],
  ['.woff2', 'font/woff2'],
  ['.ico', 'image/x-icon']
]);

function send(res, status, message) {
  res.writeHead(status, {
    'Content-Type': 'text/plain; charset=utf-8',
    'Cache-Control': 'no-store',
    'X-Content-Type-Options': 'nosniff'
  });
  res.end(message);
}

function resolveRequestPath(pathname) {
  if (pathname === '/bell/' || pathname === '/bell') return path.resolve(PROJECT_ROOT, 'bell/index.html');
  if (pathname === '/') return path.resolve(PROJECT_ROOT, 'index.html');
  // GitHub Pages resolves directory URLs to index.html automatically.
  // Mirror that behavior locally so top-level /godot/ visits can execute
  // the export's title-shell redirect exactly as they do after deployment.
  if (pathname === '/godot' || pathname === '/godot/') {
    return path.resolve(GODOT_EXPORT_ROOT, 'index.html');
  }

  // The parent room loads its bridge script from the repository, while
  // generated Godot engine files must come from the fresh CI export.
  if (pathname === DOOR_SOUND_URL) return path.resolve(PROJECT_ROOT, '.github/workflows/Audio/BedroomFoley/door_lock.wav');
  if (ROOT_GODOT_FILES.has(pathname)) return path.resolve(PROJECT_ROOT, '.' + pathname);
  if (pathname === '/tools/text-editor/') return path.resolve(PROJECT_ROOT, 'tools/text-editor/index.html');
  if (pathname.startsWith('/godot/')) {
    return path.resolve(GODOT_EXPORT_ROOT, '.' + pathname.slice('/godot'.length));
  }
  return path.resolve(PROJECT_ROOT, '.' + pathname);
}

function isWithin(base, candidate) {
  return candidate === base || candidate.startsWith(base + path.sep);
}

const server = http.createServer((req, res) => {
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    send(res, 405, 'Method not allowed');
    return;
  }

  let pathname;
  try {
    pathname = decodeURIComponent(new URL(req.url, 'http://' + HOST + ':' + PORT).pathname);
  } catch {
    send(res, 400, 'Invalid request path');
    return;
  }

  const filePath = resolveRequestPath(pathname);
  const allowed =
    ((pathname === DOOR_SOUND_URL || ROOT_GODOT_FILES.has(pathname)) && isWithin(PROJECT_ROOT, filePath)) ||
    (pathname.startsWith('/godot/') && isWithin(GODOT_EXPORT_ROOT, filePath)) ||
    (!pathname.startsWith('/godot/') && isWithin(PROJECT_ROOT, filePath));
  if (!allowed) {
    send(res, 403, 'Forbidden');
    return;
  }

  fs.stat(filePath, (statError, stat) => {
    if (statError || !stat.isFile()) {
      send(res, 404, 'Not found');
      return;
    }

    const headers = {
      'Content-Type': CONTENT_TYPES.get(path.extname(filePath).toLowerCase()) || 'application/octet-stream',
      'Content-Length': stat.size,
      'Cache-Control': 'no-store',
      'X-Content-Type-Options': 'nosniff'
    };
    res.writeHead(200, headers);
    if (req.method === 'HEAD') {
      res.end();
      return;
    }

    const stream = fs.createReadStream(filePath);
    stream.on('error', () => {
      if (!res.headersSent) send(res, 500, 'Unable to read file');
      else res.destroy();
    });
    stream.pipe(res);
  });
});

server.on('error', error => {
  console.error('Godot Web test server failed:', error);
  process.exitCode = 1;
});

server.listen(PORT, HOST, () => {
  console.log('Serving project + build/godot at http://' + HOST + ':' + PORT);
});
