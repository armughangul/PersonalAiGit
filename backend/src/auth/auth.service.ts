import {
  BadRequestException,
  ConflictException,
  HttpException,
  Inject,
  Injectable,
  UnauthorizedException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { Identity } from '../common/http';
import { Prisma, Purpose } from '@prisma/client';
import { createHmac, randomInt, randomUUID, timingSafeEqual } from 'node:crypto';
import { hash, verify, argon2id } from 'argon2';
import { Database, Transaction } from '../common/database';
import { ENV, Environment } from '../common/env';
import { Delivery, EmailService } from './email';
import { Sessions } from './session';

const passwordHash = (value: string) =>
  hash(value, { type: argon2id, memoryCost: 32768, timeCost: 3, parallelism: 1 });
const ok = { ok: true };
@Injectable()
export class AuthService {
  private readonly dummy = passwordHash(randomUUID());
  constructor(
    private db: Database,
    private sessions: Sessions,
    private mail: EmailService,
    @Inject(ENV) private env: Environment,
  ) {}
  private digest(userId: string, purpose: Purpose, code: string) {
    return createHmac('sha256', this.env.JWT_REFRESH_SECRET)
      .update(['otp', userId, purpose, code].join(':'))
      .digest('hex');
  }
  async request(email: string, purpose: Purpose, registration?: { name: string; password: string }) {
    this.mail.check();
    const password = registration ? await passwordHash(registration.password) : undefined;
    const delivery = await this.db.$transaction(async (tx) => {
      // Serialize issuance even before registration creates its unique email.
      await tx.$executeRaw`SELECT pg_advisory_xact_lock(hashtextextended(${email},0))`;
      let user = await tx.user.findUnique({ where: { email } });
      if (!user && registration && password) {
        user = await tx.user.create({ data: { name: registration.name, email, passwordHash: password } });
      } else if (user) {
        await tx.$executeRaw`SELECT id FROM users WHERE id=${user.id}::uuid FOR UPDATE`;
        user = await tx.user.findUnique({ where: { email } });
      }
      if (!user || (purpose === 'verify') === Boolean(user.verifiedAt)) return;
      const userId = user.id;
      const where = { userId_purpose: { userId, purpose } };
      const prev = await tx.code.findUnique({ where });
      if (prev && Date.now() - prev.createdAt.getTime() < 60000) {
        if (registration) throw new HttpException('Please wait a minute before registering again.', 429);
        return;
      }
      if (registration && password)
        await tx.user.update({
          where: { id: userId },
          data: { passwordHash: password, name: registration.name, termsAcceptedAt: new Date() },
        });
      const code = String(randomInt(1000000)).padStart(6, '0');
      const expiresAt = new Date(Date.now() + 600000);
      const data = {
        digest: this.digest(userId, purpose, code),
        attempts: 0,
        createdAt: new Date(),
        expiresAt,
      };
      await tx.code.upsert({ where, create: { userId, purpose, ...data }, update: data });
      return { email, code, purpose, expiresAt };
    });
    if (delivery) {
      if (registration) await this.dispatch(delivery, true);
      else void this.dispatch(delivery, false);
    }
    return ok;
  }
  private async dispatch(delivery: Delivery, interactive: boolean) {
    try {
      await this.mail.deliver(delivery);
    } catch {
      console.warn('Email delivery failed');
      if (interactive)
        throw new ServiceUnavailableException('Email delivery failed. Retry in one minute.');
    }
  }
  async redeem(email: string, code: string, deviceName: string, newPassword?: string) {
    const purpose = newPassword ? 'reset' : 'verify';
    const account = await this.db.user.findUnique({ where: { email }, select: { id: true } });
    const reject = () => new BadRequestException('Invalid or expired code');
    if (!account) throw reject();
    const userId = account.id;
    const result = await this.db.withOwner(userId, async (tx) => {
      const row = await tx.code.findUnique({ where: { userId_purpose: { userId, purpose } } });
      if (!row || row.expiresAt <= new Date() || row.attempts >= 5) return null;
      if (!timingSafeEqual(Buffer.from(row.digest), Buffer.from(this.digest(userId, purpose, code)))) {
        await tx.code.update({ where: { id: row.id }, data: { attempts: { increment: 1 } } });
        return null;
      }
      await tx.code.delete({ where: { id: row.id } });
      if (newPassword) return this.replacePassword(tx, userId, newPassword);
      const user = await tx.user.update({ where: { id: userId }, data: { verifiedAt: new Date() } });
      return this.sessions.start(tx, user, deviceName);
    });
    if (!result) throw reject();
    return result;
  }
  private async requireSession(tx: Transaction, { userId, sessionId }: Identity) {
    const active = await tx.session.findFirst({
      where: { id: sessionId, userId, revokedAt: null, expiresAt: { gt: new Date() } },
      select: { deviceName: true },
    });
    if (!active) throw new UnauthorizedException();
    return active;
  }
  // The target address is bound to a single authenticated session and never
  // stored as a second login identity before both challenges are satisfied.
  async requestEmailChange(who: Identity, email: string, password: string) {
    this.mail.check();
    const { userId, sessionId } = who;
    const delivery = await this.db.withOwner(userId, async (tx) => {
      await this.requireSession(tx, who);
      const user = await tx.user.findUniqueOrThrow({ where: { id: userId } });
      if (!(await verify(user.passwordHash, password)))
        throw new UnauthorizedException('Incorrect password');
      if (await tx.user.findUnique({ where: { email }, select: { id: true } }))
        throw new ConflictException('Choose a different email address');
      const purpose = 'change' as const;
      const where = { userId_purpose: { userId, purpose } };
      const prev = await tx.code.findUnique({ where });
      if (prev && Date.now() - prev.createdAt.getTime() < 60000)
        throw new HttpException('Wait one minute before requesting another code.', 429);
      const code = String(randomInt(1000000)).padStart(6, '0');
      const expiresAt = new Date(Date.now() + 600000);
      const data = {
        digest: this.digest(userId, purpose, JSON.stringify([sessionId, email, code])),
        attempts: 0,
        expiresAt,
        createdAt: new Date(),
      };
      await tx.code.upsert({ where, create: { userId, purpose, ...data }, update: data });
      return { email, code, purpose, expiresAt };
    });
    await this.dispatch(delivery, true);
    return ok;
  }
  async confirmEmailChange(who: Identity, email: string, code: string) {
    const { userId, sessionId } = who;
    const result = await this.db
      .withOwner(userId, async (tx) => {
        const { deviceName } = await this.requireSession(tx, who);
        const row = await tx.code.findUnique({
          where: { userId_purpose: { userId, purpose: 'change' } },
        });
        if (!row || row.expiresAt <= new Date() || row.attempts >= 5) return null;
        const expected = this.digest(userId, 'change', JSON.stringify([sessionId, email, code]));
        if (!timingSafeEqual(Buffer.from(row.digest), Buffer.from(expected))) {
          await tx.code.update({ where: { id: row.id }, data: { attempts: { increment: 1 } } });
          return null;
        }
        const user = await tx.user.update({
          where: { id: userId },
          data: { email, verifiedAt: new Date() },
        });
        await tx.code.deleteMany({ where: { userId } });
        await this.sessions.revoke(tx, userId);
        await tx.audit.create({ data: { userId, event: 'email-changed' } });
        return this.sessions.start(tx, user, deviceName);
      })
      .catch((error) => {
        if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002')
          throw new ConflictException('Choose a different email address');
        throw error;
      });
    if (!result) throw new BadRequestException('Invalid or expired code');
    return result;
  }
  async login(email: string, password: string, deviceName: string) {
    const user = await this.db.user.findUnique({ where: { email } });
    if (!(await verify(user?.passwordHash ?? (await this.dummy), password)) || !user)
      throw new UnauthorizedException('Invalid email or password');
    if (!user.verifiedAt) throw new UnauthorizedException('Verify your email first');
    return this.db.withOwner(user.id, async (tx) => {
      const current = await tx.user.findUnique({ where: { id: user.id } });
      if (!current || user.passwordHash !== current.passwordHash) throw new UnauthorizedException();
      return this.sessions.start(tx, current, deviceName);
    });
  }
  private async replacePassword(tx: Transaction, userId: string, value: string) {
    await tx.user.update({ where: { id: userId }, data: { passwordHash: await passwordHash(value) } });
    await tx.code.deleteMany({ where: { userId } });
    return this.sessions.revoke(tx, userId);
  }
  async sensitive(userId: string, password: string, action: 'delete' | { newPassword: string }) {
    return this.db.withOwner(userId, async (tx) => {
      const user = await tx.user.findUniqueOrThrow({ where: { id: userId } });
      if (!(await verify(user.passwordHash, password)))
        throw new UnauthorizedException('Incorrect password');
      if (action !== 'delete') return this.replacePassword(tx, userId, action.newPassword);
      await tx.user.delete({ where: { id: userId } });
      return ok;
    });
  }
}
