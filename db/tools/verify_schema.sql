-- M0 verification queries. Run against motivone_dev after 001_m0_setup.sql.

SHOW server_version;

SELECT extname, extversion
FROM pg_extension
WHERE extname IN ('pgcrypto', 'citext', 'btree_gist')
ORDER BY extname;

SELECT version, description, applied_at
FROM schema_migration
ORDER BY version;

SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('schema_migration', 'ref_counter')
ORDER BY table_name;

SELECT conname, contype
FROM pg_constraint
WHERE conrelid = 'public.ref_counter'::regclass
ORDER BY conname;

SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS arguments
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN ('fn_touch', 'fn_block_mutation', 'fn_next_ref')
ORDER BY p.proname;
