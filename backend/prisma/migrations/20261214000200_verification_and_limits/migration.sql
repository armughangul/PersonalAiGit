-- AlterEnum
ALTER TYPE "Purpose" ADD VALUE 'change';

-- AlterTable
ALTER TABLE "ai_usage" ADD COLUMN     "budgetUsd" DECIMAL(18,6) NOT NULL DEFAULT 0;

-- CreateTable
CREATE TABLE "ai_daily_budgets" (
    "id" UUID NOT NULL,
    "day" DATE NOT NULL,
    "budgetUsd" DECIMAL(18,6) NOT NULL DEFAULT 0,

    CONSTRAINT "ai_daily_budgets_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "ai_daily_budgets_day_key" ON "ai_daily_budgets"("day");

-- Preserve historical revisions. Enforce these constraints on all new writes.
ALTER TABLE sync_records
  ADD CONSTRAINT owner_profile CHECK (kind <> 'profiles' OR "userId" = "recordId") NOT VALID,
  ADD CONSTRAINT transaction_data CHECK (
    deleted OR kind <> 'transactions' OR (
      amount IS NOT NULL AND "happenedAt" IS NOT NULL AND
      data ? 'type' AND COALESCE(data->>'type','') IN ('income','salary','expense','transfer','refund','adjustment','contribution','repayment','collection','borrow','lend')
      AND (amount > 0 OR data->>'type' = 'adjustment')
      AND (data->>'type' <> 'transfer' OR lower(coalesce(data->>'account','')) <> lower(coalesce(data->>'destination','')))
    )
  ) NOT VALID,
  ADD CONSTRAINT consented_ai_storage CHECK (deleted OR kind NOT IN ('ai-messages','ai-conversations','ai-memories') OR coalesce(data->>'consent','') = 'true') NOT VALID,
  ADD CONSTRAINT score_range CHECK (deleted OR kind <> 'financial-score-history' OR (amount IS NOT NULL AND amount BETWEEN 0 AND 100 AND amount=trunc(amount))) NOT VALID;
ALTER TABLE ai_usage ADD CONSTRAINT valid_usage CHECK (tokens>=0 AND "budgetUsd">=0);
ALTER TABLE ai_daily_budgets ADD CONSTRAINT valid_budget CHECK ("budgetUsd">=0);
ALTER TABLE auth_codes ADD CONSTRAINT valid_attempts CHECK (attempts BETWEEN 0 AND 5);
