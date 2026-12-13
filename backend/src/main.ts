import { createApp } from './app';
import { ENV, Environment } from './common/env';

async function start() {
  const app = await createApp();
  app.enableShutdownHooks();
  const { PORT, NODE_ENV } = app.get<Environment>(ENV);
  await app.listen(PORT, ['development', 'test'].includes(NODE_ENV) ? '127.0.0.1' : '0.0.0.0');
  console.info('LIVORA listening on port ' + PORT);
}
start().catch(() => {
  console.error('Startup failed. Check environment, database connectivity and port.');
  process.exitCode = 1;
});
