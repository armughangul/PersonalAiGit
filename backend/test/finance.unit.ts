import { test } from 'node:test';
import assert from 'node:assert/strict';
import {
  allowance,
  affordability,
  difference,
  totals,
  recommendation,
  savingsScore,
} from '../src/analytics/finance';
import { AIResponseValidationService } from '../src/ai/gemini';
import { checkFields, mutation } from '../src/synchronization/contracts';
import { randomUUID } from 'node:crypto';

test('remaining, protected savings and positive and negative allowances are calculated from ledger values', () => {
  const summary = totals([
    { type: 'salary', amount: '200000' },
    { type: 'expense', amount: '108500' },
  ]);
  assert.equal(summary.savings, '91500.00');
  const data = affordability.parse({
    currency: 'PKR',
    remaining: summary.savings,
    unpaidBills: '15000',
    protectedSavings: '40000',
    remainingDays: 12,
    purchase: '50000',
  });
  assert.deepEqual(allowance(data), {
    currency: 'PKR',
    available: '36500.00',
    dailyAllowance: '3041.67',
    afterPurchase: '-13500.00',
    dailyAfterPurchase: '-1125.00',
    withinAvailable: false,
  });
  assert.equal(affordability.safeParse({ ...data, remainingDays: 0 }).success, false);
});
test('comparisons avoid dividing by zero, monetary rounding is half even', () => {
  assert.deepEqual(difference('35000', '55000'), { change: '20000.00', percent: '57.14' });
  assert.equal(difference('11000', '18500').percent, '68.18');
  assert.equal(difference('0', '18500').percent, null);
  assert.equal(difference('0', '0.005').change, '0.00');
  assert.equal(difference('0', '0.015').change, '0.02');
});
test('internal transfers, principal and scheduled salaries never inflate results; refunds reduce spending', () => {
  const summary = totals([
    { type: 'expense', category: 'Food', amount: '11000' },
    { type: 'repayment', amount: '11000' },
    { type: 'transfer', amount: '200000' },
    { type: 'refund', category: 'Food', amount: '500' },
    { type: 'repayment', amount: '123.45', interest: '23.45' },
    { type: 'scheduled', amount: '200000' },
  ]);
  assert.equal(summary.spent, '10523.45');
  assert.equal(summary.income, '0.00');
  assert.equal(summary.savingsRate, null);
  assert.equal(summary.categories[0]?.amount, '10500.00');
  assert.equal(savingsScore(summary, totals([])).score, null);
  const income = totals([{ type: 'salary', amount: '100', bonus: '10', deduction: '5' }]);
  assert.equal(recommendation(income).spendingLimit, '84.00');
});
test('structured replies exclude fabricated numbers, links, unknown fields and invented OCR expenses', () => {
  const service = new AIResponseValidationService();
  const raw = (value: unknown) => ({
    candidates: [{ finishReason: 'STOP', content: { parts: [{ text: JSON.stringify(value) }] } }],
    usageMetadata: { totalTokenCount: 53 },
  });
  const input = { message: 'Lunch was 1,200', language: 'English', summary: { spent: '1200.00' } };
  assert.equal(service.validate('chat', input, raw({ reply: 'Spending was 1200.00' })).tokens, 53);
  for (const reply of [
    'Balance 9000',
    'I transferred your money',
    'Visit https://example.org',
    '<b>Money</b>',
  ])
    assert.throws(() => service.validate('chat', input, raw({ reply })));
  assert.throws(() => service.validate('chat', input, raw({ reply: 'OK', tool: 'transfer' })));
  const expense = { title: 'Lunch', amount: '1200', category: 'Food' };
  assert.ok(
    service.validate('extract', input, raw({ expenses: [expense] })).response.requiresConfirmation,
  );
  assert.throws(() => service.validate('extract', input, raw({ expenses: [expense, expense] })));
  assert.throws(() =>
    service.validate('extract', input, raw({ expenses: [{ ...expense, amount: '12000' }] })),
  );
});
test('personal data, invalid timestamps, malformed money and unapproved memories are blocked', () => {
  const owner = randomUUID();
  const op = {
    kind: 'transactions',
    recordId: randomUUID(),
    operationId: randomUUID(),
    deleted: false,
    baseVersion: 0,
    data: { type: 'income', amount: '1.00000001', date: '2024-02-29T22:36:00+05:00' },
  };
  checkFields(mutation.parse(op), owner);
  for (const key of ['healthKit', 'weight', 'photo', 'workout', 'userId'])
    assert.equal(mutation.safeParse({ ...op, data: { [key]: 'x' } }).success, false);
  for (const bad of [{ date: '2025-02-29T12:00:00Z' }, { amount: '1e20' }, { currency: '200' }])
    assert.throws(() => checkFields(mutation.parse({ ...op, data: { ...op.data, ...bad } }), owner));
  assert.throws(() => checkFields(mutation.parse({ ...op, kind: 'ai-memories' }), owner));
});
