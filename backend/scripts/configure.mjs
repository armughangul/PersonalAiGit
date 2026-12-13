// Create fresh, private development settings. Never replace an existing file.
import { randomBytes } from 'node:crypto';
import { readFile, writeFile, mkdir } from 'node:fs/promises';
const secret = () => randomBytes(32).toString('hex');
const password = secret();
const url = 'postgresql://livora:' + password + '@127.0.0.1:55437/livora_';
const template = await readFile('.env.example', 'utf8');
const settings = template
  .replace(/^DATABASE_URL=.*$/m, 'DATABASE_URL=' + url + 'dev')
  .replace(/^JWT_ACCESS_SECRET=.*$/m, 'JWT_ACCESS_SECRET=' + secret())
  .replace(/^JWT_REFRESH_SECRET=.*$/m, 'JWT_REFRESH_SECRET=' + secret())
  .replace(/^POSTGRES_PASSWORD=.*$/m, 'POSTGRES_PASSWORD=' + password);
const options = { mode: 0o600, flag: 'wx' };
await mkdir('.local', { recursive: true, mode: 0o700 });
await writeFile('.env', settings, options);
await writeFile('.local/test.env', 'NODE_ENV=test\nDATABASE_URL=' + url + 'test\n', options);
