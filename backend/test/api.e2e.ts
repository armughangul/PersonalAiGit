import { ECBProvider } from '../src/ai/investments';
import SwaggerParser from '@apidevtools/swagger-parser';
import { ENV, Environment } from '../src/common/env';
import { GeminiService } from '../src/ai/gemini';
import { test, beforeEach, afterEach } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import request from 'supertest';
import { createApp } from '../src/app';
import { Database } from '../src/common/database';
import { Delivery, EmailService } from '../src/auth/email';

type Session = { userId: string; accessToken: string; refreshToken: string };
const inbox = new Map<string, Delivery>();
const password = randomUUID();
let app: Awaited<ReturnType<typeof createApp>>;
let db: Database;
let api: ReturnType<typeof request>;
beforeEach(async () => {
  if (process.env.NODE_ENV !== 'test' || !process.env.DATABASE_URL)
    throw new Error('An isolated test database is required');
  const url = new URL(process.env.DATABASE_URL);
  assert.ok(
    ['127.0.0.1', 'localhost'].includes(url.hostname) && url.pathname.endsWith('_test'),
    'Use a local *_test database',
  );
  Object.assign(process.env, {
    JWT_ACCESS_SECRET: randomUUID(),
    JWT_REFRESH_SECRET: randomUUID(),
    EMAIL_PROVIDER: 'local',
    GEMINI_API_KEY: '',
    GEMINI_TEXT_MODEL: '',
    MARKET_DATA_PROVIDER: '',
  });
  app = await createApp();
  app.get(EmailService).deliver = async (item) => {
    inbox.set(item.email, item);
  };
  db = app.get(Database);
  await app.init();
  api = request(app.getHttpServer());
});
afterEach(async () => {
  if (db) await db.user.deleteMany({ where: { email: { in: [...inbox.keys()] } } });
  await app?.close();
});
async function signup() {
  const email = randomUUID() + '@example.com';
  await api
    .post('/api/v1/auth/register')
    .send({ name: 'Test', email, password, termsAccepted: true })
    .expect(200);
  const code = inbox.get(email)?.code;
  assert.ok(code?.length === 6);
  const { body } = await api.post('/api/v1/auth/verify-email').send({ email, code }).expect(200);
  assert.ok(body.userId && body.accessToken && body.refreshToken);
  return { ...(body as Session), email };
}
const base = '/api/v1';
test('health, readiness, strict bodies and OpenAPI', async () => {
  await api.get(base + '/health').expect(200);
  await api.get(base + '/health/ready').expect(200);
  const spec = await api.get(base + '/openapi.json').expect(200);
  await SwaggerParser.validate(spec.body);
  assert.ok(spec.body.paths[base + '/transactions/{id}'].patch);
  await api
    .post(base + '/auth/register')
    .send({ password })
    .expect(400);
  const malformed = await api
    .post(base + '/auth/login')
    .set('Content-Type', 'application/json')
    .send('{"password":"private"')
    .expect(400);
  assert.ok(malformed.body.requestId && !malformed.text.includes('private'));
  await api.get(base + '/users/me').expect(401);
});
test('replay of a refresh token revokes the entire device session immediately', async () => {
  const first = await signup();
  const { body: rotated } = await api
    .post(base + '/auth/refresh')
    .send({ refreshToken: first.refreshToken })
    .expect(200);
  assert.ok(rotated.refreshToken !== first.refreshToken);
  await api
    .get(base + '/users/me')
    .auth(rotated.accessToken, { type: 'bearer' })
    .expect(200);
  await api
    .post(base + '/auth/refresh')
    .send({ refreshToken: first.refreshToken })
    .expect(401);
  await api
    .get(base + '/users/me')
    .auth(rotated.accessToken, { type: 'bearer' })
    .expect(401);
  await api
    .post(base + '/auth/refresh')
    .send({ refreshToken: rotated.refreshToken })
    .expect(401);
});
test('recovery is generic, codes are single use, logout and password changes revoke access, deletion cascades', async () => {
  const first = await signup();
  const { email } = first;
  const forgot = (email: string) =>
    api
      .post(base + '/auth/forgot-password')
      .send({ email })
      .expect(200);
  assert.deepEqual((await forgot(email)).body, (await forgot(randomUUID() + '@example.com')).body);
  const code = inbox.get(email)?.code;
  const newPassword = randomUUID();
  const reset = () => api.post(base + '/auth/reset-password').send({ email, code, newPassword });
  await reset().expect(200);
  await reset().expect(400);
  const me = (key: string) => api.get(base + '/users/me').auth(key, { type: 'bearer' });
  await me(first.accessToken).expect(401);
  const login = (password: string) => api.post(base + '/auth/login').send({ email, password });
  await login(password).expect(401);
  const { body: second } = await login(newPassword).expect(200);
  await api
    .post(base + '/auth/logout')
    .auth(second.accessToken, { type: 'bearer' })
    .expect(200);
  await me(second.accessToken).expect(401);
  const { body: third } = await login(newPassword).expect(200);
  await api
    .post(base + '/auth/change-password')
    .auth(third.accessToken, { type: 'bearer' })
    .send({ currentPassword: newPassword, newPassword: password })
    .expect(200);
  await me(third.accessToken).expect(401);
  const { body: fourth } = await login(password).expect(200);
  await api
    .delete(base + '/users/me')
    .auth(fourth.accessToken, { type: 'bearer' })
    .send({ password })
    .expect(200);
  await me(fourth.accessToken).expect(401);
  assert.equal(await db.session.count({ where: { userId: first.userId } }), 0);
});
test('OTP attempts and expiry are persisted across requests', async () => {
  const email = randomUUID() + '@example.com';
  const register = () =>
    api.post(base + '/auth/register').send({ name: 'Test', email, password, termsAccepted: true });
  await register().expect(200);
  await register().expect(429);
  const code = inbox.get(email)?.code;
  const redeem = (code?: string) => api.post(base + '/auth/verify-email').send({ email, code });
  for (let i = 0; i < 5; i++) await redeem(code === '000000' ? '000001' : '000000').expect(400);
  await redeem(code).expect(400);
  await db.code.updateMany({ where: { user: { email } }, data: { attempts: 0, expiresAt: new Date(0) } });
  await redeem(code).expect(400);
});
test('five retries create one record, cross-account reads fail, stale edits conflict, tombstone arrives incrementally', async () => {
  const a = await signup(),
    b = await signup();
  const op = {
    kind: 'transactions',
    recordId: randomUUID(),
    operationId: randomUUID(),
    baseVersion: 0,
    deleted: false,
    data: {
      type: 'expense',
      title: 'Lunch',
      date: new Date().toISOString(),
      currency: 'PKR',
      amount: '2500.10',
    },
  };
  const push = (body: unknown) =>
    api
      .post(base + '/sync/push')
      .auth(a.accessToken, { type: 'bearer' })
      .send(body as object);
  const get = (user: Session, path: string) =>
    api.get(base + path).auth(user.accessToken, { type: 'bearer' });
  const path = '/transactions/' + op.recordId;
  await Promise.all(Array.from({ length: 6 }, () => push(op).expect(200, { version: 1 })));
  assert.equal(await db.recordItem.count({ where: { userId: a.userId } }), 1);
  assert.equal(await db.operation.count({ where: { userId: a.userId } }), 1);
  await get(b, path).expect(404);
  await get(a, path).expect(200);
  assert.equal((await get(b, '/sync/pull').expect(200)).body.records.length, 0);
  const first = await get(a, '/sync/pull?cursor=0').expect(200);
  assert.equal(first.body.records.length, 1);
  await push({ ...op, data: { ...op.data, title: 'tampered' } }).expect(409);
  const changes = await Promise.all(
    [1, 2].map((n) =>
      push({ ...op, baseVersion: 1, operationId: randomUUID(), data: { ...op.data, amount: String(n) } }),
    ),
  );
  assert.deepEqual(changes.map((r) => r.status).sort(), [200, 409]);
  await api
    .delete(base + path)
    .auth(a.accessToken, { type: 'bearer' })
    .send({ operationId: randomUUID(), baseVersion: 2 })
    .expect(200, { version: 3 });
  const page = await get(a, '/sync/pull?cursor=' + first.body.cursor).expect(200);
  assert.equal(page.body.records[0].deleted, true);
  assert.deepEqual(page.body.records[0].data, {});
  await get(a, path).expect(404);
  await push({ ...op, data: { ...op.data, healthKit: 'unsafe' } }).expect(400);
  await push({ ...op, data: { ...op.data, amount: '1.2e7' } }).expect(400);
  const exported = await get(a, '/users/me/export').expect(200);
  assert.ok(!exported.text.includes('passwordHash') && !exported.text.includes('digest'));
  assert.equal(exported.body.audit.length, 3);
});

