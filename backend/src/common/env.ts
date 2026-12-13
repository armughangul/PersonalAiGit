import { config } from 'dotenv';
import { z } from 'zod';

// USD strings are parsed as decimals and never as binary floating point.
const dollars = z
  .string()
  .regex(/^\d{1,7}(?:\.\d{1,6})?$/)
  .or(z.literal(''))
  .optional();
const schema = z.object({
  NODE_ENV: z.enum(['development', 'test', 'staging', 'production']).default('development'),
  PORT: z.coerce.number().int().min(1).max(65535).default(3000),
  DATABASE_URL: z.url({ protocol: /^postgres(ql)?$/ }),
  JWT_ACCESS_SECRET: z.string().trim().min(32),
  JWT_REFRESH_SECRET: z.string().trim().min(32),
  EMAIL_PROVIDER: z.enum(['', 'local', 'resend']).default(''),
  EMAIL_FROM: z
    .string()
    .max(200)
    .regex(/^[^\r\n]*$/)
    .optional(),
  RESEND_API_KEY: z.string().optional(),
  GEMINI_API_KEY: z.string().optional(),
  GEMINI_TEXT_MODEL: z
    .string()
    .regex(/^(gemini-[\w.-]+)?$/)
    .optional(),
  AI_USER_DAILY_USD: dollars,
  AI_PROJECT_DAILY_USD: dollars,
  GEMINI_MAX_USD_PER_MILLION_TOKENS: dollars,
  AI_DAILY_REQUESTS: z.coerce.number().int().min(0).max(500).default(10),
  AI_DAILY_TOKENS: z.coerce.number().int().min(0).max(1000000).default(30000),
  ALLOWED_ORIGINS: z
    .string()
    .default('')
    .transform((value) =>
      value
        .split(',')
        .map((s) => s.trim())
        .filter(Boolean),
    )
    .pipe(z.array(z.httpUrl())),
  MARKET_DATA_PROVIDER: z.enum(['', 'ecb']).default(''),
});
export function environment() {
  if (process.env.NODE_ENV !== 'test') config({ quiet: true });
  const parsed = schema.safeParse(process.env);
  if (!parsed.success)
    throw new Error(
      'Invalid configuration for ' + parsed.error.issues.map((issue) => issue.path.join('.')).join(', '),
    );
  const env = parsed.data;
  if (env.JWT_ACCESS_SECRET === env.JWT_REFRESH_SECRET) throw new Error('Use distinct JWT keys');
  if (env.EMAIL_PROVIDER === 'local' && !['development', 'test'].includes(env.NODE_ENV))
    throw new Error('Local email is restricted to development');
  if (
    (env.AI_USER_DAILY_USD || env.AI_PROJECT_DAILY_USD) &&
    !Number(env.GEMINI_MAX_USD_PER_MILLION_TOKENS)
  )
    throw new Error('USD limits require a positive configured maximum rate');
  return env;
}
export type Environment = ReturnType<typeof environment>;
export const ENV = Symbol('environment');
