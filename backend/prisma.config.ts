import { defineConfig } from 'prisma/config';
import { config } from 'dotenv';
if (process.env.NODE_ENV !== 'test') config({ quiet: true });
export default defineConfig({
  schema: 'prisma/schema.prisma',
  migrations: { path: 'prisma/migrations', seed: 'npm run seed' },
  datasource: { url: process.env.DATABASE_URL },
});