test('REST, cursor paging, title search, analytics, memory clear and provider-disabled states', async () => {
  const { accessToken } = await signup();
  const get = (path: string) => api.get(base + path).auth(accessToken, { type: 'bearer' });
  const send = (path: string, body: object) =>
    api
      .post(base + path)
      .auth(accessToken, { type: 'bearer' })
      .send(body);
  const save = (path: string, data: object) =>
    send(path, { recordId: randomUUID(), operationId: randomUUID(), data });
  const date = new Date(Date.now() - 10000).toISOString();
  await save('/transactions', {
    title: 'Lunch',
    amount: '150',
    type: 'expense',
    date,
    currency: 'PKR',
  }).expect(200);
  await save('/transactions', {
    title: 'Refund',
    amount: '10',
    type: 'refund',
    date,
    currency: 'PKR',
  }).expect(200);
  await save('/transactions', {
    title: 'Salary',
    amount: '1500',
    type: 'salary',
    date,
    currency: 'USD',
  }).expect(200);
  const first = (await get('/transactions?limit=2').expect(200)).body;
  assert.ok(first.hasMore);
  assert.equal((await get('/transactions?cursor=' + first.cursor).expect(200)).body.records.length, 1);
  assert.equal((await get('/transactions?q=unch').expect(200)).body.records.length, 1);
  await get('/analytics/overview').expect(400);
  assert.equal((await get('/analytics/spending?currency=PKR').expect(200)).body.spent, '140.00');
  await send('/ai/chat', { message: 'Hi', consent: false }).expect(400);
  await send('/ai/chat', { message: 'Hi', consent: true }).expect(503);
  const quote = await send('/ai/investment-research', { currency: 'USD' }).expect(200);
  assert.equal(quote.body.freshness, 'unavailable');
  await save('/ai/memory', { title: 'English', consent: 'true' }).expect(200);
  const memory = (await get('/ai/memory').expect(200)).body;
  assert.equal(memory.records.length, 1);
  await api
    .delete(base + '/ai/memory')
    .auth(accessToken, { type: 'bearer' })
    .expect(200);
  assert.equal((await get('/ai/memory').expect(200)).body.records.length, 0);
  const tombstones = (await get('/sync/pull?cursor=' + memory.cursor).expect(200)).body;
  assert.equal(tombstones.records[0].deleted, true);
  const out = await get('/users/me/export').expect(200);
  assert.equal(out.text.includes('English'), false);
});

