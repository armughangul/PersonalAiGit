import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { RecordConflict, checkSalary } from './salary';
import { createHash, randomUUID } from 'node:crypto';
import { Prisma, RecordItem } from '@prisma/client';
import { z } from 'zod';
import { Database, Transaction } from '../common/database';
import { Mutation, Kind, checkFields, isFinancial, listing } from './contracts';

const view = ({ recordId, kind, version, deleted, data }: RecordItem) => ({
  recordId,
  kind,
  version,
  deleted,
  data,
});
function digest({ recordId, kind, baseVersion, deleted, data }: Mutation) {
  return createHash('sha256')
    .update(
      JSON.stringify([
        recordId,
        kind,
        baseVersion,
        deleted,
        Object.keys(data)
          .sort()
          .map((k) => [k, data[k]]),
      ]),
    )
    .digest('hex');
}
@Injectable()
export class Records {
  constructor(private db: Database) {}
  push(userId: string, op: Mutation) {
    checkFields(op, userId);
    return this.db.withOwner(userId, (tx) => this.write(tx, userId, op));
  }
  batch(userId: string, mutations: Mutation[]) {
    const ids = new Set<string>();
    for (const op of mutations) {
      checkFields(op, userId);
      if (ids.has(op.operationId)) throw new BadRequestException('A batch needs distinct operation IDs');
      ids.add(op.operationId);
    }
    return this.db.withOwner(userId, async (tx) => {
      const versions: number[] = [];
      for (const op of mutations) versions.push((await this.write(tx, userId, op)).version);
      return { versions };
    });
  }
  private async write(tx: Transaction, userId: string, op: Mutation) {
    const { operationId, recordId, kind, baseVersion, deleted } = op;
    const hash = digest(op);
    const prior = await tx.operation.findUnique({
      where: { userId_operationId: { userId, operationId } },
    });
    if (prior) {
      if (prior.digest !== hash)
        throw new ConflictException('Operation ID already used for a different change');
      return { version: prior.version };
    }
    const where = { userId_recordId: { userId, recordId } };
    const row = await tx.recordItem.findUnique({ where });
    if (baseVersion !== (row?.version ?? 0) || (row && row.kind !== kind))
      throw new RecordConflict(recordId);
    if (!row && deleted) throw new NotFoundException();
    const data = deleted ? {} : op.data;
    if (!deleted && (isFinancial(kind) || kind === 'transfers')) {
      if (kind === 'transactions' && data.type === 'salary') await checkSalary(tx, userId, op);
      const refs = new Set(
        [data.account, data.destination]
          .filter((id): id is string => Boolean(id))
          .map((id) => id.toLowerCase()),
      );
      if (refs.size) {
        const accounts = await tx.recordItem.findMany({
          select: { currency: true },
          where: { userId, kind: 'accounts', recordId: { in: [...refs] }, deleted: false },
        });
        if (accounts.length !== refs.size) throw new BadRequestException('Choose an available account');
        const currencies = new Set([...accounts.map((a) => a.currency), data.currency].filter(Boolean));
        if (currencies.size > 1)
          throw new BadRequestException('Account and record currencies must agree');
      }
    }
    const targets: Partial<Record<Kind, [string, string]>> = {
      'transaction-tags': ['transaction', 'transactions'],
      'transaction-entries': ['transaction', 'transactions'],
      'budget-allocations': ['budget', 'budgets'],
      'goal-contributions': ['link', 'savings-goals'],
      'debt-payments': ['link', 'debts'],
      'habit-logs': ['habit', 'habits'],
    };
    const target = targets[kind];
    if (target && !deleted) {
      const [field, parent] = target;
      const linked = await tx.recordItem.findFirst({
        where: { userId, recordId: data[field]!, kind: parent, deleted: false },
        select: { currency: true },
      });
      if (!linked || (linked.currency && data.currency && linked.currency !== data.currency))
        throw new BadRequestException('Invalid linked record');
    }
    const version = baseVersion + 1;
    const { cursor } = await tx.user.update({
      where: { id: userId },
      data: { cursor: { increment: 1 }, timezone: kind === 'profiles' ? data.timezone : undefined },
      select: { cursor: true },
    });
    const change = {
      kind,
      version,
      deleted,
      data,
      cursor,
      title: data.title ?? null,
      amount: data.amount ?? null,
      currency: data.currency ?? null,
      happenedAt: data.date ? new Date(data.date) : null,
    };
    await tx.recordItem.upsert({ where, create: { userId, recordId, ...change }, update: change });
    await tx.operation.create({ data: { userId, operationId, recordId, digest: hash, version } });
    await tx.audit.create({
      data: {
        userId,
        event: kind + (deleted ? '.deleted' : '.saved'),
        recordId,
        version,
        snapshot: isFinancial(kind) ? data : undefined,
      },
    });
    return { version };
  }
  async clearMemories(userId: string) {
    return this.db.withOwner(userId, async (tx) => {
      const items = await tx.recordItem.findMany({
        where: { userId, kind: 'ai-memories', deleted: false },
      });
      for (const row of items)
        await this.write(tx, userId, {
          operationId: randomUUID(),
          recordId: row.recordId,
          kind: 'ai-memories',
          baseVersion: row.version,
          deleted: true,
          data: {},
        });
      return { ok: true };
    });
  }
  async find(userId: string, kind: Kind, recordId: string) {
    const row = await this.db.recordItem.findFirst({ where: { userId, recordId, kind, deleted: false } });
    if (!row) throw new NotFoundException();
    return view(row);
  }
  async page(userId: string, options: z.output<typeof listing>, kind?: Kind) {
    const { q, currency, from, to, cursor, limit } = options;
    const criteria: Prisma.RecordItemWhereInput = {
      userId,
      kind,
      deleted: kind ? false : undefined,
      cursor: { gt: BigInt(cursor) },
      currency,
    };
    if (q) criteria.title = { contains: q.replace(/[\\_%]/g, '\\$&'), mode: 'insensitive' };
    if (from || to) criteria.happenedAt = { gte: from, lt: to };
    const rows = await this.db.recordItem.findMany({
      where: criteria,
      orderBy: { cursor: 'asc' },
      take: limit + 1,
    });
    const hasMore = rows.length > limit;
    if (hasMore) rows.pop();
    return { cursor: rows.at(-1)?.cursor.toString() ?? cursor, hasMore, records: rows.map(view) };
  }
  async status(userId: string) {
    const owner = await this.db.user.findUnique({ where: { id: userId }, select: { cursor: true } });
    if (!owner) throw new BadRequestException('Account unavailable');
    return { cursor: owner.cursor.toString() };
  }
}
