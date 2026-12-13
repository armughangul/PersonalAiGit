import Decimal from 'decimal.js';
import { BadRequestException, Injectable } from '@nestjs/common';
import { z } from 'zod';
import { Database } from '../common/database';
import { currency, money } from '../synchronization/contracts';

const D = Decimal.clone({ precision: 40, rounding: Decimal.ROUND_HALF_EVEN });
const zero = new D(0);
const fixed = (value: Decimal) => value.toFixed(2);
export type Fields = Record<string, string>;
export const period = z.strictObject({
  currency: currency.optional(),
  from: z.iso.datetime({ offset: true }).optional(),
  to: z.iso.datetime({ offset: true }).optional(),
});
const positive = money.refine((n) => new D(n).gte(0));
export const affordability = z.strictObject({
  currency,
  remaining: money,
  unpaidBills: positive,
  protectedSavings: positive,
  remainingDays: z.int().min(1).max(3660),
  purchase: positive.default('0'),
});
export function allowance(input: z.output<typeof affordability>) {
  const available = new D(input.remaining).minus(input.unpaidBills).minus(input.protectedSavings);
  const after = available.minus(input.purchase);
  return {
    currency: input.currency,
    available: fixed(available),
    dailyAllowance: fixed(available.div(input.remainingDays)),
    afterPurchase: fixed(after),
    dailyAfterPurchase: fixed(after.div(input.remainingDays)),
    withinAvailable: after.gte(0),
  };
}
export function difference(previous: string, current: string) {
  const change = new D(current).minus(previous);
  return {
    change: fixed(change),
    percent: new D(previous).gt(0) ? fixed(change.times(100).div(previous)) : null,
  };
}
export function totals(records: Fields[]) {
  let income = zero,
    spent = zero;
  const categories = new Map<string, Decimal>();
  for (const row of records) {
    const sum = new D(row.amount ?? 0);
    const interest = new D(row.interest || 0);
    let cost = zero;
    switch (row.type) {
      case 'income':
        income = income.plus(sum);
        break;
      case 'salary':
        income = income
          .plus(sum)
          .plus(row.bonus ?? 0)
          .minus(row.deduction ?? 0);
        break;
      case 'expense':
        cost = sum;
        break;
      case 'refund':
        cost = sum.negated();
        break;
      case 'repayment':
        cost = interest;
        break;
      case 'collection':
        income = income.plus(interest);
        break;
      default:
        continue;
    }
    if (cost.isZero()) continue;
    spent = spent.plus(cost);
    const category = row.category || 'Other';
    categories.set(category, (categories.get(category) ?? zero).plus(cost));
  }
  const savings = income.minus(spent);
  return {
    income: fixed(income),
    spent: fixed(spent),
    savings: fixed(savings),
    savingsRate: income.gt(0) ? fixed(savings.times(100).div(income)) : null,
    categories: [...categories]
      .sort((a, b) => b[1].cmp(a[1]))
      .map(([category, cost]) => ({ category, amount: fixed(cost) })),
    records: records.length,
  };
}
type Summary = ReturnType<typeof totals>;
export function savingsScore(current: Summary, previous: Summary) {
  const ratios = [current.savingsRate, previous.savingsRate]
    .filter((x): x is string => x !== null)
    .map((x) => new D(x).div(20).clamp(0, 1));
  const score = ratios.length
    ? ratios
        .reduce((a, b) => a.plus(b), zero)
        .times(100)
        .div(ratios.length)
        .toDecimalPlaces(0)
        .toNumber()
    : null;
  return {
    score,
    version: 'cashflow-v1',
    periodsWithIncome: ratios.length,
    rule: 'Average progress toward a 20% surplus over periods with income. Internal cash flow indicator only.',
  };
}
export function recommendation(summary: Summary) {
  const cap = new D(summary.income).times('0.8');
  const spend = new D(summary.spent);
  return {
    targetSavingsPercent: 20,
    spendingLimit: summary.savingsRate !== null ? fixed(cap) : null,
    remaining: summary.savingsRate !== null ? fixed(cap.minus(spend)) : null,
    categories: summary.categories.map((row) => ({
      category: row.category,
      suggested:
        spend.gt(0) && summary.savingsRate !== null
          ? fixed(new D(row.amount).times(cap).div(spend))
          : null,
    })),
  };
}

@Injectable()
export class FinancialAnalysisService {
  constructor(private db: Database) {}
  async report(userId: string, input: z.output<typeof period>) {
    const to = input.to ? new Date(input.to) : new Date();
    const from = input.from ? new Date(input.from) : new Date(to.getTime() - 30 * 86400000);
    const span = to.getTime() - from.getTime();
    if (span <= 0 || span > 3660 * 86400000)
      throw new BadRequestException('Choose a positive period up to 3660 days');
    const previousFrom = new Date(from.getTime() - span);
    const profile = await this.db.recordItem.findFirst({
      where: { userId, kind: 'profiles', deleted: false },
      select: { currency: true },
    });
    const selected = input.currency ?? profile?.currency;
    const rows = await this.db.recordItem.findMany({
      where: {
        userId,
        deleted: false,
        kind: 'transactions',
        happenedAt: { gte: previousFrom, lt: to, lte: new Date() },
      },
      select: { currency: true, data: true, happenedAt: true },
    });
    const units = new Set(rows.map((row) => row.currency).filter(Boolean));
    if (!selected && units.size > 1) throw new BadRequestException('Select one currency');
    const unit = selected ?? units.values().next().value ?? null;
    if (!profile?.currency && units.size > 1 && rows.some((row) => !row.currency))
      throw new BadRequestException('Set a profile currency for unlabelled records');
    const recent: Fields[] = [],
      before: Fields[] = [];
    for (const row of rows) {
      if ((row.currency ?? profile?.currency ?? unit) !== unit) continue;
      (row.happenedAt && row.happenedAt >= from ? recent : before).push(row.data as Fields);
    }
    const current = totals(recent),
      previous = totals(before);
    const delta = {
      savings: difference(previous.savings, current.savings),
      spent: difference(previous.spent, current.spent),
      income: difference(previous.income, current.income),
    };
    return { currency: unit, from, to, previousFrom, current, previous, delta };
  }
}
