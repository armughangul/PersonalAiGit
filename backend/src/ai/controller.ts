import { Body, Controller, Delete, Get, HttpCode, Post, Req, applyDecorators } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { ApiBody } from '@nestjs/swagger';
import { z } from 'zod';
import { Authenticated } from '../auth/auth.controller';
import { contracts, result } from '../common/contracts';
import { AuthRequest, jsonSchema, parse, Contract } from '../common/http';
import { Database } from '../common/database';
import { currency } from '../synchronization/contracts';
import { Records } from '../synchronization/records';
import {
  affordability,
  allowance,
  Fields,
  FinancialAnalysisService,
  period,
  recommendation,
} from '../analytics/finance';
import { AIOrchestrator } from './gemini';
import { InvestmentResearchService } from './investments';

const cloud = z.strictObject({
  message: z.string().trim().min(1).max(4000),
  language: z.string().trim().min(1).max(48).default('English'),
  consent: z.literal(true),
});
const chat = cloud.extend({
  includeFinancialSummary: z.boolean().default(false),
  memoryIds: z.array(z.uuid()).max(5).default([]),
});
const research = z.strictObject({ currency });
function submit(path: keyof typeof contracts | 'analyze-spending', schema: z.ZodType) {
  return applyDecorators(
    Post(path),
    HttpCode(200),
    ApiBody({ schema: jsonSchema(schema) }),
    result(path === 'analyze-spending' ? 'comparison' : path),
  );
}
function signal(req: AuthRequest) {
  const controller = new AbortController();
  req.res?.once('close', () => controller.abort());
  return controller.signal;
}

@Authenticated()
@Controller('ai')
@Throttle({ default: { limit: 20, ttl: 60000 } })
export class AIController {
  constructor(
    private ai: AIOrchestrator,
    private db: Database,
    private finance: FinancialAnalysisService,
    private records: Records,
    private investments: InvestmentResearchService,
  ) {}
  @submit('chat', chat)
  async chat(@Req() req: AuthRequest, @Body() body: unknown) {
    const cancel = signal(req);
    const { message, language, memoryIds, includeFinancialSummary } = parse(chat, body);
    const { userId } = req.identity;
    const report = includeFinancialSummary ? await this.finance.report(userId, {}) : null;
    const summary = report
      ? {
          income: report.current.income,
          spent: report.current.spent,
          savings: report.current.savings,
          currency: report.currency,
        }
      : undefined;
    const memories = memoryIds.length
      ? (
          await this.db.recordItem.findMany({
            where: { userId, kind: 'ai-memories', recordId: { in: memoryIds }, deleted: false },
          })
        )
          .map((row) => row.data as Fields)
          .filter((d) => d.consent === 'true')
          .map((d) => (d.notes || d.title || '').slice(0, 240))
      : undefined;
    return this.ai.run(userId, 'chat', { message, language, summary, memories }, cancel);
  }
  @submit('extract-expenses', cloud)
  extract(@Req() req: AuthRequest, @Body() body: unknown) {
    const { message, language } = parse(cloud, body);
    return this.ai.run(req.identity.userId, 'extract', { message, language }, signal(req));
  }
  @submit('analyze-spending', period)
  analyze(@Req() req: AuthRequest, @Body() body: unknown) {
    return this.finance.report(req.identity.userId, parse(period, body));
  }
  @submit('affordability', affordability)
  affordability(@Body() body: unknown) {
    return allowance(parse(affordability, body));
  }
  @submit('budget-recommendation', period)
  async budget(@Req() req: AuthRequest, @Body() body: unknown) {
    const report = await this.finance.report(req.identity.userId, parse(period, body));
    return { currency: report.currency, ...recommendation(report.current) };
  }
  @submit('daily-briefing', period)
  async briefing(@Req() req: AuthRequest, @Body() body: unknown) {
    const { userId } = req.identity;
    const input = parse(period, body);
    const { current, currency, from, to } = await this.finance.report(userId, {
      ...input,
      from:
        input.from ?? new Date(Date.parse(input.to ?? new Date().toISOString()) - 86400000).toISOString(),
    });
    const pendingTasks = await this.db.recordItem.findMany({
      where: { userId, kind: 'tasks', deleted: false, happenedAt: { lt: to } },
      select: { data: true },
    });
    const pending = pendingTasks.filter((task) => (task.data as Fields).done !== '1').length;
    const upcoming = await this.db.recordItem.findMany({
      where: {
        userId,
        kind: { in: ['subscriptions', 'recurring-bills'] },
        deleted: false,
        happenedAt: { gte: to, lt: new Date(to.getTime() + 7 * 86400000) },
      },
      select: { recordId: true, title: true, happenedAt: true, currency: true, amount: true },
      orderBy: { happenedAt: 'asc' },
      take: 5,
    });
    return { from, to, currency, summary: current, pending, upcoming };
  }
  @submit('investment-research', research)
  research(@Req() req: AuthRequest, @Body() body: unknown) {
    return this.investments.research(parse(research, body).currency, signal(req));
  }
  @Get('usage')
  @result('usage')
  usage(@Req() req: AuthRequest) {
    return this.ai.usage(req.identity.userId);
  }
  @Delete('memory')
  @Contract(null)
  clear(@Req() req: AuthRequest) {
    return this.records.clearMemories(req.identity.userId);
  }
}