test('account links belong to the authenticated owner, including unassigned cash transfers', async () => {
  const first = await signup(),
    second = await signup();
  const id = randomUUID();
  await api
    .post(base + '/accounts')
    .auth(first.accessToken, { type: 'bearer' })
    .send({
      operationId: randomUUID(),
      recordId: id,
      data: { amount: '100', title: 'Personal', currency: 'PKR' },
    })
    .expect(200);
  const send = (owner: Session) =>
    api
      .post(base + '/transactions')
      .auth(owner.accessToken, { type: 'bearer' })
      .send({
        operationId: randomUUID(),
        recordId: randomUUID(),
        data: { type: 'transfer', amount: '30', account: id, date: new Date().toISOString() },
      });
  await send(first).expect(200);
  await send(second).expect(400);
  const stats = (
    await api
      .get(base + '/analytics/overview')
      .auth(first.accessToken, { type: 'bearer' })
      .expect(200)
  ).body;
  assert.equal(stats.income, '0.00');
  assert.equal(stats.spent, '0.00');
});
test('request limit protects the login endpoint', async () => {
  for (let i = 0; i < 10; i++)
    await api
      .post(base + '/auth/login')
      .send({})
      .expect(400);
  await api
    .post(base + '/auth/login')
    .send({})
    .expect(429);
});
test('cloud consent, owner-scoped memory, minimized payloads and transactional AI limits', async () => {
  const first = await signup(),
    other = await signup();
  const env = app.get<Environment>(ENV);
  const service = app.get(GeminiService);
  const saved: string[] = [];
  service.generate = async (_model, _task, input) => {
    saved.push(JSON.stringify(input));
    return {
      candidates: [
        { finishReason: 'STOP', content: { parts: [{ text: '{"reply":"Check your budget."}' }] } },
      ],
      usageMetadata: { totalTokenCount: 50 },
    };
  };
  Object.assign(env, {
    GEMINI_API_KEY: randomUUID(),
    GEMINI_TEXT_MODEL: 'gemini-test',
    AI_DAILY_REQUESTS: 1,
  });
  const foreignId = randomUUID();
  await api
    .post(base + '/ai/memory')
    .auth(other.accessToken, { type: 'bearer' })
    .send({ operationId: randomUUID(), recordId: foreignId, data: { title: 'Foreign', consent: 'true' } })
    .expect(200);
  const chat = (consent: boolean) =>
    api
      .post(base + '/ai/chat')
      .auth(first.accessToken, { type: 'bearer' })
      .send({ message: 'Budget help', memoryIds: [foreignId], language: 'English', consent });
  await chat(false).expect(400);
  await api
    .post(base + '/ai/chat')
    .auth(first.accessToken, { type: 'bearer' })
    .send({ message: 'Hi' })
    .expect(400);
  await api
    .post(base + '/ai/extract-expenses')
    .auth(first.accessToken, { type: 'bearer' })
    .send({ message: 'Hi', consent: 'true' })
    .expect(400);
  assert.equal(saved.length, 0);
  const results = await Promise.all([chat(true), chat(true)]);
  assert.deepEqual(results.map((r) => r.status).sort(), [200, 429]);
  assert.equal(saved.length, 1);
  assert.equal(saved[0], JSON.stringify({ message: 'Budget help', language: 'English', memories: [] }));
  const usage = await api
    .get(base + '/ai/usage')
    .auth(first.accessToken, { type: 'bearer' })
    .expect(200);
  assert.equal(usage.body.tokensIncludingReservations, 50);
});

