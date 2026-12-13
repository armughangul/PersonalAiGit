import Decimal from 'decimal.js';
import { wellness, wellnessInput } from '../analytics/wellness';
import { z } from 'zod';
import { BadRequestException } from '@nestjs/common';
import { uuid, parse } from '../common/http';

export const kinds = [
  'profiles',
  'preferences',
  'accounts',
  'incomes',
  'salary-cycles',
  'salaries',
  'transactions',
  'transaction-entries',
  'categories',
  'transaction-tags',
  'transfers',
  'budgets',
  'budget-allocations',
  'recurring-bills',
  'subscriptions',
  'savings-goals',
  'goal-contributions',
  'debts',
  'debt-payments',
  'receivables',
  'financial-snapshots',
  'financial-score-history',
  'investment-watchlists',
  'financial-scenarios',
  'habits',
  'habit-logs',
  'tasks',
  'task-lists',
  'focus-sessions',
  'reminder-settings',
  'ai-conversations',
  'ai-messages',
  'ai-memories',
  'notification-preferences',
] as const;
export type Kind = (typeof kinds)[number];
const deny =
  /^(?:id|userid|owner|constructor|prototype|password|code|token|attachment|receipt|image|photo|wallpaper)$|health|wellness|heartRate|steps|sleep|weight|oxygen|calories|hydration|waterIntake|workout|medical|biometric/i;
export const money = z.string().regex(/^-?\d{1,18}(?:\.\d{1,8})?$/);
export const currency = z.string().regex(/^[A-Z]{3}$/);
const data = z
  .record(
    z
      .string()
      .regex(/^[A-Za-z][\w-]{0,47}$/)
      .refine((key) => !deny.test(key)),
    z
      .string()
      .max(4096)
      .refine((s) => !s.includes('\0')),
  )
  .refine((value) => Object.keys(value).length <= 64);
const version = z.int().min(0).max(2147483646);
export const mutation = z.strictObject({
  operationId: uuid,
  recordId: uuid,
  kind: z.enum(kinds),
  baseVersion: version,
  deleted: z.boolean(),
  data,
});
export type Mutation = z.output<typeof mutation>;
export const batch = z.strictObject({ mutations: z.array(mutation).min(1).max(50) });
export const batchAck = z.object({ versions: z.array(version) });
export const create = mutation.pick({ operationId: true, recordId: true, data: true });
export const update = mutation
  .pick({ operationId: true, baseVersion: true, data: true })
  .extend({ baseVersion: version.min(1) });
export const remove = update.omit({ data: true });
export const ack = z.object({ version });
export const item = mutation.omit({ operationId: true, baseVersion: true }).extend({ version });
export const page = z.object({ cursor: z.string(), hasMore: z.boolean(), records: z.array(item) });
export const pull = z.strictObject({
  cursor: z
    .string()
    .regex(/^\d{1,18}$/)
    .default('0'),
  limit: z.coerce.number().int().min(1).max(200).default(100),
});
export const listing = pull.extend({
  q: z.string().trim().max(100).optional(),
  currency: currency.optional(),
  from: z.iso.datetime({ offset: true }).optional(),
  to: z.iso.datetime({ offset: true }).optional(),
});
const financial = new Set([
  'accounts',
  'transactions',
  'salaries',
  'incomes',
  'recurring-bills',
  'subscriptions',
  'budgets',
  'savings-goals',
  'debts',
  'receivables',
  'transfers',
  'debt-payments',
  'goal-contributions',
  'budget-allocations',
  'transaction-entries',
]);
const txTypes = z.enum([
  'salary',
  'expense',
  'income',
  'transfer',
  'refund',
  'adjustment',
  'contribution',
  'repayment',
  'collection',
  'borrow',
  'lend',
]);
export const isFinancial = (kind: string) => financial.has(kind);
// The envelope enforces text-only fields, bounded sizes and privacy exclusions.
// These domain DTOs additionally constrain all recognized business fields.
const optionalMoney = money.or(z.literal('')).optional();
const nonnegative = money.refine((value) => new Decimal(value).gte(0));
const positive = money.refine((value) => new Decimal(value).gt(0));
const identifier = uuid.or(z.literal('')).optional();
const title = z
  .string()
  .max(400)
  .refine((value) => value.trim().length > 0);
