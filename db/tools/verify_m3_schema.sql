-- M3 verification queries. Run after 004_m3_institutions_and_fees.sql.

SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('institution', 'institution_agreement', 'student_admission', 'student_academic_year', 'fee_cycle', 'fee_record')
ORDER BY table_name;

SELECT conname, contype, conrelid::regclass AS table_name
FROM pg_constraint
WHERE conrelid IN (
    'public.institution'::regclass, 'public.institution_agreement'::regclass,
    'public.student_admission'::regclass, 'public.student_academic_year'::regclass,
    'public.fee_cycle'::regclass, 'public.fee_record'::regclass
)
ORDER BY conrelid::regclass::text, conname;

SELECT indexname, tablename
FROM pg_indexes
WHERE schemaname = 'public'
  AND tablename IN ('institution', 'institution_agreement', 'student_admission', 'student_academic_year', 'fee_cycle', 'fee_record')
ORDER BY tablename, indexname;

SELECT tgname, tgrelid::regclass AS table_name
FROM pg_trigger
WHERE NOT tgisinternal
  AND tgrelid IN ('public.institution'::regclass, 'public.institution_agreement'::regclass,
                  'public.student_admission'::regclass, 'public.student_academic_year'::regclass,
                  'public.fee_cycle'::regclass, 'public.fee_record'::regclass)
ORDER BY tgrelid::regclass::text, tgname;

SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS arguments
FROM pg_proc p JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN ('fn_validate_institution_service_area', 'fn_annual_fee', 'fn_validate_fee_record_cycle')
ORDER BY p.proname;
