-- The same user and version constraints apply to every domain projection.
ALTER TABLE sync_records
  ALTER COLUMN amount TYPE NUMERIC(26,8),
  ADD CONSTRAINT valid_currency CHECK (currency IS NULL OR currency ~ '^[A-Z]{3}$'),
  ADD CONSTRAINT valid_version CHECK (version > 0 AND cursor > 0),
  ADD CONSTRAINT object_payload CHECK (jsonb_typeof(data) = 'object'),
  ADD CONSTRAINT empty_tombstone CHECK (NOT deleted OR data = '{}'::jsonb),
  ADD CONSTRAINT known_kind CHECK (kind IN (
    'profiles',
    'preferences',
    'accounts',
    'incomes',
    'salary-cycles',
    'salaries',
    'transactions',
    'transaction-entries',
    'categories',
    'transaction-tags',
    'transfers',
    'budgets',
    'budget-allocations',
    'recurring-bills',
    'subscriptions',
    'savings-goals',
    'goal-contributions',
    'debts',
    'debt-payments',
    'receivables',
    'financial-snapshots',
    'financial-score-history',
    'investment-watchlists',
    'financial-scenarios',
    'habits',
    'habit-logs',
    'tasks',
    'task-lists',
    'focus-sessions',
    'reminder-settings',
    'ai-conversations',
    'ai-messages',
    'ai-memories',
    'notification-preferences'
  ));

CREATE VIEW devices AS SELECT id, "userId", "deviceName", "createdAt", "expiresAt", "revokedAt" FROM auth_sessions;
CREATE VIEW password_reset_codes AS SELECT * FROM auth_codes WHERE purpose = 'reset';
CREATE VIEW email_verification_codes AS SELECT * FROM auth_codes WHERE purpose = 'verify';
CREATE VIEW sync_tombstones AS SELECT * FROM sync_records WHERE deleted;
CREATE VIEW user_profiles AS SELECT * FROM sync_records WHERE kind = 'profiles' AND NOT deleted;
CREATE VIEW user_preferences AS SELECT * FROM sync_records WHERE kind = 'preferences' AND NOT deleted;
CREATE VIEW financial_accounts AS SELECT * FROM sync_records WHERE kind = 'accounts' AND NOT deleted;
CREATE VIEW income_sources AS SELECT * FROM sync_records WHERE kind = 'incomes' AND NOT deleted;
CREATE VIEW salary_cycles AS SELECT * FROM sync_records WHERE kind = 'salary-cycles' AND NOT deleted;
CREATE VIEW salary_deposits AS SELECT * FROM sync_records WHERE kind = 'salaries' AND NOT deleted;
CREATE VIEW transactions AS SELECT * FROM sync_records WHERE kind = 'transactions' AND NOT deleted;
CREATE VIEW transaction_entries AS SELECT * FROM sync_records WHERE kind = 'transaction-entries' AND NOT deleted;
CREATE VIEW expense_categories AS SELECT * FROM sync_records WHERE kind = 'categories' AND NOT deleted;
CREATE VIEW transaction_tags AS SELECT * FROM sync_records WHERE kind = 'transaction-tags' AND NOT deleted;
CREATE VIEW transfers AS SELECT * FROM sync_records WHERE kind = 'transfers' AND NOT deleted;
CREATE VIEW budgets AS SELECT * FROM sync_records WHERE kind = 'budgets' AND NOT deleted;
CREATE VIEW budget_allocations AS SELECT * FROM sync_records WHERE kind = 'budget-allocations' AND NOT deleted;
CREATE VIEW recurring_bills AS SELECT * FROM sync_records WHERE kind = 'recurring-bills' AND NOT deleted;
CREATE VIEW recurring_subscriptions AS SELECT * FROM sync_records WHERE kind = 'subscriptions' AND NOT deleted;
CREATE VIEW savings_goals AS SELECT * FROM sync_records WHERE kind = 'savings-goals' AND NOT deleted;
CREATE VIEW goal_contributions AS SELECT * FROM sync_records WHERE kind = 'goal-contributions' AND NOT deleted;
CREATE VIEW debts AS SELECT * FROM sync_records WHERE kind = 'debts' AND NOT deleted;
CREATE VIEW debt_payments AS SELECT * FROM sync_records WHERE kind = 'debt-payments' AND NOT deleted;
CREATE VIEW receivables AS SELECT * FROM sync_records WHERE kind = 'receivables' AND NOT deleted;
CREATE VIEW financial_snapshots AS SELECT * FROM sync_records WHERE kind = 'financial-snapshots' AND NOT deleted;
CREATE VIEW financial_score_history AS SELECT * FROM sync_records WHERE kind = 'financial-score-history' AND NOT deleted;
CREATE VIEW investment_watchlists AS SELECT * FROM sync_records WHERE kind = 'investment-watchlists' AND NOT deleted;
CREATE VIEW financial_scenarios AS SELECT * FROM sync_records WHERE kind = 'financial-scenarios' AND NOT deleted;
CREATE VIEW non_health_habits AS SELECT * FROM sync_records WHERE kind = 'habits' AND NOT deleted;
CREATE VIEW habit_logs AS SELECT * FROM sync_records WHERE kind = 'habit-logs' AND NOT deleted;
CREATE VIEW tasks AS SELECT * FROM sync_records WHERE kind = 'tasks' AND NOT deleted;
CREATE VIEW task_lists AS SELECT * FROM sync_records WHERE kind = 'task-lists' AND NOT deleted;
CREATE VIEW focus_sessions AS SELECT * FROM sync_records WHERE kind = 'focus-sessions' AND NOT deleted;
CREATE VIEW reminder_settings AS SELECT * FROM sync_records WHERE kind = 'reminder-settings' AND NOT deleted;
CREATE VIEW ai_conversations AS SELECT * FROM sync_records WHERE kind = 'ai-conversations' AND NOT deleted;
CREATE VIEW ai_messages AS SELECT * FROM sync_records WHERE kind = 'ai-messages' AND NOT deleted;
CREATE VIEW ai_memories AS SELECT * FROM sync_records WHERE kind = 'ai-memories' AND NOT deleted;
CREATE VIEW notification_preferences AS SELECT * FROM sync_records WHERE kind = 'notification-preferences' AND NOT deleted;