const timestamp = z.iso.datetime({ offset: true });
const boolean = z.enum(['true', 'false', '0', '1', '']).optional();
const integer = (low: number, high: number) =>
  z
    .string()
    .regex(/^\d{1,9}$/)
    .refine((value) => Number(value) >= low && Number(value) <= high);
const common = z
  .object({
    title: title.optional(),
    currency: currency.optional(),
    date: timestamp.optional(),
    amount: money.optional(),
    notes: z.string().max(4096).optional(),
    category: z.string().max(400).optional(),
    account: identifier,
    destination: identifier,
    type: z.string().max(100).optional(),
  })
  .catchall(z.string().max(4096));
const named = common.extend({ title });
const schedule = {
  frequency: z
    .enum([
      'daily',
      'weekly',
      'biweekly',
      'monthly',
      'custom',
      'irregular',
      'annual',
      'once',
      'cycle',
      '',
    ])
    .optional(),
  days: integer(1, 3660).or(z.literal('')).optional(),
};
const datedFinancial = common.extend({ amount: positive, date: timestamp });
const bill = datedFinancial.extend({ title, ...schedule });
const loan = bill.extend({
  interest: nonnegative.or(z.literal('')).optional(),
  installment: nonnegative.optional(),
  apr: nonnegative.optional(),
  term: integer(1, 1200).optional(),
});
const approved = common.extend({ consent: z.literal('true') });
const contribution = datedFinancial.extend({ link: uuid });
const fraction = nonnegative.refine((x) => new Decimal(x).lte(1)).optional();
const preferences = common.extend({
  language: z.string().max(48).optional(),
  cloudAI: boolean,
  memory: boolean,
  conversationSync: boolean,
  receiptUploads: boolean,
  analytics: boolean,
});
const tx = datedFinancial.extend({
  amount: money,
  type: txTypes,
  ...schedule,
  interest: nonnegative.or(z.literal('')).optional(),
  deduction: nonnegative.optional(),
  bonus: nonnegative.optional(),
  tax: nonnegative.optional(),
  subtotal: nonnegative.optional(),
  discount: nonnegative.optional(),
  reference: z.string().max(256).optional(),
  payDayKey: z.iso.date().optional(),
  included: boolean,
  partial: boolean,
  fixed: boolean,
  link: identifier,
});
const transactionLink = common.extend({ transaction: uuid });
export const domains: Record<Kind, z.ZodType> = {
  profiles: named.extend({
    ...schedule,
    language: z.string().max(48).optional(),
    country: z.string().max(100).optional(),
    timezone: z.string().min(1).max(80).optional(),
    income: nonnegative.optional(),
    target: nonnegative.optional(),
    fixedEstimate: nonnegative.optional(),
    loans: nonnegative.optional(),
    payments: nonnegative.optional(),
    payday: integer(1, 31).optional(),
  }),
  preferences,
  accounts: named.extend({
    amount: money,
    type: z
      .enum(['cash', 'bank', 'credit', 'debit', 'wallet', 'savings', 'investment', 'custom'])
      .optional(),
    archived: boolean,
  }),
  incomes: bill,
  'salary-cycles': common.extend({ date: timestamp, ...schedule }),
  salaries: datedFinancial.extend({
    ...schedule,
    deduction: nonnegative.optional(),
    bonus: nonnegative.optional(),
  }),
  transactions: tx,
  'transaction-entries': transactionLink.extend({ amount: money }),
  categories: named,
  'transaction-tags': transactionLink.extend({ title }),
  transfers: datedFinancial,
  budgets: named.extend({
    ...schedule,
    amount: nonnegative,
    percent: nonnegative.refine((n) => new Decimal(n).gt(0) && new Decimal(n).lte(100)).optional(),
    rollover: boolean,
  }),
  'budget-allocations': common.extend({ amount: nonnegative, budget: uuid }),
  'recurring-bills': bill,
  subscriptions: bill,
  'savings-goals': named.extend({
    amount: positive,
    saved: nonnegative.optional(),
    monthly: nonnegative.optional(),
  }),
  'goal-contributions': contribution,
  debts: loan,
  'debt-payments': contribution.extend({ interest: nonnegative.or(z.literal('')).optional() }),
  receivables: loan,
  'financial-snapshots': common.extend({ date: timestamp, currency, amount: money }),
  'financial-score-history': common.extend({
    date: timestamp,
    currency,
    version: z.literal('wellness-v1'),
    amount: integer(0, 100),
    saving: fraction,
    budgets: fraction,
    emergency: fraction,
    debt: fraction,
    bills: fraction,
    goals: fraction,
  }),
  'investment-watchlists': named.extend({
    amount: nonnegative.optional(),
    type: z.enum(['above', 'below']).optional(),
  }),
  'financial-scenarios': named.extend({
    date: timestamp,
    currency,
    amount: money,
    horizon: integer(1, 1200),
    baseIncome: optionalMoney,
    baseCosts: optionalMoney,
    newIncome: optionalMoney,
    newCost: optionalMoney,
    initial: optionalMoney,
    monthly: optionalMoney,
    inflation: optionalMoney,
    annual: optionalMoney,
    growth: optionalMoney,
    share: integer(0, 100).optional(),
    goal: identifier,
  }),
  habits: named.extend({ amount: positive.optional() }),
  'habit-logs': common.extend({ habit: uuid, date: timestamp, amount: nonnegative }),
  tasks: named.extend({
    priority: z.enum(['High', 'Normal', 'Low']).optional(),
    done: boolean,
    notify: boolean,
    project: identifier,
  }),
  'task-lists': named,
  'focus-sessions': common.extend({
    date: timestamp,
    amount: nonnegative,
    status: z.enum(['running', 'paused', 'complete', 'cancelled']),
    task: identifier,
  }),
  'reminder-settings': common.extend({
    enabled: boolean,
    time: z
      .string()
      .regex(/^(?:[01]\d|2[0-3]):[0-5]\d$/)
      .optional(),
  }),
  'ai-conversations': approved.extend({ title }),
  'ai-messages': approved.extend({
    notes: z.string().min(1),
    type: z.enum(['user', 'assistant']),
    thread: z.string().max(100).optional(),
  }),
  'ai-memories': approved
    .extend({ notes: z.string().min(1).max(240).optional() })
    .refine((d) => Boolean(d.title || d.notes)),
  'notification-preferences': common.extend({
    enabled: boolean,
    notificationAmounts: boolean,
    showAmounts: boolean,
  }),
};
export function checkFields({ kind, data, deleted, recordId }: Mutation, userId: string) {
  if (kind === 'profiles' && recordId !== userId)
    throw new BadRequestException('Profile ID must match your account');
  if (deleted) {
    if (Object.keys(data).length) throw new BadRequestException('Deletion data must be empty');
    return;
  }
  if (!Object.keys(data).length) throw new BadRequestException('Empty record');
  parse(domains[kind], data);
  if (data.timezone)
    try {
      new Intl.DateTimeFormat('en', { timeZone: data.timezone });
    } catch {
      throw new BadRequestException('Invalid timezone');
    }
  if (data.frequency === 'custom' && !data.days)
    throw new BadRequestException('Custom interval requires days');
  if (kind === 'transactions') {
    const amount = new Decimal(data.amount!);
    if (data.type !== 'adjustment' && amount.lte(0))
      throw new BadRequestException('Positive amount required');
    if (
      data.type === 'salary' &&
      amount
        .plus(data.bonus ?? 0)
        .minus(data.deduction ?? 0)
        .lte(0)
    )
      throw new BadRequestException('Net pay must be positive');
    if (data.interest && amount.lt(data.interest))
      throw new BadRequestException('Interest exceeds payment');
  }
  if (
    (kind === 'transfers' || (kind === 'transactions' && data.type === 'transfer')) &&
    (data.account || '').toLowerCase() === (data.destination || '').toLowerCase()
  )
    throw new BadRequestException('Choose two different accounts');
  if (kind === 'budgets' && new Decimal(data.amount!).isZero() && !data.percent)
    throw new BadRequestException('Budget needs an amount or percentage');
  if (kind === 'financial-score-history') {
    const components = Object.fromEntries(
      Object.keys(wellnessInput.shape.components.shape).map((key) => [key, data[key] ?? null]),
    );
    const expected = wellness(parse(wellnessInput, { components }));
    if (expected.score !== Number(data.amount))
      throw new BadRequestException('Score does not match measured components');
  }
}
