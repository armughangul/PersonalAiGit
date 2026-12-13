import { BadRequestException, ConflictException } from '@nestjs/common';
import { Transaction } from '../common/database';
import type { Mutation } from './contracts';

const normalized = (value?: string) => value?.trim().normalize('NFKC').toUpperCase() || '';
export class RecordConflict extends ConflictException {
  constructor(
    readonly recordId: string,
    readonly existingRecordId?: string,
  ) {
    super(
      existingRecordId
        ? 'This salary deposit already exists. Review the original before continuing.'
        : 'Version conflict. Pull changes before resolving.',
    );
  }
}

// Caller holds the owner's row lock. Identity checks and writes are serialized
// across REST, sync, batch and concurrent clients with independent UUIDs.
export async function checkSalary(tx: Transaction, userId: string, op: Mutation) {
  const { data, recordId } = op;
  const { timezone } = await tx.user.findUniqueOrThrow({
    where: { id: userId },
    select: { timezone: true },
  });
  const profile = await tx.recordItem.findFirst({
    where: { userId, kind: 'profiles', deleted: false },
    select: { currency: true },
  });
  const localDay = new Intl.DateTimeFormat('sv-SE', {
    timeZone: timezone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  });
  const day = (row: Record<string, string>) => row.payDayKey || localDay.format(new Date(row.date!));
  if (data.payDayKey && Math.abs(Date.parse(data.date!) - Date.parse(data.payDayKey)) > 2 * 86400000)
    throw new BadRequestException('Pay day does not match deposit date');
  const reference = normalized(data.reference);
  const currency = data.currency ?? profile?.currency;
  const others = await tx.recordItem.findMany({
    where: {
      userId,
      kind: 'transactions',
      deleted: false,
      recordId: { not: recordId },
      data: { path: ['type'], equals: 'salary' },
      amount: reference ? undefined : data.amount,
    },
    select: { recordId: true, currency: true, data: true },
  });
  for (const row of others) {
    const previous = row.data as Record<string, string>;
    if ((row.currency ?? profile?.currency) !== currency || normalized(previous.reference) !== reference)
      continue;
    if (
      reference ||
      (normalized(previous.account) === normalized(data.account) && day(previous) === day(data))
    )
      throw new RecordConflict(recordId, row.recordId);
  }
}
