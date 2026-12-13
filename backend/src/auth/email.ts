import { Inject, Injectable, ServiceUnavailableException } from '@nestjs/common';
import { Purpose } from '@prisma/client';
import { createHash, randomUUID } from 'node:crypto';
import { mkdir, rename, writeFile } from 'node:fs/promises';
import { ENV, Environment } from '../common/env';

export type Delivery = { email: string; purpose: Purpose; code: string; expiresAt: Date };
@Injectable()
export class EmailService {
  constructor(@Inject(ENV) private env: Environment) {}
  check() {
    if (this.env.EMAIL_PROVIDER === 'local') return;
    if (this.env.EMAIL_PROVIDER !== 'resend' || !this.env.EMAIL_FROM || !this.env.RESEND_API_KEY)
      throw new ServiceUnavailableException('Email delivery is unavailable');
  }
  async deliver({ email, purpose, code, expiresAt }: Delivery) {
    this.check();
    if (this.env.EMAIL_PROVIDER === 'local') {
      const dir = '.local/outbox';
      await mkdir(dir, { recursive: true, mode: 0o700 });
      const target = dir + '/' + createHash('sha256').update(email).digest('hex') + '.json';
      const tmp = dir + '/' + randomUUID();
      await writeFile(tmp, JSON.stringify({ purpose, code, expiresAt }), { mode: 0o600, flag: 'wx' });
      return rename(tmp, target);
    }
    const subject =
      purpose === 'change'
        ? 'Confirm your new LIVORA email'
        : purpose === 'verify'
          ? 'Verify your LIVORA email'
          : 'Reset your LIVORA password';
    const response = await fetch('https://api.resend.com/emails', {
      method: 'POST',
      signal: AbortSignal.timeout(8000),
      redirect: 'error',
      headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + this.env.RESEND_API_KEY },
      body: JSON.stringify({
        from: this.env.EMAIL_FROM,
        to: [email],
        subject,
        text:
          subject +
          ' with code ' +
          code +
          '. It expires in 10 minutes. Never share this code. If you did not request it, ignore this email.',
      }),
    });
    if (!response.ok) throw new ServiceUnavailableException('Email delivery failed');
  }
}
