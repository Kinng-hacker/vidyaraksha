CREATE TEMP TABLE test_result(id integer,test_name text,expected text,actual text,status text,CONSTRAINT pk_m06_test_result PRIMARY KEY(id));
DO $$ DECLARE v_actual text:='no error'; BEGIN BEGIN INSERT INTO family_insured_child(family_id,slot,student_id) VALUES(gen_random_uuid(),0,gen_random_uuid()); EXCEPTION WHEN check_violation THEN v_actual:=SQLERRM; END; INSERT INTO test_result VALUES(1,'family slot positive','ck_family_insured_child_slot',v_actual,CASE WHEN v_actual LIKE '%ck_family_insured_child_slot%' THEN 'PASS' ELSE 'FAIL' END); END $$;
SELECT * FROM test_result ORDER BY id;
