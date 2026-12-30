// node tests/transfer.mjs path/to/godot
import { createServer } from 'node:http';
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import { once } from 'node:events';
import assert from 'node:assert/strict';

const bytes = Buffer.alloc(10 * 1024 * 1024 + 119);
for (let i = 0; i < bytes.length; i++) bytes[i] = i % 251;
const hash = createHash('sha256').update(bytes).digest('hex');
const hits = new Map();
const server = createServer((req, res) => {
  const m = /^bytes=(\d+)-(\d+)$/.exec(req.headers.range || '');
  if (!m) return res.writeHead(400).end();
  const [, start, end] = m.map(Number);
  const path = req.url;
  const key = path + ':' + start;
  hits.set(key, (hits.get(key) || 0) + 1);
  if (path === '/reject') return res.writeHead(503).end();
  if (path === '/direct' && start === 524288) return res.destroy();
  if (path === '/whole') return res.writeHead(200).end(bytes);
  if (path === '/direct') return res.writeHead(302, {Location:'/cdn'}).end();
  const invalid = path === '/other' && start === 262144;
  setTimeout(() => {
    if (res.destroyed) return;
    res.writeHead(206, {
      'Content-Range': 'bytes ' + (invalid ? 0 : start) + '-' + end + '/' + bytes.length,
      'Content-Length': end - start + 1
    }).end(bytes.subarray(start, end + 1));
  }, start === 0 ? 30 : 160);
});
server.listen(0, '127.0.0.1');
await once(server,'listening');
const child = spawn(process.argv[2] || 'godot', [
  '--headless', '--path', 'game', '--script', '../tests/transfer.gd',
  '--', String(server.address().port), String(bytes.length), hash
], {stdio:'inherit', timeout:30000});
try {
  const [code] = await once(child, 'exit');
  assert.equal(code, 0);
  assert.equal(hits.get('/direct:0'), 1);
  assert.ok(hits.has('/cdn:262144') && hits.has('/other:524288'));
  console.log('PASS range redirects, failover and checkpoint reuse');
} finally {
  server.close();
  server.closeAllConnections();
}
