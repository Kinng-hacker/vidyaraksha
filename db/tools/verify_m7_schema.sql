SELECT table_name FROM information_schema.tables WHERE table_schema='public' AND table_name IN ('credit_account','credit_ledger') ORDER BY table_name;
SELECT conname,conrelid::regclass FROM pg_constraint WHERE conrelid IN ('public.credit_account'::regclass,'public.credit_ledger'::regclass) ORDER BY conrelid::regclass::text,conname;
SELECT tgname,tgrelid::regclass FROM pg_trigger WHERE NOT tgisinternal AND tgrelid IN ('public.institution'::regclass,'public.credit_ledger'::regclass) ORDER BY tgrelid::regclass::text,tgname;
