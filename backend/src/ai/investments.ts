import { Inject, Injectable } from '@nestjs/common';
import { z } from 'zod';
import { Database } from '../common/database';
import { ENV, Environment } from '../common/env';

const source = 'https://www.ecb.europa.eu/stats/eurofxref/eurofxref-daily.xml';
const assumptions = 'Units per EUR at the ECB reference rate. Information only, not an executable quote.';
interface MarketProvider {
  quote(currency: string, signal: AbortSignal): Promise<{ marketDate: Date; value: string } | null>;
}
export class ECBProvider implements MarketProvider {
  async quote(currency: string, signal: AbortSignal) {
    const response = await fetch(source, {
      redirect: 'error',
      signal: AbortSignal.any([signal, AbortSignal.timeout(4500)]),
    });
    if (!response.ok) return null;
    const xml = await response.text();
    if (xml.length > 64000 || !xml.includes('European Central Bank')) return null;
    const date = z.iso.date().safeParse(/<Cube time=['"]([0-9-]+)['"]>/.exec(xml)?.[1]);
    if (!date.success || Date.parse(date.data) > Date.now()) return null;
    // Read only the published fields. Never evaluate XML directives or entities.
    for (const match of xml.matchAll(
      /<Cube currency=['"]([A-Z]{3})['"] rate=['"](\d{1,10}(?:\.\d{1,10})?)['"]\s*\/>/g,
    )) {
      const value = match[2];
      if (currency === match[1] && value && Number(value) > 0)
        return { marketDate: new Date(date.data), value };
    }
    return null;
  }
}
@Injectable()
export class InvestmentResearchService {
  constructor(
    private db: Database,
    @Inject(ENV) private env: Environment,
    private provider: ECBProvider,
  ) {}
  async research(currency: string, signal: AbortSignal) {
    const symbol = 'EUR/' + currency;
    const history = await this.db.marketData.findMany({
      where: { symbol, source },
      orderBy: { marketDate: 'desc' },
      take: 90,
    });
    const stored = history[0];
    const result = { symbol, source, assumptions, currency };
    if (
      this.env.MARKET_DATA_PROVIDER === 'ecb' &&
      (!stored || Date.now() - stored.retrievedAt.getTime() > 3600000)
    ) {
      const data = await this.provider.quote(currency, signal).catch(() => null);
      if (data) {
        const fields = { ...result, ...data, retrievedAt: new Date() };
        const item = await this.db.marketData.upsert({
          where: { symbol_source_marketDate: { source, symbol, marketDate: data.marketDate } },
          update: fields,
          create: fields,
        });
        return {
          ...result,
          quote: item,
          freshness:
            Date.now() - item.marketDate.getTime() > 86400000 ? 'prior-market-date' : 'daily-reference',
          history: [item, ...history.filter((h) => h.id !== item.id)].slice(0, 90),
        };
      }
    }
    return { ...result, quote: stored ?? null, freshness: stored ? 'cached' : 'unavailable', history };
  }
}
