-- Foreign-key map. The first query lists all foreign keys, including composite keys.
-- In the second query, replace public.ref_counter with the table whose dependants you want to inspect.

WITH foreign_keys AS (
    SELECT
        con.oid,
        con.conname,
        child_ns.nspname AS child_schema,
        child.relname AS child_table,
        parent_ns.nspname AS parent_schema,
        parent.relname AS parent_table,
        con.conkey,
        con.confkey,
        con.confdeltype,
        con.confupdtype
    FROM pg_constraint con
    JOIN pg_class child ON child.oid = con.conrelid
    JOIN pg_namespace child_ns ON child_ns.oid = child.relnamespace
    JOIN pg_class parent ON parent.oid = con.confrelid
    JOIN pg_namespace parent_ns ON parent_ns.oid = parent.relnamespace
    WHERE con.contype = 'f'
)
SELECT
    fk.conname AS foreign_key,
    format('%I.%I', fk.child_schema, fk.child_table) AS child_table,
    string_agg(child_column.attname, ', ' ORDER BY child_key.ordinality) AS child_columns,
    format('%I.%I', fk.parent_schema, fk.parent_table) AS parent_table,
    string_agg(parent_column.attname, ', ' ORDER BY parent_key.ordinality) AS parent_columns,
    CASE fk.confdeltype WHEN 'r' THEN 'RESTRICT' WHEN 'a' THEN 'NO ACTION' ELSE fk.confdeltype::text END AS on_delete,
    CASE fk.confupdtype WHEN 'r' THEN 'RESTRICT' WHEN 'a' THEN 'NO ACTION' ELSE fk.confupdtype::text END AS on_update
FROM foreign_keys fk
CROSS JOIN LATERAL unnest(fk.conkey) WITH ORDINALITY AS child_key(attnum, ordinality)
JOIN pg_attribute child_column ON child_column.attrelid = (SELECT conrelid FROM pg_constraint WHERE oid = fk.oid) AND child_column.attnum = child_key.attnum
CROSS JOIN LATERAL unnest(fk.confkey) WITH ORDINALITY AS parent_key(attnum, ordinality)
JOIN pg_attribute parent_column ON parent_column.attrelid = (SELECT confrelid FROM pg_constraint WHERE oid = fk.oid) AND parent_column.attnum = parent_key.attnum
WHERE child_key.ordinality = parent_key.ordinality
GROUP BY fk.oid, fk.conname, fk.child_schema, fk.child_table, fk.parent_schema, fk.parent_table, fk.confdeltype, fk.confupdtype
ORDER BY child_table, foreign_key;

WITH target AS (
    SELECT to_regclass('public.ref_counter') AS table_oid
)
SELECT
    dep.classid::regclass AS dependent_catalog,
    CASE dep.classid
        WHEN 'pg_class'::regclass THEN dep.objid::regclass::text
        WHEN 'pg_proc'::regclass THEN pg_get_function_identity_arguments(dep.objid) || ' -> ' || dep.objid::regprocedure::text
        WHEN 'pg_constraint'::regclass THEN con.conname
        ELSE dep.objid::text
    END AS dependent_object,
    dep.deptype
FROM pg_depend dep
JOIN target ON target.table_oid IS NOT NULL
LEFT JOIN pg_constraint con ON con.oid = dep.objid AND dep.classid = 'pg_constraint'::regclass
WHERE dep.refobjid = target.table_oid
ORDER BY dep.classid::regclass::text, dependent_object;
