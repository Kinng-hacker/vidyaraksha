-- Milestone M1 reference-data tests. Run after 002_m1_reference_data.sql and 001_m1_reference_data.sql.

CREATE TEMP TABLE test_result (
    id integer,
    test_name text NOT NULL,
    expected text NOT NULL,
    actual text NOT NULL,
    status text NOT NULL,
    CONSTRAINT pk_m01_test_result PRIMARY KEY (id)
);

DO $$
DECLARE
    v_actual text;
BEGIN
    BEGIN
        SELECT format('states=%s, cities=%s, stages=%s, classes=%s, years=%s, bands=%s, documents=%s, terms=%s, settings=%s',
            (SELECT count(*) FROM state), (SELECT count(*) FROM city), (SELECT count(*) FROM education_stage),
            (SELECT count(*) FROM class_level), (SELECT count(*) FROM academic_year), (SELECT count(*) FROM premium_band),
            (SELECT count(*) FROM document_type), (SELECT count(*) FROM terms_version), (SELECT count(*) FROM system_setting))
        INTO v_actual;
    EXCEPTION WHEN OTHERS THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (1, 'M1 seed row counts', 'states=3, cities=0, stages=3, classes=16, years=21, bands=4, documents=18, terms=1, settings=6', v_actual,
        CASE WHEN v_actual = 'states=3, cities=0, stages=3, classes=16, years=21, bands=4, documents=18, terms=1, settings=6' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text;
BEGIN
    BEGIN
        v_actual := format('%s,%s,%s', fn_setting_int('family.max_insured_children'), fn_setting_int('nominee.min_age_years'), fn_setting_int('document.max_bytes'));
    EXCEPTION WHEN OTHERS THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (2, 'fn_setting_int reads numeric settings', '2,18,5242880', v_actual,
        CASE WHEN v_actual = '2,18,5242880' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text;
BEGIN
    BEGIN
        v_actual := format('%s,%s,%s,%s,%s,%s',
            fn_premium_for_fee(39999, DATE '2026-01-01'), fn_premium_for_fee(40000, DATE '2026-01-01'),
            fn_premium_for_fee(80000, DATE '2026-01-01'), fn_premium_for_fee(80001, DATE '2026-01-01'),
            fn_premium_for_fee(400000, DATE '2026-01-01'), fn_premium_for_fee(400001, DATE '2026-01-01'));
    EXCEPTION WHEN OTHERS THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (3, 'premium-band boundaries', '2000.00,3000.00,3000.00,4000.00,4000.00,5000.00', v_actual,
        CASE WHEN v_actual = '2000.00,3000.00,3000.00,4000.00,4000.00,5000.00' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text := 'no error';
BEGIN
    BEGIN
        INSERT INTO city (city_id, state_id, name) VALUES (-1, -1, 'Invalid city');
        RAISE EXCEPTION 'M1_TEST_ROLLBACK';
    EXCEPTION WHEN foreign_key_violation THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (4, 'city rejects unknown state', 'fk_city_state', v_actual,
        CASE WHEN v_actual LIKE '%fk_city_state%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text := 'no error';
BEGIN
    BEGIN
        INSERT INTO premium_band (premium_band_id, fee_range, premium_amount, valid_period)
        VALUES (-1, numrange(0, 1, '[)'), 1.00, daterange(DATE '2026-01-01', NULL, '[)'));
        RAISE EXCEPTION 'M1_TEST_ROLLBACK';
    EXCEPTION WHEN exclusion_violation THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (5, 'premium bands reject overlapping fee and validity', 'ex_premium_band_fee_validity_overlap', v_actual,
        CASE WHEN v_actual LIKE '%ex_premium_band_fee_validity_overlap%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text;
BEGIN
    BEGIN
        SELECT to_char(effective_from, 'DD-MM-YYYY') INTO v_actual
        FROM terms_version
        WHERE version_label = 'PROPOSED-V1';
    EXCEPTION WHEN OTHERS THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (6, 'PROPOSED-V1 effective date display', '01-04-2027', v_actual,
        CASE WHEN v_actual = '01-04-2027' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

SELECT * FROM test_result ORDER BY id;