test('device selection revokes exactly one session and logout-all invalidates all tokens', async () => {
  const { email, accessToken } = await signup();
  const login = () =>
    api
      .post(base + '/auth/login')
      .send({ email, password, deviceName: 'Second' })
      .expect(200);
  const other = (await login()).body;
  const sessions = await api
    .get(base + '/auth/sessions')
    .auth(accessToken, { type: 'bearer' })
    .expect(200);
  assert.equal(sessions.body.length, 2);
  const device = sessions.body.find((s: { current: boolean }) => !s.current);
  assert.equal(device.deviceName, 'Second');
  await api
    .delete(base + '/auth/sessions/' + device.id)
    .auth(accessToken, { type: 'bearer' })
    .expect(200);
  await api
    .get(base + '/users/me')
    .auth(other.accessToken, { type: 'bearer' })
    .expect(401);
  const next = (await login()).body;
  await api
    .post(base + '/auth/logout-all')
    .auth(accessToken, { type: 'bearer' })
    .expect(200);
  for (const token of [accessToken, next.accessToken])
    await api
      .get(base + '/users/me')
      .auth(token, { type: 'bearer' })
      .expect(401);
});
test('configured ECB provider labels prior market dates and never presents cached data as current', async () => {
  const { accessToken } = await signup();
  const service = app.get(ECBProvider);
  const env = app.get<Environment>(ENV);
  env.MARKET_DATA_PROVIDER = 'ecb';
  // Private fixture symbol avoids writing a false observation for any published ECB currency.
  const unit = 'ZZZ';
  const symbol = 'EUR/' + unit;
  const marketDate = new Date('2000-01-03');
  const previous = await db.marketData.findFirst({ where: { symbol } });
  assert.equal(previous, null);
  try {
    service.quote = async () => ({ marketDate, value: '1.25' });
    const quote = () =>
      api
        .post(base + '/ai/investment-research')
        .auth(accessToken, { type: 'bearer' })
        .send({ currency: unit })
        .expect(200);
    const first = await quote();
    assert.equal(first.body.freshness, 'prior-market-date');
    assert.equal(first.body.quote.value, '1.25');
    assert.ok(first.body.quote.source && first.body.quote.retrievedAt && first.body.quote.assumptions);
    const cached = await quote();
    assert.equal(cached.body.freshness, 'cached');
  } finally {
    await db.marketData.deleteMany({ where: { symbol, marketDate } });
  }
});

