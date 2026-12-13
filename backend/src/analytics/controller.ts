import { applyDecorators, Controller, Get, Req, Query, Post, Body, HttpCode } from '@nestjs/common';
import { ApiQuery } from '@nestjs/swagger';
import { Authenticated } from '../auth/auth.controller';
import { contracts, result } from '../common/contracts';
import { wellnessInput, wellnessResult, wellness } from './wellness';
import { AuthRequest, parse, Contract } from '../common/http';
import { FinancialAnalysisService, period, savingsScore } from './finance';

function read(path: keyof typeof contracts) {
  return applyDecorators(
    Get(path),
    result(path),
    ...['from', 'to', 'currency'].map((name) => ApiQuery({ name, required: false, type: String })),
  );
}
@Controller('analytics')
@Authenticated()
export class AnalyticsController {
  constructor(private service: FinancialAnalysisService) {}
  @read('overview')
  async overview(@Req() req: AuthRequest, @Query() query: unknown) {
    const { currency, from, to, current } = await this.report(req, query);
    return { currency, from, to, ...current };
  }
  @read('comparison')
  report(@Req() req: AuthRequest, @Query() query: unknown) {
    return this.service.report(req.identity.userId, parse(period, query));
  }
  @read('spending')
  async spending(@Req() req: AuthRequest, @Query() query: unknown) {
    const { currency, from, to, current } = await this.report(req, query);
    return { currency, from, to, spent: current.spent, categories: current.categories };
  }
  @read('savings')
  async savings(@Req() req: AuthRequest, @Query() query: unknown) {
    const { currency, current, previous, delta } = await this.report(req, query);
    return {
      currency,
      current: current.savings,
      previous: previous.savings,
      savingsRate: current.savingsRate,
      ...delta.savings,
    };
  }
  @Post('financial-score')
  @HttpCode(200)
  @Contract(wellnessInput, wellnessResult)
  wellness(@Body() body: unknown) {
    return wellness(parse(wellnessInput, body));
  }
  @read('financial-score')
  async score(@Req() req: AuthRequest, @Query() query: unknown) {
    const { current, previous } = await this.report(req, query);
    return savingsScore(current, previous);
  }
}
