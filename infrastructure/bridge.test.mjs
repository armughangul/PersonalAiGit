import test from 'node:test';
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {request} from 'node:https';
import {once} from 'node:events';
import {createHash} from 'node:crypto';
import {readFile, stat} from 'node:fs/promises';
import {mkdtempDisposableSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {startBridge, validPrivateInterface} from './bridge.mjs';

test('loopback bridge authenticates, pins a fresh certificate and refuses cloud, traversal and non-API paths', async t => {
  for (const ip of ['0.0.0.0', '127.0.0.1', '203.0.113.42', '::', 'localhost'])
    assert.equal(validPrivateInterface(ip), false);
  const scratch = mkdtempDisposableSync(join(tmpdir(), 'livora-lab-'));
  let hits = 0;
  const upstream = createServer((req, res) => {
    hits++;
    assert.ok(
      !req.headers['x-livora-lab'] && req.headers['x-livora-lab-only'] === '1',
    );
    assert.equal(req.url, '/api/v1/sync/pull?cursor=0');
    res.end('ok');
  });
  t.after(() => {
    upstream.close();
    upstream.closeAllConnections();
    scratch.remove();
  });
  upstream.listen(0, '127.0.0.1');
  await once(upstream, 'listening');
  const bridge = await startBridge({
    ip: '127.0.0.1',
    port: 0,
    testPort: upstream.address().port,
    testDirectory: scratch.path,
  });
  const config = join(scratch.path, 'bridge.json');
  try {
    const {origin, pin, token} = JSON.parse(await readFile(config, 'utf8'));
    assert.equal((await stat(config)).mode & 0o777, 0o600);
    assert.ok(token.length >= 60);
    const get = (path, key = token) =>
      new Promise((resolve, reject) => {
        const req = request(
          {
            hostname: '127.0.0.1',
            port: new URL(origin).port,
            path,
            agent: false,
            ca: bridge.cert,
            headers: {'X-Livora-Lab': key},
          },
          res => {
            assert.equal(
              createHash('sha256')
                .update(res.socket.getPeerCertificate().raw)
                .digest('base64'),
              pin,
            );
            res.resume();
            resolve(res.statusCode);
          },
        );
        req.on('error', reject);
        req.end();
      });
    assert.equal(await get('/api/v1/health', 'invalid'), 401);
    for (const path of [
      '/api/v1/ai/chat',
      '/api/v1/AI/chat',
      '/api/v1/sync/../ai/chat',
      '/api/v1/sync/%2e%2e/ai/chat',
      '/api/v1/ai/extract-expenses',
      '/other',
    ])
      assert.equal(await get(path), 403);
    assert.equal(await get('/api/v1/sync/pull?cursor=0'), 200);
    assert.equal(hits, 1);
  } finally {
    await bridge.close();
    upstream.close();
    upstream.closeAllConnections();
    await assert.rejects(stat(config), {code: 'ENOENT'});
  }
});