test('email change binds password, code, new recipient and initiating device, then revokes all sessions', async () => {
  const first = await signup();
  const other = await signup();
  const email = randomUUID() + '@example.com';
  const requestChange = (target: string, currentPassword = password) =>
    api
      .post(base + '/users/me/change-email')
      .auth(first.accessToken, { type: 'bearer' })
      .send({ email: target, currentPassword });
  await requestChange(email, randomUUID()).expect(401);
  await requestChange(other.email).expect(409);
  await requestChange(email).expect(200);
  await requestChange(email).expect(429);
  const code = inbox.get(email)?.code;
  assert.ok(code && inbox.get(email)?.purpose === 'change');
  const second = (
    await api
      .post(base + '/auth/login')
      .send({ email: first.email, password })
      .expect(200)
  ).body;
  const confirm = (key: string, target = email) =>
    api
      .post(base + '/users/me/verify-email-change')
      .auth(key, { type: 'bearer' })
      .send({ email: target, code });
  await confirm(second.accessToken).expect(400);
  await confirm(first.accessToken, randomUUID() + '@example.com').expect(400);
  const changed = (await confirm(first.accessToken).expect(200)).body;
  assert.equal(changed.userId, first.userId);
  assert.equal(changed.email, email);
  await confirm(changed.accessToken).expect(400);
  for (const token of [first.accessToken, second.accessToken])
    await api
      .get(base + '/users/me')
      .auth(token, { type: 'bearer' })
      .expect(401);
  await api
    .post(base + '/auth/login')
    .send({ email: first.email, password })
    .expect(401);
  await api
    .post(base + '/auth/login')
    .send({ email, password })
    .expect(200);
  await api
    .get(base + '/users/me')
    .auth(changed.accessToken, { type: 'bearer' })
    .expect(200);
});

