import { CanActivate, ExecutionContext, Inject, Injectable, UnauthorizedException } from '@nestjs/common';
import { User } from '@prisma/client';
import { createHash, randomUUID } from 'node:crypto';
import jwt from 'jsonwebtoken';
import { z } from 'zod';
import { Database, Transaction } from '../common/database';
import { ENV, Environment } from '../common/env';
import { AuthRequest, Identity } from '../common/http';

const issuer = 'livora';
const digest = (value: string) => createHash('sha256').update(value).digest('hex');
const claims = z.object({ sub: z.uuid(), sid: z.uuid(), jti: z.uuid(), exp: z.number() });
export const publicUser = ({ id, email, name }: User) => ({ userId: id, email, name });
const sessionLifetime = 30 * 24 * 60 * 60 * 1000;

@Injectable()
export class Sessions implements CanActivate {
  constructor(
    private db: Database,
    @Inject(ENV) private env: Environment,
  ) {}
  private verify(token: string, audience: 'access' | 'refresh'): Identity {
    try {
      const key = audience === 'access' ? this.env.JWT_ACCESS_SECRET : this.env.JWT_REFRESH_SECRET;
      const { sub, sid } = claims.parse(
        jwt.verify(token, key, { algorithms: ['HS256'], issuer, audience }),
      );
      return { userId: sub, sessionId: sid };
    } catch {
      throw new UnauthorizedException();
    }
  }
  async canActivate(context: ExecutionContext) {
    const req = context.switchToHttp().getRequest<AuthRequest>();
    const token = /^Bearer ([\w.-]{1,2048})$/i.exec(req.headers.authorization ?? '')?.[1];
    if (!token) throw new UnauthorizedException();
    const identity = this.verify(token, 'access');
    const active = await this.db.session.findFirst({
      where: {
        id: identity.sessionId,
        userId: identity.userId,
        revokedAt: null,
        expiresAt: { gt: new Date() },
      },
    });
    if (!active) throw new UnauthorizedException();
    req.identity = identity;
    return true;
  }
  private async issue(tx: Transaction, user: User, sid: string, expiresAt: Date) {
    const common = { issuer, algorithm: 'HS256' as const, subject: user.id };
    const accessToken = jwt.sign({ sid }, this.env.JWT_ACCESS_SECRET, {
      ...common,
      jwtid: randomUUID(),
      audience: 'access',
      expiresIn: '15m',
    });
    const refreshToken = jwt.sign(
      { sid, exp: Math.floor(expiresAt.getTime() / 1000) },
      this.env.JWT_REFRESH_SECRET,
      { ...common, jwtid: randomUUID(), audience: 'refresh' },
    );
    await tx.refreshToken.create({ data: { sessionId: sid, digest: digest(refreshToken) } });
    return { ...publicUser(user), accessToken, refreshToken };
  }
  async start(tx: Transaction, user: User, deviceName: string) {
    const { id, expiresAt } = await tx.session.create({
      data: { userId: user.id, deviceName, expiresAt: new Date(Date.now() + sessionLifetime) },
    });
    return this.issue(tx, user, id, expiresAt);
  }
  async rotate(token: string) {
    const { userId, sessionId } = this.verify(token, 'refresh');
    const result = await this.db.withOwner(userId, async (tx) => {
      const session = await tx.session.findFirst({
        where: { id: sessionId, userId, revokedAt: null, expiresAt: { gt: new Date() } },
        include: { user: true },
      });
      if (!session) return null;
      const claimed = await tx.refreshToken.updateMany({
        where: { digest: digest(token), sessionId, usedAt: null },
        data: { usedAt: new Date() },
      });
      if (claimed.count !== 1) {
        await this.revoke(tx, userId, sessionId);
        await tx.audit.create({ data: { userId, event: 'refresh-reuse' } });
        return null; // commit revocation before returning 401
      }
      return this.issue(tx, session.user, sessionId, session.expiresAt);
    });
    if (!result) throw new UnauthorizedException();
    return result;
  }
  async revoke(tx: Transaction, userId: string, sessionId?: string) {
    await tx.session.updateMany({
      where: { id: sessionId, userId, revokedAt: null },
      data: { revokedAt: new Date() },
    });
    return { ok: true };
  }
  list({ userId, sessionId }: Identity) {
    return this.db.session
      .findMany({
        where: { userId, revokedAt: null, expiresAt: { gt: new Date() } },
        select: { id: true, deviceName: true, createdAt: true },
        orderBy: { createdAt: 'desc' },
      })
      .then((list) => list.map((item) => ({ ...item, current: sessionId === item.id })));
  }
}
