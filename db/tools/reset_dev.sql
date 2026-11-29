-- Development-only reset. Run against motivone_dev, then replay migrations in order.

DO $$
BEGIN
    IF current_database() <> 'motivone_dev' THEN
        RAISE EXCEPTION 'reset_dev.sql may only run against motivone_dev (current database: %)', current_database()
            USING ERRCODE = '42501';
    END IF;
END;
$$;

DROP SCHEMA public CASCADE;
CREATE SCHEMA public AUTHORIZATION motivone_owner;
GRANT USAGE, CREATE ON SCHEMA public TO motivone_owner;
