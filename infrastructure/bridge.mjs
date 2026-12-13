// A short-lived, explicitly configured HTTPS laboratory endpoint for one debug device.
import {
  randomBytes,
  timingSafeEqual,
  X509Certificate,
  createHash,
} from 'node:crypto';
import {
  mkdir,
  mkdtemp,
  readFile,
  writeFile,
  unlink,
  rmdir,
} from 'node:fs/promises';
import {createServer} from 'node:https';
import {request} from 'node:http';
import {networkInterfaces} from 'node:os';
import {isIPv4} from 'node:net';
import {once} from 'node:events';
import {parseArgs} from 'node:util';
import {spawnSync} from 'node:child_process';
import {fileURLToPath, pathToFileURL} from 'node:url';
import {join} from 'node:path';

const base = fileURLToPath(new URL('../.local/', import.meta.url));
const paths =
  /^\/api\/v1\/(?:auth|users|sync|analytics|health|defaults|openapi\.json|profiles|preferences|accounts|incomes|salary-cycles|salaries|transactions|transaction-entries|categories|transaction-tags|transfers|budgets|budget-allocations|recurring-bills|subscriptions|savings-goals|goal-contributions|debts|debt-payments|receivables|financial-snapshots|financial-score-history|investment-watchlists|financial-scenarios|tasks|task-lists|focus-sessions|reminder-settings|notification-preferences)(?:\/[\w-]+)*\/?$/;
export function validPrivateInterface(ip) {
  return (
    isIPv4(ip) &&
    /^(?:10\.|192\.168\.|172\.(?:1[6-9]|2\d|3[01])\.)/.test(ip) &&
    Object.values(networkInterfaces())
      .flat()
      .some(adapter => adapter && !adapter.internal && adapter.address === ip)
  );
}

export async function startBridge({ip, port = 3443, testDirectory, testPort}) {
  const test =
    ip === '127.0.0.1' && Boolean(testDirectory) && Number.isInteger(testPort);
  if (!test && !validPrivateInterface(ip))
    throw new Error('Choose one local private interface');
  if (!Number.isInteger(port) || port < (test ? 0 : 1024) || port > 65535)
    throw new Error('Invalid port');
  const location = test ? testDirectory : base;
  await mkdir(location, {recursive: true, mode: 0o700});
  const config = join(location, 'bridge.json');
  const folder = await mkdtemp(join(location, 'lab-'));
  const keyFile = join(folder, 'key.pem'),
    certFile = join(folder, 'cert.pem');
  let written = false;
  const cleanup = async () => {
    const files = [keyFile, certFile];
    if (written) files.push(config);
    for (const path of files) await unlink(path).catch(() => {});
    await rmdir(folder).catch(() => {});
  };
  let server;
  try {
    const generated = spawnSync(
      'openssl',
      [
        'req',
        '-x509',
        '-newkey',
        'rsa:2048',
        '-nodes',
        '-days',
        '1',
        '-sha256',
        '-keyout',
        keyFile,
        '-out',
        certFile,
        '-subj',
        '/CN=LIVORA Development',
        '-addext',
        'subjectAltName=IP:' + ip,
        '-addext',
        'extendedKeyUsage=serverAuth',
        '-addext',
        'basicConstraints=critical,CA:FALSE',
      ],
      {stdio: 'ignore'},
    );
    if (generated.status !== 0)
      throw new Error('Certificate generation failed');
    const cert = await readFile(certFile),
      key = await readFile(keyFile);
    const pin = createHash('sha256')
      .update(new X509Certificate(cert).raw)
      .digest('base64');
    const token = randomBytes(48).toString('base64url');
    const expected = Buffer.from(token);
    server = createServer(
      {
        cert,
        key,
        minVersion: 'TLSv1.2',
        requestTimeout: 15000,
        headersTimeout: 8000,
      },
      (req, res) => {
        const deny = status => {
          res.writeHead(status, {
            'cache-control': 'no-store',
            connection: 'close',
          });
          res.end();
        };
        const supplied = Buffer.from(String(req.headers['x-livora-lab'] ?? ''));
        if (
          supplied.length !== expected.length ||
          !timingSafeEqual(supplied, expected)
        )
          return deny(401);
        if (
          !['GET', 'POST', 'DELETE', 'PATCH'].includes(req.method) ||
          !paths.test(req.url.split('?')[0])
        )
          return deny(403);
        const headers = {'x-livora-lab-only': '1'};
        for (const name of [
          'authorization',
          'content-type',
          'accept',
          'content-length',
        ]) {
          if (req.headers[name]) headers[name] = req.headers[name];
        }
        const proxy = request(
          {
            hostname: '127.0.0.1',
            port: test ? testPort : 3000,
            path: req.url,
            method: req.method,
            headers,
            timeout: 16000,
          },
          upstream => {
            const responseHeaders = {'cache-control': 'no-store'};
            for (const name of [
              'content-type',
              'x-request-id',
              'retry-after',
            ]) {
              if (upstream.headers[name])
                responseHeaders[name] = upstream.headers[name];
            }
            res.writeHead(upstream.statusCode ?? 502, responseHeaders);
            upstream.on('error', () => res.destroy());
            upstream.pipe(res);
          },
        );
        proxy.on('timeout', () => proxy.destroy());
        proxy.on('error', () => (res.headersSent ? res.destroy() : deny(502)));
        res.once('close', () => proxy.destroy());
        req.pipe(proxy);
      },
    );
    server.listen(port, ip);
    await once(server, 'listening');
    const origin = 'https://' + ip + ':' + server.address().port;
    await writeFile(config, JSON.stringify({origin, pin, token}) + '\n', {
      mode: 0o600,
      flag: 'wx',
    });
    written = true;
    return {
      close: async () => {
        server.close();
        server.closeAllConnections();
        await cleanup();
      },
      cert,
    };
  } catch (error) {
    server?.close();
    await cleanup();
    throw error;
  }
}

if (
  process.argv[1] &&
  pathToFileURL(process.argv[1]).href === import.meta.url
) {
  try {
    process.umask(0o077);
    const {values} = parseArgs({
      options: {ip: {type: 'string'}, port: {type: 'string', default: '3443'}},
    });
    const bridge = await startBridge({
      ip: values.ip,
      port: Number(values.port),
    });
    let stopped = false;
    const stop = async () => {
      if (stopped) return;
      stopped = true;
      await bridge.close();
    };
    process.once('SIGINT', stop);
    process.once('SIGTERM', stop);
    setTimeout(stop, 60 * 60 * 1000).unref();
    console.info(
      'Development bridge ready. Private settings are in .local/bridge.json. Stop with Control-C.',
    );
  } catch {
    console.error(
      'Bridge unavailable. Check the private interface, port, OpenSSL and any previous bridge file.',
    );
    process.exitCode = 1;
  }
}
