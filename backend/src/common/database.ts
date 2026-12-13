import {
  Inject,
  Injectable,
  OnApplicationShutdown,
  OnModuleInit,
  UnauthorizedException,
} from '@nestjs/common';
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient, Prisma } from '@prisma/client';
import { setTimeout as wait } from 'node:timers/promises';
import { ENV, Environment } from './env';

export type Transaction = Prisma.TransactionClient;
@Injectable()
export class Database extends PrismaClient implements OnModuleInit, OnApplicationShutdown {
  constructor(@Inject(ENV) env: Environment) {
    super({
      adapter: new PrismaPg({
        connectionString: env.DATABASE_URL,
        connectionTimeoutMillis: 4000,
        max: 12,
      }),
      log: [],
    });
  }
  async onModuleInit() {
    for (let attempt = 0; ; attempt++) {
      try {
        await this.$queryRaw`SELECT 1`;
        return;
      } catch {
        if (attempt >= 4) throw new Error('Database unavailable');
        await wait(300 * 2 ** attempt);
      }
    }
  }
  async onApplicationShutdown() {
    await this.$disconnect();
  }

  // Every mutation for one owner allocates a cursor under the same row lock.
  // Sequence numbers alone could commit out of order and skip changes on pull.
  withOwner<T>(id: string, fn: (tx: Transaction) => Promise<T>) {
    return this.$transaction(async (tx) => {
      const rows = await tx.$queryRaw<
        { id: string }[]
      >`SELECT id FROM users WHERE id=${id}::uuid FOR UPDATE`;
      if (!rows.length) throw new UnauthorizedException();
      return fn(tx);
    });
  }
}
