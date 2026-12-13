import Decimal from 'decimal.js';
import { z } from 'zod';

const weights = { saving: 25, budgets: 20, emergency: 20, debt: 15, bills: 10, goals: 10 } as const;
const component = z
  .string()
  .regex(/^-?\d{1,10}(?:\.\d{1,20})?$/)
  .nullable();
export const wellnessInput = z.strictObject({
  components: z.strictObject({
    saving: component,
    budgets: component,
    emergency: component,
    debt: component,
    bills: component,
    goals: component,
  }),
});
export const wellnessResult = z.object({
  score: z.int().min(0).max(100).nullable(),
  version: z.literal('wellness-v1'),
});
export function wellness({ components }: z.output<typeof wellnessInput>) {
  const D = Decimal.clone({ precision: 40, rounding: Decimal.ROUND_HALF_EVEN });
  let sum = new D(0),
    weight = 0;
  for (const name of Object.keys(weights) as (keyof typeof weights)[]) {
    const value = components[name];
    if (value === null) continue;
    sum = sum.plus(new D(value).clamp(0, 1).times(weights[name]));
    weight += weights[name];
  }
  return {
    score: weight ? sum.times(100).div(weight).toDecimalPlaces(0).toNumber() : null,
    version: 'wellness-v1',
  };
}
