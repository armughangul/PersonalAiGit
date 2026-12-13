// Always creates a fresh loopback-only cluster, independently of .env and DATABASE_URL.
import { mkdtempDisposableSync, writeFileSync } from 'node:fs';
import { randomBytes, randomUUID } from 'node:crypto';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { spawnSync } from 'node:child_process';
import { createServer } from 'node:net';
import { once } from 'node:events';
import assert from 'node:assert/strict';
import pg from 'pg';

process.umask(0o077);
const temp = mkdtempDisposableSync(join(tmpdir(), 'livora-restore-'));
const staging = join(temp.path, 'data');
const archive = join(temp.path, 'synthetic.dump');
const password = join(temp.path, 'pw');
const randomPort = createServer();
randomPort.listen(0, '127.0.0.1');
await once(randomPort, 'listening');
const port = String(randomPort.address().port);
await new Promise((resolve) => randomPort.close(resolve));
const env = {
  PATH: process.env.PATH,
  HOME: temp.path,
  NODE_ENV: 'test',
  CHECKPOINT_DISABLE: '1',
  PGHOST: '127.0.0.1',
  PGPORT: port,
  PGUSER: 'rehearsal',
  PGPASSWORD: randomBytes(32).toString('hex'),
};
const url = (db) => 'postgresql://rehearsal:' + env.PGPASSWORD + '@127.0.0.1:' + port + '/' + db;
writeFileSync(password, env.PGPASSWORD + '\n', { mode: 0o600 });
function run(binary, args, extra = {}) {
  const result = spawnSync(binary, args, { env: { ...env, ...extra }, encoding: 'utf8', timeout: 90000 });
  if (result.status !== 0)
    throw new Error(binary + ' failed. Check installed PostgreSQL tools, versions and permissions.');
}
let started = false;
async function client(db, fn) {
  const connection = new pg.Client({ connectionString: url(db) });
  await connection.connect();
  try {
    return await fn(connection);
  } finally {
    await connection.end();
  }
}
async function state(connection) {
  const rows = async (table) => (await connection.query('SELECT * FROM ' + table + ' ORDER BY 1')).rows;
  const result = [];
  for (const table of [
    'users',
    'sync_records',
    'sync_operations',
    'audit_logs',
    'system_defaults',
    'sync_tombstones',
    'transactions',
    '_prisma_migrations',
  ])
    result.push(await rows(table));
  return result;
}
try {
  run('initdb', [
    '-D',
    staging,
    '--username=rehearsal',
    '--auth=scram-sha-256',
    '--pwfile=' + password,
    '--locale=C',
    '--encoding=UTF8',
  ]);
  run('pg_ctl', [
    '-D',
    staging,
    '-l',
    join(temp.path, 'postgres.log'),
    '-o',
    `-h 127.0.0.1 -p ${port} -c unix_socket_directories=''`,
    '-w',
    'start',
  ]);
  started = true;
  await client('postgres', async (c) => {
    await c.query('CREATE DATABASE rehearsal_source_test');
    await c.query('CREATE DATABASE rehearsal_restore_test');
  });
  const extra = {
    DATABASE_URL: url('rehearsal_source_test'),
    JWT_ACCESS_SECRET: randomUUID(),
    JWT_REFRESH_SECRET: randomUUID(),
  };
  run(process.execPath, ['node_modules/prisma/build/index.js', 'migrate', 'deploy'], extra);
  run(process.execPath, ['dist/src/seed.js'], extra);
  const before = await client('rehearsal_source_test', async (c) => {
    const owner = randomUUID(),
      active = randomUUID();
    await c.query(
      'INSERT INTO users (id,email,name,"passwordHash","updatedAt",cursor) VALUES ($1,$2,$3,$4,now(),2)',
      [owner, 'synthetic@example.invalid', 'Synthetic', 'disabled'],
    );
    await c.query(
      `INSERT INTO sync_records (id,"userId","recordId",kind,data,amount,currency,"happenedAt",version,cursor,deleted,"updatedAt") VALUES
    ($1,$2,$3,'transactions',$4::jsonb,123.45678901,'PKR',now(),1,1,false,now()),
    ($5,$2,$6,'tasks','{}',null,null,null,2,2,true,now())`,
      [
        randomUUID(),
        owner,
        active,
        JSON.stringify({ type: 'expense', amount: '123.45678901', currency: 'PKR' }),
        randomUUID(),
        randomUUID(),
      ],
    );
    await c.query(
      'INSERT INTO sync_operations (id,"userId","recordId","operationId",version,digest) VALUES ($1,$2,$3,$4,1,$5)',
      [randomUUID(), owner, active, randomUUID(), 'test'],
    );
    await c.query(
      'INSERT INTO audit_logs (id,"userId","recordId",event,version) VALUES ($1,$2,$3,$4,1)',
      [randomUUID(), owner, active, 'transactions.saved'],
    );
    return state(c);
  });
  assert.equal(before[5].length, 1);
  assert.equal(before[6][0].amount, '123.45678901');
  run('pg_dump', ['--format=custom', '--file', archive, 'rehearsal_source_test']);
  run('pg_restore', [
    '--exit-on-error',
    '--single-transaction',
    '--dbname',
    'rehearsal_restore_test',
    archive,
  ]);
  const after = await client('rehearsal_restore_test', state);
  assert.deepEqual(after, before);
  run(process.execPath, ['node_modules/prisma/build/index.js', 'migrate', 'status'], {
    DATABASE_URL: url('rehearsal_restore_test'),
  });
  console.info(
    'Fresh-cluster restore verified. Ownership, precision, operations, audit, defaults, tombstones, views and migrations match.',
  );
} catch (error) {
  console.error(
    'Restore rehearsal failed: ' +
      (error instanceof Error && error.message.includes('Check installed')
        ? error.message
        : 'temporary fixture or comparison error'),
  );
  process.exitCode = 1;
} finally {
  if (started) run('pg_ctl', ['-D', staging, '-m', 'fast', '-w', 'stop']);
  temp.remove();
}
