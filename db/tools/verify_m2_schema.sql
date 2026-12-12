-- M2 verification queries. Run after 003_m2_people.sql.

SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('person', 'person_identity', 'family', 'student', 'student_guardian')
ORDER BY table_name;

SELECT conname, contype, conrelid::regclass AS table_name
FROM pg_constraint
WHERE conrelid IN (
    'public.person'::regclass,
    'public.person_identity'::regclass,
    'public.family'::regclass,
    'public.student'::regclass,
    'public.student_guardian'::regclass
)
ORDER BY conrelid::regclass::text, conname;

SELECT indexname, tablename
FROM pg_indexes
WHERE schemaname = 'public'
  AND tablename IN ('person', 'person_identity', 'student', 'student_guardian')
ORDER BY tablename, indexname;

SELECT tgname, tgrelid::regclass AS table_name, pg_get_triggerdef(oid) AS trigger_definition
FROM pg_trigger
WHERE NOT tgisinternal
  AND tgrelid IN (
    'public.person'::regclass,
    'public.person_identity'::regclass,
    'public.family'::regclass,
    'public.student'::regclass,
    'public.student_guardian'::regclass
)
ORDER BY tgrelid::regclass::text, tgname;
