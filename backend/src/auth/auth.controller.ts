import {
  Body,
  Controller,
  Delete,
  Get,
  HttpCode,
  Param,
  Patch,
  Post,
  Req,
  UseGuards,
  applyDecorators,
} from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { ApiBearerAuth } from '@nestjs/swagger';
import { z } from 'zod';
import { AuthRequest, Contract, label, parse, uuid } from '../common/http';
import { Database } from '../common/database';
import { AuthService } from './auth.service';
import { Sessions, publicUser } from './session';

export const Authenticated = () => applyDecorators(ApiBearerAuth(), UseGuards(Sessions));
const submit = (path: string) => applyDecorators(Post(path), HttpCode(200));
const email = z.string().trim().toLowerCase().pipe(z.email().max(254));
const challenge = z.strictObject({ email });
const password = z.string().min(10).max(128);
const deviceName = label.default('LIVORA');
const register = challenge.extend({ password, name: label, termsAccepted: z.literal(true) });
const login = challenge.extend({ password, deviceName });
const code = z.string().regex(/^\d{6}$/);
const verify = challenge.extend({ code, deviceName });
const changeEmail = challenge.extend({ currentPassword: password });
const emailProof = challenge.extend({ code });
const reset = challenge.extend({ code, newPassword: password });
const change = z.strictObject({ currentPassword: password, newPassword: password });
const refresh = z.strictObject({ refreshToken: z.string().min(1).max(2048) });
const publicAccount = z.object({ userId: uuid, name: label, email });
const session = publicAccount.extend({ accessToken: z.string(), refreshToken: z.string() });
const profile = z.strictObject({
  name: label.optional(),
  timezone: z
    .string()
    .max(80)
    .refine((value) => {
      try {
        new Intl.DateTimeFormat('en', { timeZone: value });
        return true;
      } catch {
        return false;
      }
    })
    .optional(),
});
const remove = z.strictObject({ password });

@Controller('auth')
@Throttle({ default: { limit: 10, ttl: 60000 } })
export class AuthController {
  constructor(
    private auth: AuthService,
    private sessions: Sessions,
    private db: Database,
  ) {}
  @submit('register')
  @Contract(register)
  register(@Body() body: unknown) {
    const data = parse(register, body);
    return this.auth.request(data.email, 'verify', data);
  }
  @submit('verify-email')
  @Contract(verify, session)
  verify(@Body() body: unknown) {
    const data = parse(verify, body);
    return this.auth.redeem(data.email, data.code, data.deviceName);
  }
  @submit('resend-otp')
  @Contract(challenge)
  resend(@Body() body: unknown) {
    return this.auth.request(parse(challenge, body).email, 'verify');
  }
  @submit('forgot-password')
  @Contract(challenge)
  forgot(@Body() body: unknown) {
    return this.auth.request(parse(challenge, body).email, 'reset');
  }
  @submit('reset-password')
  @Contract(reset)
  reset(@Body() body: unknown) {
    const data = parse(reset, body);
    return this.auth.redeem(data.email, data.code, '', data.newPassword);
  }
  @submit('login')
  @Contract(login, session)
  login(@Body() body: unknown) {
    const data = parse(login, body);
    return this.auth.login(data.email, data.password, data.deviceName);
  }
  @submit('refresh')
  @Contract(refresh, session)
  refresh(@Body() body: unknown) {
    return this.sessions.rotate(parse(refresh, body).refreshToken);
  }
  @Authenticated()
  @submit('change-password')
  @Contract(change)
  change(@Req() req: AuthRequest, @Body() body: unknown) {
    const { currentPassword, newPassword } = parse(change, body);
    return this.auth.sensitive(req.identity.userId, currentPassword, { newPassword });
  }
  private revoke(req: AuthRequest, id?: string) {
    const { userId } = req.identity;
    return this.db.withOwner(userId, (tx) => this.sessions.revoke(tx, userId, id));
  }
  @Authenticated()
  @submit('logout')
  @Contract(null)
  logout(@Req() req: AuthRequest) {
    return this.revoke(req, req.identity.sessionId);
  }
  @Authenticated()
  @submit('logout-all')
  @Contract(null)
  logoutAll(@Req() req: AuthRequest) {
    return this.revoke(req);
  }
  @Authenticated()
  @Get('sessions')
  @Contract(
    null,
    z.array(z.object({ id: uuid, deviceName: label, createdAt: z.iso.datetime(), current: z.boolean() })),
  )
  list(@Req() req: AuthRequest) {
    return this.sessions.list(req.identity);
  }
  @Authenticated()
  @Delete('sessions/:id')
  @Contract(null)
  revokeOther(@Req() req: AuthRequest, @Param('id') id: string) {
    return this.revoke(req, parse(uuid, id));
  }
}

@Authenticated()
@Controller('users/me')
export class UsersController {
  constructor(
    private db: Database,
    private auth: AuthService,
  ) {}
  @Get()
  @Contract(null, publicAccount.extend({ timezone: z.string() }))
  async me(@Req() req: AuthRequest) {
    const user = await this.db.user.findUniqueOrThrow({ where: { id: req.identity.userId } });
    return { ...publicUser(user), timezone: user.timezone };
  }
  @Patch()
  @Contract(profile, publicAccount)
  async update(@Req() req: AuthRequest, @Body() body: unknown) {
    const data = parse(profile, body);
    return publicUser(await this.db.user.update({ where: { id: req.identity.userId }, data }));
  }
  @Delete()
  @Contract(remove)
  remove(@Req() req: AuthRequest, @Body() body: unknown) {
    return this.auth.sensitive(req.identity.userId, parse(remove, body).password, 'delete');
  }
  @submit('change-email')
  @Throttle({ default: { limit: 5, ttl: 60000 } })
  @Contract(changeEmail)
  requestChange(@Req() req: AuthRequest, @Body() body: unknown) {
    const { email, currentPassword } = parse(changeEmail, body);
    return this.auth.requestEmailChange(req.identity, email, currentPassword);
  }

  @submit('verify-email-change')
  @Throttle({ default: { limit: 10, ttl: 60000 } })
  @Contract(emailProof, session)
  finishChange(@Req() req: AuthRequest, @Body() body: unknown) {
    const { email, code } = parse(emailProof, body);
    return this.auth.confirmEmailChange(req.identity, email, code);
  }

  @Get('export')
  @Throttle({ default: { limit: 3, ttl: 60000 } })
  async export(@Req() req: AuthRequest) {
    const owner = await this.db.user.findUniqueOrThrow({
      where: { id: req.identity.userId },
      select: {
        id: true,
        name: true,
        email: true,
        timezone: true,
        createdAt: true,
        verifiedAt: true,
        termsAcceptedAt: true,
        records: {
          select: {
            kind: true,
            recordId: true,
            data: true,
            version: true,
            deleted: true,
            createdAt: true,
            updatedAt: true,
          },
        },
        sessions: { select: { deviceName: true, createdAt: true, expiresAt: true, revokedAt: true } },
        audit: true,
        usage: true,
      },
    });
    return { exportedAt: new Date(), ...owner };
  }
}
