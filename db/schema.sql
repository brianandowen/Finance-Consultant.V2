-- Finance-Consultant 資料庫結構（PostgreSQL 17 / Neon）
-- 由線上資料庫的 pg_catalog 匯出；可重複執行，不會更動既有的表。
-- 用法：psql "$DATABASE_URL" -f db/schema.sql

BEGIN;

DO $$ BEGIN
  CREATE TYPE public.txn_type AS ENUM ('income', 'expense');
EXCEPTION WHEN duplicate_object THEN NULL;
END $$;

CREATE TABLE IF NOT EXISTS public.users (
  user_id text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT users_pkey PRIMARY KEY (user_id)
);

CREATE TABLE IF NOT EXISTS public.ai_logs (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  ts timestamp with time zone DEFAULT now() NOT NULL,
  user_id text NOT NULL,
  channel_id text NOT NULL,
  mode text NOT NULL,
  model text NOT NULL,
  openai_response_id text,
  input_tokens integer,
  output_tokens integer,
  total_tokens integer,
  summary_digest text,
  corr_id text NOT NULL,
  CONSTRAINT ai_logs_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.command_logs (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  ts_start timestamp with time zone DEFAULT now() NOT NULL,
  ts_end timestamp with time zone,
  latency_ms integer,
  user_id text NOT NULL,
  channel_id text NOT NULL,
  command text NOT NULL,
  args_sanitized jsonb,
  status text NOT NULL,
  error_code text,
  error_msg_short text,
  corr_id text NOT NULL,
  CONSTRAINT command_logs_pkey PRIMARY KEY (id)
);

CREATE TABLE IF NOT EXISTS public.goals (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id text NOT NULL,
  name text DEFAULT 'Default Goal'::text NOT NULL,
  target_amount bigint NOT NULL,
  start_date date DEFAULT CURRENT_DATE,
  deadline date,
  is_active boolean DEFAULT true NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT goals_pkey PRIMARY KEY (id),
  CONSTRAINT goals_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.milestone_logs (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id text NOT NULL,
  percent_hit integer NOT NULL,
  balance_at bigint NOT NULL,
  hit_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT milestone_logs_pkey PRIMARY KEY (id),
  CONSTRAINT milestone_logs_user_id_percent_hit_key UNIQUE (user_id, percent_hit),
  CONSTRAINT milestone_logs_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.settings (
  user_id text NOT NULL,
  notify_mode text DEFAULT 'dm'::text NOT NULL,
  notify_channel_id text,
  milestone_step_percent integer DEFAULT 10 NOT NULL,
  last_percent_hit integer DEFAULT 0 NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  ai_chat_channel_id text,
  CONSTRAINT settings_pkey PRIMARY KEY (user_id),
  CONSTRAINT settings_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(user_id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS public.transactions (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id text NOT NULL,
  ttype txn_type NOT NULL,
  category text NOT NULL,
  amount bigint NOT NULL,
  note text,
  occurred_at timestamp with time zone DEFAULT now() NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  CONSTRAINT transactions_pkey PRIMARY KEY (id),
  CONSTRAINT transactions_amount_check CHECK ((amount > 0)),
  CONSTRAINT transactions_user_id_fkey FOREIGN KEY (user_id) REFERENCES public.users(user_id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_ai_logs_ts ON public.ai_logs USING btree (ts DESC);
CREATE INDEX IF NOT EXISTS idx_ai_logs_user ON public.ai_logs USING btree (user_id);
CREATE INDEX IF NOT EXISTS idx_command_logs_ts ON public.command_logs USING btree (ts_start DESC);
CREATE INDEX IF NOT EXISTS idx_command_logs_user ON public.command_logs USING btree (user_id);
CREATE UNIQUE INDEX IF NOT EXISTS one_active_goal ON public.goals USING btree (user_id) WHERE (is_active = true);
CREATE INDEX IF NOT EXISTS idx_txn_user_time ON public.transactions USING btree (user_id, occurred_at DESC);
CREATE INDEX IF NOT EXISTS idx_txn_user_type ON public.transactions USING btree (user_id, ttype);

DO $$ BEGIN
  IF to_regclass('public.v_user_balance') IS NULL THEN
    CREATE VIEW public.v_user_balance AS
 SELECT u.user_id,
    (COALESCE(sum(
        CASE
            WHEN (t.ttype = 'income'::txn_type) THEN t.amount
            ELSE (- t.amount)
        END), (0)::numeric))::bigint AS balance
   FROM (users u
     LEFT JOIN transactions t ON ((t.user_id = u.user_id)))
  GROUP BY u.user_id;
  END IF;
END $$;

DO $$ BEGIN
  IF to_regclass('public.v_goal_progress') IS NULL THEN
    CREATE VIEW public.v_goal_progress AS
 SELECT g.user_id,
    g.id AS goal_id,
    g.target_amount,
    b.balance,
    (
        CASE
            WHEN (g.target_amount = 0) THEN (0)::numeric
            ELSE LEAST((100)::numeric, GREATEST((0)::numeric, round((((b.balance)::numeric / (g.target_amount)::numeric) * (100)::numeric))))
        END)::integer AS percent
   FROM (goals g
     JOIN v_user_balance b ON ((b.user_id = g.user_id)))
  WHERE (g.is_active = true);
  END IF;
END $$;

COMMIT;