const operation = (kind: string, data: Record<string, string>) => ({
  kind,
  data,
  baseVersion: 0,
  deleted: false,
  recordId: randomUUID(),
  operationId: randomUUID(),
});
test('two concurrent independent salary UUIDs conflict by owner, local pay day and optional bank reference', async () => {
  const first = await signup(),
    other = await signup();
  const push = (op: unknown, token = first.accessToken) =>
    api
      .post(base + '/sync/push')
      .auth(token, { type: 'bearer' })
      .send(op as object);
  await push({
    ...operation('profiles', { title: 'Test', currency: 'PKR', timezone: 'Asia/Karachi' }),
    recordId: first.userId,
  }).expect(200);
  const data = { type: 'salary', date: '2026-06-30T21:00:00Z', amount: '25000', currency: 'PKR' };
  const a = operation('transactions', data);
  const b = operation('transactions', {
    ...data,
    amount: '25000.00',
    date: '2026-07-01T12:00:00Z',
    payDayKey: '2026-07-01',
  });
  const submitted = await Promise.all([push(a), push(b)]);
  assert.deepEqual(submitted.map((item) => item.status).sort(), [200, 409]);
  const failed = submitted.find((item) => item.status === 409)!.body;
  assert.equal(failed.code, 'DUPLICATE_SALARY');
  assert.ok(
    [a.recordId, b.recordId].includes(failed.existingRecordId) &&
      failed.existingRecordId !== failed.recordId,
  );
  await push(a, other.accessToken).expect(200);
  await push(operation('transactions', { ...data, reference: ' Payroll 42 ' })).expect(200);
  await push(
    operation('transactions', {
      ...data,
      amount: '123',
      date: '2026-08-07T05:00:00Z',
      reference: 'payroll 42',
    }),
  ).expect(409);
  await push(operation('transactions', { ...data, reference: 'Payroll 43' })).expect(200);
  await push(operation('transactions', { ...data, currency: 'USD' })).expect(200);
  await push(operation('transactions', { ...data, date: '2026-07-02T00:00:00Z' })).expect(200);
  const winner = a.recordId === failed.existingRecordId ? a : b;
  await push({ ...winner, operationId: randomUUID(), baseVersion: 1, data: {}, deleted: true }).expect(
    200,
  );
  await push(operation('transactions', data)).expect(200);
});
test('related account and deposit commit together, retries replay, final conflicts roll back all writes and cursor movement', async () => {
  const { accessToken, userId } = await signup();
  const account = operation('accounts', { amount: '0', title: 'Payroll', currency: 'PKR' });
  const salary = operation('transactions', {
    account: account.recordId,
    type: 'salary',
    date: '2026-07-15T14:00:00Z',
    amount: '1000',
    currency: 'PKR',
  });
  const send = (mutations: unknown[]) =>
    api
      .post(base + '/sync/batch')
      .auth(accessToken, { type: 'bearer' })
      .send({ mutations });
  await send([salary, account]).expect(400);
  assert.equal(await db.recordItem.count({ where: { userId } }), 0);
  const initial = [account, salary];
  await send(initial).expect(200, { versions: [1, 1] });
  await send(initial).expect(200, { versions: [1, 1] });
  await send([account, account]).expect(400);
  const conflict = { ...salary, operationId: randomUUID() };
  const incoming = operation('tasks', { title: 'Will roll back' });
  const response = await send([incoming, conflict]).expect(409);
  assert.equal(response.body.recordId, salary.recordId);
  assert.equal(await db.operation.count({ where: { userId } }), 2);
  assert.equal(await db.audit.count({ where: { userId } }), 2);
  const status = (
    await api
      .get(base + '/sync/status')
      .auth(accessToken, { type: 'bearer' })
      .expect(200)
  ).body;
  assert.equal(status.cursor, '2');
  await send([operation('transactions', { ...salary.data, currency: 'USD' })]).expect(400);
  await send([
    operation('debt-payments', { link: account.recordId, date: salary.data.date!, amount: '25' }),
  ]).expect(400);
  await send(
    Array.from({ length: 50 }, (_, i) =>
      operation('tasks', { title: 'Task ' + i, notes: 'x'.repeat(1700) }),
    ),
  ).expect(200);
  await send(Array.from({ length: 51 }, () => operation('tasks', { title: 'Too many' }))).expect(400);
  assert.equal(await db.recordItem.count({ where: { userId } }), 52);
});

test('wellness-v1 parity, missing measurements, half-even rounding and snapshot validation', async () => {
  const { accessToken } = await signup();
  const post = (components: object) =>
    api
      .post(base + '/analytics/financial-score')
      .auth(accessToken, { type: 'bearer' })
      .send({ components });
  const empty = { saving: null, budgets: null, emergency: null, debt: null, bills: null, goals: null };
  await post(empty).expect(200, { version: 'wellness-v1', score: null });
  await post({ ...empty, saving: '0.625' }).expect(200, { version: 'wellness-v1', score: 62 });
  await post({ ...empty, saving: '0.635' }).expect(200, { version: 'wellness-v1', score: 64 });
  await post({ ...empty, saving: '2', emergency: '-1' }).expect(200, {
    version: 'wellness-v1',
    score: 56,
  });
  await post({ ...empty, saving: 0.34 }).expect(400);
  const components = { saving: '0.875', budgets: '1', emergency: '0.6', bills: '0.25', goals: '0.1' };
  await post({ ...components, debt: null }).expect(200, { version: 'wellness-v1', score: 68 });
  const snapshot = {
    ...components,
    version: 'wellness-v1',
    date: '2026-06-15T14:00:00Z',
    currency: 'PKR',
  };
  const save = (amount: string) =>
    api
      .post(base + '/sync/push')
      .auth(accessToken, { type: 'bearer' })
      .send(operation('financial-score-history', { ...snapshot, amount }));
  await save('68').expect(200);
  await save('99').expect(400);
});

