SELECT table_name FROM information_schema.tables WHERE table_schema='public' AND table_name LIKE 'policy%' ORDER BY table_name;
SELECT conname,conrelid::regclass FROM pg_constraint WHERE conrelid::regclass::text LIKE 'policy%' ORDER BY conrelid::regclass::text,conname;
