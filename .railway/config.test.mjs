import {test} from 'node:test';
import assert from 'node:assert/strict';
import {createRailwayContext, project} from 'railway/iac';
import config from './railway.ts';

for (const environment of ['staging', 'production']) {
  test(
    environment +
      ' resolves one private database and an independently deployed API',
    async () => {
      const definition = await config(
        createRailwayContext({environment}),
        project,
      );
      assert.equal(definition.resources.length, 2);
      const [db, service] = definition.resources;
      assert.equal(db.engine, 'postgres');
      assert.equal(db.networking, undefined);
      assert.equal(service.source, undefined);
      assert.equal(service.deploy.healthcheckPath, '/api/v1/health/ready');
      assert.ok(
        service.deploy.preDeployCommand[0].includes('prisma migrate deploy'),
      );
      assert.deepEqual(service.variables.DATABASE_URL, {
        type: 'reference',
        resource: 'database.Postgres',
        output: 'DATABASE_URL',
      });
      assert.ok(
        !JSON.stringify(service.variables).includes('DATABASE_PUBLIC_URL'),
      );
      assert.equal(service.variables.JWT_ACCESS_SECRET.value.isSealed, true);
      assert.equal(service.variables.JWT_REFRESH_SECRET.value.isSealed, true);
    },
  );
}
