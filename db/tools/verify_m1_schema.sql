-- M1 verification queries. Run against motivone_dev after 002_m1_reference_data.sql and 001_m1_reference_data.sql.

SELECT table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_name IN ('state', 'city', 'education_stage', 'class_level', 'academic_year', 'premium_band', 'document_type', 'terms_version', 'system_setting')
ORDER BY table_name;

SELECT conname, contype, conrelid::regclass AS table_name
FROM pg_constraint
WHERE conrelid IN (
    'public.state'::regclass,
    'public.city'::regclass,
    'public.education_stage'::regclass,
    'public.class_level'::regclass,
    'public.academic_year'::regclass,
    'public.premium_band'::regclass,
    'public.document_type'::regclass,
    'public.terms_version'::regclass,
    'public.system_setting'::regclass
)
ORDER BY conrelid::regclass::text, conname;

SELECT indexname, tablename
FROM pg_indexes
WHERE schemaname = 'public'
  AND tablename IN ('city', 'class_level')
ORDER BY tablename, indexname;

SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS arguments
FROM pg_proc p
JOIN pg_namespace n ON n.oid = p.pronamespace
WHERE n.nspname = 'public'
  AND p.proname IN ('fn_setting_int', 'fn_premium_band_for_fee', 'fn_premium_for_fee')
ORDER BY p.proname;

SELECT
    (SELECT count(*) FROM state) AS state_count,
    (SELECT count(*) FROM city) AS city_count,
    (SELECT count(*) FROM education_stage) AS stage_count,
    (SELECT count(*) FROM class_level) AS class_count,
    (SELECT count(*) FROM academic_year) AS academic_year_count,
    (SELECT count(*) FROM premium_band) AS premium_band_count,
    (SELECT count(*) FROM document_type) AS document_type_count,
    (SELECT count(*) FROM terms_version) AS terms_version_count,
    (SELECT count(*) FROM system_setting) AS system_setting_count;

SELECT version_label, to_char(effective_from, 'DD-MM-YYYY') AS effective_from_display, status
FROM terms_version
ORDER BY terms_version_id;
