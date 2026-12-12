-- Milestone M2 people tests. Run after 003_m2_people.sql.

CREATE TEMP TABLE test_result (
    id integer,
    test_name text NOT NULL,
    expected text NOT NULL,
    actual text NOT NULL,
    status text NOT NULL,
    CONSTRAINT pk_m02_test_result PRIMARY KEY (id)
);

DO $$
DECLARE
    v_actual text := 'no error';
    v_person_one uuid;
    v_person_two uuid;
BEGIN
    BEGIN
        INSERT INTO person (first_name) VALUES ('Identity One') RETURNING person_id INTO v_person_one;
        INSERT INTO person (first_name) VALUES ('Identity Two') RETURNING person_id INTO v_person_two;
        INSERT INTO person_identity (person_id, id_type, last4, value_hmac) VALUES (v_person_one, 'AADHAAR', '1234', 'same-hmac');
        INSERT INTO person_identity (person_id, id_type, last4, value_hmac) VALUES (v_person_two, 'AADHAAR', '5678', 'same-hmac');
    EXCEPTION WHEN unique_violation THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (1, 'Acceptance test 38: duplicate Aadhaar hash', 'uq_person_identity_id_type_hmac', v_actual,
        CASE WHEN v_actual LIKE '%uq_person_identity_id_type_hmac%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text := 'no error';
    v_person uuid;
BEGIN
    BEGIN
        INSERT INTO person (first_name) VALUES ('Identity Holder') RETURNING person_id INTO v_person;
        INSERT INTO person_identity (person_id, id_type, last4, value_hmac) VALUES (v_person, 'PAN', 'AB12', 'pan-one');
        INSERT INTO person_identity (person_id, id_type, last4, value_hmac) VALUES (v_person, 'PAN', 'CD34', 'pan-two');
    EXCEPTION WHEN unique_violation THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (2, 'one identity type per person', 'uq_person_identity_person_type', v_actual,
        CASE WHEN v_actual LIKE '%uq_person_identity_person_type%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text := 'no error';
    v_person uuid;
    v_family uuid;
BEGIN
    BEGIN
        INSERT INTO person (first_name) VALUES ('Student Person') RETURNING person_id INTO v_person;
        INSERT INTO family DEFAULT VALUES RETURNING family_id INTO v_family;
        INSERT INTO student (person_id, family_id) VALUES (v_person, v_family);
        INSERT INTO student (person_id, family_id) VALUES (v_person, v_family);
    EXCEPTION WHEN unique_violation THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (3, 'one student row per person', 'uq_student_person', v_actual,
        CASE WHEN v_actual LIKE '%uq_student_person%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text := 'no error';
    v_student_person uuid;
    v_guardian_one uuid;
    v_guardian_two uuid;
    v_family uuid;
    v_student uuid;
BEGIN
    BEGIN
        INSERT INTO person (first_name) VALUES ('Child') RETURNING person_id INTO v_student_person;
        INSERT INTO person (first_name) VALUES ('Guardian One') RETURNING person_id INTO v_guardian_one;
        INSERT INTO person (first_name) VALUES ('Guardian Two') RETURNING person_id INTO v_guardian_two;
        INSERT INTO family DEFAULT VALUES RETURNING family_id INTO v_family;
        INSERT INTO student (person_id, family_id) VALUES (v_student_person, v_family) RETURNING student_id INTO v_student;
        INSERT INTO student_guardian (student_id, person_id, relationship, is_head_of_family) VALUES (v_student, v_guardian_one, 'FATHER', true);
        INSERT INTO student_guardian (student_id, person_id, relationship, is_head_of_family) VALUES (v_student, v_guardian_two, 'MOTHER', true);
    EXCEPTION WHEN unique_violation THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (4, 'one current head of family per student', 'uq_student_guardian_current_hof', v_actual,
        CASE WHEN v_actual LIKE '%uq_student_guardian_current_hof%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text := 'no error';
BEGIN
    BEGIN
        INSERT INTO person (first_name, is_deceased, deceased_on) VALUES ('Invalid Death', false, DATE '2026-01-01');
    EXCEPTION WHEN check_violation THEN
        v_actual := SQLERRM;
    END;
    INSERT INTO test_result VALUES (5, 'death flag and date agree', 'ck_person_deceased_on', v_actual,
        CASE WHEN v_actual LIKE '%ck_person_deceased_on%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text;
    v_person uuid;
    v_version integer;
BEGIN
    BEGIN
        INSERT INTO person (first_name) VALUES ('Versioned Person') RETURNING person_id INTO v_person;
        UPDATE person SET first_name = 'Updated Person' WHERE person_id = v_person;
        SELECT row_version INTO v_version FROM person WHERE person_id = v_person;
        v_actual := format('row_version=%s', v_version);
        RAISE EXCEPTION 'M2_TEST_ROLLBACK';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM <> 'M2_TEST_ROLLBACK' THEN RAISE; END IF;
    END;
    INSERT INTO test_result VALUES (6, 'fn_touch increments person row version', 'row_version=2', v_actual,
        CASE WHEN v_actual = 'row_version=2' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

SELECT * FROM test_result ORDER BY id;
