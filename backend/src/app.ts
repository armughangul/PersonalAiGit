import 'reflect-metadata';
import { AnalyticsController } from './analytics/controller';
import { FinancialAnalysisService } from './analytics/finance';
import { AIController } from './ai/controller';
import { ECBProvider, InvestmentResearchService } from './ai/investments';
import { AIOrchestrator, AIResponseValidationService, GeminiService } from './ai/gemini';
import { Controller, Get, Module, ServiceUnavailableException } from '@nestjs/common';
import { APP_GUARD, NestFactory } from '@nestjs/core';
import { ThrottlerGuard, ThrottlerModule, SkipThrottle } from '@nestjs/throttler';
import { DocumentBuilder, SwaggerModule, OpenAPIObject } from '@nestjs/swagger';
import { NestExpressApplication } from '@nestjs/platform-express';
import helmet from 'helmet';
import { Request, Response, NextFunction, json } from 'express';
import { randomUUID } from 'node:crypto';
import { AuthController, UsersController, Authenticated } from './auth/auth.controller';
import { AuthService } from './auth/auth.service';
import { Sessions } from './auth/session';
import { EmailService } from './auth/email';
import { Database } from './common/database';
import { ENV, Environment, environment } from './common/env';
import { ApiErrors, Contract } from './common/http';
import { z } from 'zod';
import { SyncController, resourceControllers } from './synchronization/controllers';
import { Records } from './synchronization/records';

@Controller()
class SystemController {
  constructor(private db: Database) {}
  @SkipThrottle()
  @Get('health')
  @Contract(null, z.object({ status: z.literal('ok') }))
  health() {
    return { status: 'ok' };
  }
  @SkipThrottle()
  @Get('health/ready')
  @Contract(null, z.object({ status: z.literal('ready') }))
  async ready() {
    try {
      await this.db.user.findFirst({ select: { id: true } });
      return { status: 'ready' };
    } catch {
      throw new ServiceUnavailableException('Database unavailable');
    }
  }
  @Authenticated()
  @Get('defaults')
  @Contract(null, z.record(z.string(), z.unknown()))
  async defaults() {
    const settings = await this.db.defaultSetting.findMany();
    return Object.fromEntries(settings.map((x) => [x.key, x.value]));
  }
}

@Module({
  imports: [ThrottlerModule.forRoot([{ ttl: 60000, limit: 240 }])],
  controllers: [
    SystemController,
    AuthController,
    UsersController,
    SyncController,
    AnalyticsController,
    AIController,
    ...resourceControllers,
  ],
  providers: [
    { provide: APP_GUARD, useClass: ThrottlerGuard },
    { provide: ENV, useFactory: environment },
    Database,
    EmailService,
    Sessions,
    AuthService,
    Records,
    FinancialAnalysisService,
    AIOrchestrator,
    AIResponseValidationService,
    GeminiService,
    InvestmentResearchService,
    ECBProvider,
  ],
})
class AppModule {}

export async function createApp(inspect?: (doc: OpenAPIObject) => void) {
  const app = await NestFactory.create<NestExpressApplication>(AppModule, {
    bodyParser: false,
    logger: false,
    abortOnError: false,
  });
  const env = app.get<Environment>(ENV);
  app.disable('x-powered-by');
  if (process.env.RAILWAY_ENVIRONMENT_ID) app.set('trust proxy', 1);
  app.use(helmet());
  app.use((_req: Request, res: Response, next: NextFunction) => {
    res.setHeader('X-Request-Id', randomUUID());
    res.setHeader('Cache-Control', 'no-store');
    next();
  });
  app.use((req: Request, res: Response, next: NextFunction) => {
    if (
      req.headers['x-livora-lab-only'] !== undefined &&
      (env.NODE_ENV !== 'development' ||
        env.EMAIL_PROVIDER !== 'local' ||
        /^\/api\/v1\/ai(?:\/|$)/i.test(req.path))
    ) {
      res
        .status(403)
        .json({
          code: 'LAB_DISABLED',
          statusCode: 403,
          requestId: res.getHeader('X-Request-Id'),
          message: 'Local development mode required',
        });
      return;
    }
    next();
  });
  if (env.ALLOWED_ORIGINS.length) app.enableCors({ origin: env.ALLOWED_ORIGINS, credentials: false });
  app.use('/api/v1/sync/batch', json({ limit: '512kb', inflate: false }));
  app.use(json({ limit: '64kb', inflate: false }));
  app.use((err: { status?: number }, _req: Request, res: Response, _next: NextFunction) => {
    const statusCode = err.status === 413 ? 413 : 400;
    res.status(statusCode).json({
      message: 'Invalid JSON body',
      code: 'INVALID_BODY',
      requestId: res.getHeader('X-Request-Id'),
      statusCode,
    });
  });
  app.useGlobalFilters(new ApiErrors());
  app.setGlobalPrefix('api/v1');
  const doc = SwaggerModule.createDocument(
    app,
    new DocumentBuilder().setTitle('LIVORA').setVersion('1.0').addBearerAuth().build(),
  );
  doc.components ??= {};
  doc.components.schemas ??= {};
  doc.components.schemas.ApiError = {
    type: 'object',
    properties: {
      requestId: { type: 'string', format: 'uuid' },
      message: { type: 'string' },
      code: { type: 'string' },
      recordId: { type: 'string', format: 'uuid' },
      existingRecordId: { type: 'string', format: 'uuid' },
      statusCode: { type: 'integer' },
    },
    required: ['requestId', 'message', 'code', 'statusCode'],
  };
  for (const path of Object.values(doc.paths)) {
    for (const method of ['get', 'post', 'patch', 'delete'] as const) {
      const operation = path[method];
      if (operation)
        operation.responses.default = {
          description: 'Request failed',
          content: { 'application/json': { schema: { $ref: '#/components/schemas/ApiError' } } },
        };
    }
  }
  SwaggerModule.setup('api/v1/docs', app, doc, {
    ui: false,
    jsonDocumentUrl: 'api/v1/openapi.json',
    raw: ['json'],
  });
  inspect?.(doc);
  return app;
}
