import { z } from 'zod';
import { ApiOkResponse } from '@nestjs/swagger';
import { jsonSchema, uuid } from './http';

const time = z.iso.datetime();
const amount = z.string();
const unit = z.string().nullable();
const category = z.object({ category: z.string(), amount });
const summary = z.object({
  income: amount,
  spent: amount,
  savings: amount,
  savingsRate: amount.nullable(),
  records: z.int(),
  categories: z.array(category),
});
const change = z.object({ change: amount, percent: amount.nullable() });
const window = z.object({ currency: unit, from: time, to: time });
const quote = z.object({
  id: uuid,
  symbol: z.string(),
  currency: z.string(),
  value: amount,
  source: z.string(),
  marketDate: time,
  retrievedAt: time,
  assumptions: z.string(),
});

export const contracts = {
  overview: window.extend(summary.shape),
  spending: window.extend({ spent: amount, categories: z.array(category) }),
  comparison: window.extend({
    previousFrom: time,
    current: summary,
    previous: summary,
    delta: z.object({ savings: change, spent: change, income: change }),
  }),
  savings: change.extend({
    currency: unit,
    current: amount,
    previous: amount,
    savingsRate: amount.nullable(),
  }),
  'financial-score': z.object({
    score: z.int().nullable(),
    version: z.string(),
    periodsWithIncome: z.int(),
    rule: z.string(),
  }),
  chat: z.object({ reply: z.string() }),
  'extract-expenses': z.object({
    expenses: z.array(category.extend({ title: z.string() })),
    requiresConfirmation: z.literal(true),
  }),
  affordability: z.object({
    currency: z.string(),
    available: amount,
    dailyAllowance: amount,
    afterPurchase: amount,
    dailyAfterPurchase: amount,
    withinAvailable: z.boolean(),
  }),
  'budget-recommendation': z.object({
    currency: unit,
    targetSavingsPercent: z.number(),
    spendingLimit: amount.nullable(),
    remaining: amount.nullable(),
    categories: z.array(z.object({ category: z.string(), suggested: amount.nullable() })),
  }),
  'daily-briefing': window.extend({
    summary,
    pending: z.int(),
    upcoming: z.array(
      z.object({
        recordId: uuid,
        title: z.string().nullable(),
        happenedAt: time,
        currency: unit,
        amount: amount.nullable(),
      }),
    ),
  }),
  'investment-research': z.object({
    symbol: z.string(),
    source: z.string(),
    assumptions: z.string(),
    currency: z.string(),
    quote: quote.nullable(),
    freshness: z.enum(['cached', 'unavailable', 'prior-market-date', 'daily-reference']),
    history: z.array(quote),
  }),
  usage: z.object({
    since: time,
    requests: z.int(),
    tokensIncludingReservations: z.int(),
    requestLimit: z.int(),
    tokenLimit: z.int(),
    estimatedUsdIncludingReservations: amount,
    userDailyUsd: amount.nullable(),
  }),
};
export const result = (name: keyof typeof contracts) =>
  ApiOkResponse({ schema: jsonSchema(contracts[name]) });
