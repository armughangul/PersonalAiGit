import {defineRailway, postgres, project, service} from 'railway/iac';

// Optional CLI-managed project only. Never apply this graph to the GitHub-linked service.
export default defineRailway(ctx => {
  const database = postgres('Postgres');
  const api = service('livora-api', {
    build: {
      builder: 'RAILPACK',
      buildCommand: 'npm run generate && npm run build',
    },
    preDeploy: 'npx prisma migrate deploy && npm run seed',
    start: 'npm start',
    healthcheck: '/api/v1/health/ready',
    healthcheckTimeout: 90,
    deploy: {restartPolicyType: 'ON_FAILURE', restartPolicyMaxRetries: 5},
    replicas: 1,
    env: {
      NODE_ENV: ctx.isEnvironment('production') ? 'production' : 'staging',
      DATABASE_URL: database.env.DATABASE_URL,
      JWT_ACCESS_SECRET: {generator: '${{secret(64)}}', isSealed: true},
      JWT_REFRESH_SECRET: {generator: '${{secret(64)}}', isSealed: true},
    },
  });
  return project('LIVORA', {
    resources: [database, api],
    variables: {
      ignore: [
        'RAILWAY_*',
        'NPM_CONFIG_*',
        'GEMINI_*',
        'RESEND_API_KEY',
        'EMAIL_*',
        'APP_BASE_URL',
        'MARKET_DATA_*',
        'AI_DAILY_*',
        'AI_USER_DAILY_USD',
        'AI_PROJECT_DAILY_USD',
        'ALLOWED_ORIGINS',
        'S3_*',
      ],
    },
  });
});
