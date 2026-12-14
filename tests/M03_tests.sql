-- Milestone M3 institutions and fees tests. Run after 004_m3_institutions_and_fees.sql.

CREATE TEMP TABLE test_result (
    id integer, test_name text NOT NULL, expected text NOT NULL, actual text NOT NULL, status text NOT NULL,
    CONSTRAINT pk_m03_test_result PRIMARY KEY (id)
);

DO $$
DECLARE v_actual text := 'no error'; v_state smallint; v_city integer;
BEGIN
    BEGIN
        INSERT INTO state (code, name, is_serviceable) VALUES ('ZZ', 'Not Serviceable', false) RETURNING state_id INTO v_state;
        INSERT INTO city (state_id, name) VALUES (v_state, 'Blocked City') RETURNING city_id INTO v_city;
        INSERT INTO institution (institution_code, name, institution_type, city_id) VALUES ('ZZ01', 'Blocked School', 'SCHOOL', v_city);
    EXCEPTION WHEN check_violation THEN v_actual := SQLERRM;
    END;
    RAISE EXCEPTION 'M3_TEST_ROLLBACK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'M3_TEST_ROLLBACK' THEN RAISE; END IF;
    INSERT INTO test_result VALUES (1, 'Acceptance test 35: institution service area', 'trg_institution_service_area', v_actual,
        CASE WHEN v_actual LIKE 'trg_institution_service_area%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE v_actual text := 'no error'; v_city integer; v_institution uuid; v_person uuid; v_family uuid; v_student uuid; v_admission uuid; v_year integer;
BEGIN
    BEGIN
        SELECT state_id INTO v_year FROM state WHERE code = 'AP';
        INSERT INTO city (state_id, name) SELECT state_id, 'M3 Class City' FROM state WHERE code = 'AP' RETURNING city_id INTO v_city;
        INSERT INTO institution (institution_code, name, institution_type, city_id) VALUES ('M3C1', 'M3 Class School', 'SCHOOL', v_city) RETURNING institution_id INTO v_institution;
        INSERT INTO person (first_name) VALUES ('M3 Student') RETURNING person_id INTO v_person;
        INSERT INTO family DEFAULT VALUES RETURNING family_id INTO v_family;
        INSERT INTO student (person_id, family_id) VALUES (v_person, v_family) RETURNING student_id INTO v_student;
        INSERT INTO student_admission (student_id, institution_id, admission_no, admitted_on) VALUES (v_student, v_institution, 'M3-01', DATE '2026-06-01') RETURNING admission_id INTO v_admission;
        SELECT academic_year_id INTO v_year FROM academic_year WHERE start_year = 2026;
        INSERT INTO student_academic_year (student_id, admission_id, academic_year_id, class_code, stage_code) VALUES (v_student, v_admission, v_year, 'C11', 'SCHOOL');
    EXCEPTION WHEN foreign_key_violation THEN v_actual := SQLERRM;
    END;
    RAISE EXCEPTION 'M3_TEST_ROLLBACK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'M3_TEST_ROLLBACK' THEN RAISE; END IF;
    INSERT INTO test_result VALUES (2, 'Acceptance test 14: class belongs to stage', 'fk_student_academic_year_class_stage', v_actual,
        CASE WHEN v_actual LIKE '%fk_student_academic_year_class_stage%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE v_actual text := 'no error'; v_city integer; v_i1 uuid; v_i2 uuid; v_person uuid; v_family uuid; v_student uuid; v_admission uuid; v_say uuid; v_cycle uuid; v_year integer;
BEGIN
    BEGIN
        INSERT INTO city (state_id, name) SELECT state_id, 'M3 Fee City' FROM state WHERE code = 'AP' RETURNING city_id INTO v_city;
        INSERT INTO institution (institution_code, name, institution_type, city_id) VALUES ('M3F1', 'M3 Fee School One', 'SCHOOL', v_city) RETURNING institution_id INTO v_i1;
        INSERT INTO institution (institution_code, name, institution_type, city_id) VALUES ('M3F2', 'M3 Fee School Two', 'SCHOOL', v_city) RETURNING institution_id INTO v_i2;
        INSERT INTO person (first_name) VALUES ('M3 Fee Student') RETURNING person_id INTO v_person;
        INSERT INTO family DEFAULT VALUES RETURNING family_id INTO v_family;
        INSERT INTO student (person_id, family_id) VALUES (v_person, v_family) RETURNING student_id INTO v_student;
        INSERT INTO student_admission (student_id, institution_id, admission_no, admitted_on) VALUES (v_student, v_i1, 'M3-02', DATE '2026-06-01') RETURNING admission_id INTO v_admission;
        SELECT academic_year_id INTO v_year FROM academic_year WHERE start_year = 2026;
        INSERT INTO student_academic_year (student_id, admission_id, academic_year_id, class_code, stage_code) VALUES (v_student, v_admission, v_year, 'C1', 'SCHOOL') RETURNING student_academic_year_id INTO v_say;
        INSERT INTO fee_cycle (institution_id, academic_year_id, class_code, cycle_no, cycle_label, due_date, fee_amount) VALUES (v_i2, v_year, 'C1', 1, 'ANNUAL', DATE '2026-06-15', 1000) RETURNING fee_cycle_id INTO v_cycle;
        INSERT INTO fee_record (student_academic_year_id, fee_cycle_id, amount_due) VALUES (v_say, v_cycle, 1000);
    EXCEPTION WHEN check_violation THEN v_actual := SQLERRM;
    END;
    RAISE EXCEPTION 'M3_TEST_ROLLBACK';
EXCEPTION WHEN OTHERS THEN
    IF SQLERRM <> 'M3_TEST_ROLLBACK' THEN RAISE; END IF;
    INSERT INTO test_result VALUES (3, 'fee cycle matches enrolment', 'trg_fee_record_validate_cycle', v_actual,
        CASE WHEN v_actual LIKE 'trg_fee_record_validate_cycle%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE v_actual text; v_city integer; v_i uuid; v_year integer;
BEGIN
    BEGIN
        INSERT INTO city (state_id, name) SELECT state_id, 'M3 Annual City' FROM state WHERE code = 'AP' RETURNING city_id INTO v_city;
        INSERT INTO institution (institution_code, name, institution_type, city_id) VALUES ('M3A1', 'M3 Annual School', 'SCHOOL', v_city) RETURNING institution_id INTO v_i;
        SELECT academic_year_id INTO v_year FROM academic_year WHERE start_year = 2026;
        INSERT INTO fee_cycle (institution_id, academic_year_id, class_code, cycle_no, cycle_label, due_date, fee_amount) VALUES
            (v_i, v_year, 'C1', 1, 'TERM_1', DATE '2026-06-15', 1000),
            (v_i, v_year, 'C1', 2, 'TERM_2', DATE '2026-10-15', 500);
        v_actual := fn_annual_fee(v_i, v_year, 'C1')::text;
        RAISE EXCEPTION 'M3_TEST_ROLLBACK';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM <> 'M3_TEST_ROLLBACK' THEN RAISE; END IF;
    END;
    INSERT INTO test_result VALUES (4, 'fn_annual_fee sums fee cycles', '1500.00', v_actual,
        CASE WHEN v_actual = '1500.00' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

SELECT * FROM test_result ORDER BY id;
