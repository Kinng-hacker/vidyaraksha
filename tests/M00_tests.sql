-- Milestone M0 infrastructure tests. Run against motivone_dev after 001_m0_setup.sql.

CREATE TEMP TABLE test_result (
    id integer,
    test_name text NOT NULL,
    expected text NOT NULL,
    actual text NOT NULL,
    status text NOT NULL,
    CONSTRAINT pk_test_result PRIMARY KEY (id)
);

DO $$
DECLARE
    v_first text;
    v_second text;
BEGIN
    BEGIN
        v_first := fn_next_ref('MOT-TST', 3, false);
        v_second := fn_next_ref('MOT-TST', 3, false);
        RAISE EXCEPTION 'M0_TEST_ROLLBACK';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM <> 'M0_TEST_ROLLBACK' THEN RAISE; END IF;
    END;
    INSERT INTO test_result VALUES (1, 'fn_next_ref increments and pads', 'MOT-TST-001 then MOT-TST-002', v_first || ' then ' || v_second,
        CASE WHEN v_first = 'MOT-TST-001' AND v_second = 'MOT-TST-002' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_version integer;
    v_updated boolean;
BEGIN
    BEGIN
        CREATE TEMP TABLE m0_touch_fixture (id integer, value text, created_at timestamptz NOT NULL DEFAULT now(), updated_at timestamptz NOT NULL DEFAULT now(), row_version integer NOT NULL DEFAULT 1, CONSTRAINT pk_m0_touch_fixture PRIMARY KEY (id));
        CREATE TRIGGER trg_m0_touch BEFORE UPDATE ON m0_touch_fixture FOR EACH ROW EXECUTE FUNCTION fn_touch();
        INSERT INTO m0_touch_fixture (id, value) VALUES (1, 'before');
        UPDATE m0_touch_fixture SET value = 'after' WHERE id = 1;
        SELECT row_version, updated_at >= created_at INTO v_version, v_updated FROM m0_touch_fixture WHERE id = 1;
        RAISE EXCEPTION 'M0_TEST_ROLLBACK';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM <> 'M0_TEST_ROLLBACK' THEN RAISE; END IF;
    END;
    INSERT INTO test_result VALUES (2, 'fn_touch increments row version', 'row_version 2 and updated_at refreshed', format('row_version %s, refreshed %s', v_version, v_updated),
        CASE WHEN v_version = 2 AND v_updated THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

DO $$
DECLARE
    v_actual text := 'no error';
BEGIN
    BEGIN
        CREATE TEMP TABLE m0_append_fixture (id integer, value text, CONSTRAINT pk_m0_append_fixture PRIMARY KEY (id));
        CREATE TRIGGER trg_m0_block_mutation BEFORE UPDATE OR DELETE ON m0_append_fixture FOR EACH ROW EXECUTE FUNCTION fn_block_mutation();
        INSERT INTO m0_append_fixture VALUES (1, 'immutable');
        BEGIN
            UPDATE m0_append_fixture SET value = 'changed' WHERE id = 1;
        EXCEPTION WHEN OTHERS THEN
            v_actual := SQLERRM;
        END;
        RAISE EXCEPTION 'M0_TEST_ROLLBACK';
    EXCEPTION WHEN OTHERS THEN
        IF SQLERRM <> 'M0_TEST_ROLLBACK' THEN RAISE; END IF;
    END;
    INSERT INTO test_result VALUES (3, 'fn_block_mutation blocks updates', 'trg_m0_block_mutation prevents UPDATE', v_actual,
        CASE WHEN v_actual LIKE 'trg_m0_block_mutation prevents UPDATE%' THEN 'PASS' ELSE 'FAIL' END);
END;
$$;

SELECT * FROM test_result ORDER BY id;