test('USD estimates reserve atomically across owners, release unused allocation and retain failed attempts', async () => {
  const users = await Promise.all([signup(), signup()]);
  const env = app.get<Environment>(ENV);
  const day = new Date(new Date().toISOString().slice(0, 10));
  const initial = (await db.dailyBudget.findUnique({ where: { day } }))?.budgetUsd;
  const cap = Number(initial?.toString() ?? 0) + 0.08192;
  Object.assign(env, {
    GEMINI_API_KEY: randomUUID(),
    GEMINI_TEXT_MODEL: 'gemini-test',
    AI_USER_DAILY_USD: '0.081920',
    GEMINI_MAX_USD_PER_MILLION_TOKENS: '10',
    AI_PROJECT_DAILY_USD: cap.toFixed(6),
  });
  let calls = 0;
  app.get(GeminiService).generate = async () => {
    calls++;
    return {
      candidates: [
        { finishReason: 'STOP', content: { parts: [{ text: '{"reply":"Check your budget."}' }] } },
      ],
      usageMetadata: { totalTokenCount: 50 },
    };
  };
  const chat = (session: Session) =>
    api
      .post(base + '/ai/chat')
      .auth(session.accessToken, { type: 'bearer' })
      .send({ message: 'Advice', consent: true });
  const responses = await Promise.all(users.map(chat));
  assert.deepEqual(responses.map((r) => r.status).sort(), [200, 429]);
  assert.equal(calls, 1);
  const accepted = users[responses.findIndex((r) => r.status === 200)]!;
  const usage = await api
    .get(base + '/ai/usage')
    .auth(accepted.accessToken, { type: 'bearer' })
    .expect(200);
  assert.equal(usage.body.estimatedUsdIncludingReservations, '0.000500');
  env.AI_PROJECT_DAILY_USD = '9999999';
  await chat(accepted).expect(429);
  app.get(GeminiService).generate = async () => {
    throw new Error('Unavailable');
  };
  const failed = users.find((user) => user.userId !== accepted.userId)!;
  await chat(failed).expect(503);
  await chat(failed).expect(429);
  const charged = await db.dailyBudget.findUniqueOrThrow({ where: { day } });
  assert.equal(charged.budgetUsd.minus(initial ?? 0).toFixed(6), '0.082420');
});

test('lab-only traffic fails closed outside local development, including authentication endpoints', async () => {
  await api
    .get(base + '/health')
    .set('X-Livora-Lab-Only', '1')
    .expect(403);
  await api
    .post(base + '/auth/forgot-password')
    .set('X-Livora-Lab-Only', '1')
    .send({ email: randomUUID() + '@example.com' })
    .expect(403);
});
test('domain rules reject invalid cycle dates, overdrawn interest, invalid alerts and unsupported consent', async () => {
  const { accessToken, userId } = await signup();
  const push = (op: unknown) =>
    api
      .post(base + '/sync/push')
      .auth(accessToken, { type: 'bearer' })
      .send(op as object);
  const date = new Date().toISOString();
  const valid = { title: 'Example', amount: '100', currency: 'PKR', date };
  for (const op of [
    { ...operation('profiles', { title: 'Name', payday: '32' }), recordId: userId },
    operation('accounts', { ...valid, type: 'unknown' }),
    operation('salary-cycles', { date, frequency: 'custom', days: '0' }),
    operation('transactions', { ...valid, type: 'salary', deduction: '110' }),
    operation('transactions', { ...valid, type: 'repayment', interest: '101' }),
    operation('budgets', { ...valid, percent: '101' }),
    operation('investment-watchlists', { ...valid, type: 'buy' }),
    operation('financial-scenarios', { ...valid, horizon: '0' }),
    operation('focus-sessions', { ...valid, status: 'unknown' }),
    operation('tasks', { title: 'Task', done: 'soon' }),
    operation('ai-messages', { consent: 'true', type: 'system', notes: 'invalid' }),
    operation('ai-memories', { notes: 'no consent' }),
  ])
    await push(op).expect(400);
  await push(
    operation('financial-scenarios', {
      ...valid,
      horizon: '60',
      initial: '',
      monthly: '50000',
      goal: '',
      share: '100',
    }),
  ).expect(200);
  assert.equal(await db.recordItem.count({ where: { userId } }), 1);
});
