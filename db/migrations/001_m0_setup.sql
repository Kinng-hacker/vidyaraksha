-- Milestone: M0 Setup
-- Purpose: install required extensions and create migration infrastructure and shared helper functions.
-- Depends on: db/setup/00_create_database.sql, run against motivone_dev as motivone_owner.

BEGIN;

DO $$
BEGIN
    IF to_regclass('public.schema_migration') IS NOT NULL THEN
        RAISE EXCEPTION 'Migration 001_m0_setup has already been recorded or schema_migration already exists'
            USING ERRCODE = '42P07';
    END IF;
END;
$$;

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE EXTENSION IF NOT EXISTS citext;
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE schema_migration (
    version integer NOT NULL,
    description text NOT NULL,
    applied_at timestamptz NOT NULL DEFAULT now(),
    CONSTRAINT pk_schema_migration PRIMARY KEY (version),
    CONSTRAINT uq_schema_migration_description UNIQUE (description)
);

CREATE TABLE ref_counter (
    prefix text NOT NULL,
    year integer NOT NULL,
    last_value integer NOT NULL DEFAULT 0,
    CONSTRAINT pk_ref_counter PRIMARY KEY (prefix, year)
);

CREATE OR REPLACE FUNCTION fn_touch()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    NEW.updated_at := now();
    NEW.row_version := OLD.row_version + 1;
    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION fn_block_mutation()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION '% prevents % on append-only table %', TG_NAME, TG_OP, TG_TABLE_NAME
        USING ERRCODE = '55000';
END;
$$;

CREATE OR REPLACE FUNCTION fn_next_ref(
    p_prefix text,
    p_pad integer,
    p_with_year boolean
)
RETURNS text
LANGUAGE plpgsql
AS $$
DECLARE
    v_year integer := CASE WHEN p_with_year THEN EXTRACT(YEAR FROM CURRENT_DATE)::integer ELSE 0 END;
    v_value integer;
BEGIN
    IF btrim(p_prefix) = '' THEN
        RAISE EXCEPTION 'fn_next_ref requires a non-blank prefix'
            USING ERRCODE = '22023';
    END IF;

    IF p_pad < 1 OR p_pad > 18 THEN
        RAISE EXCEPTION 'fn_next_ref pad must be between 1 and 18'
            USING ERRCODE = '22023';
    END IF;

    INSERT INTO ref_counter (prefix, year, last_value)
    VALUES (p_prefix, v_year, 1)
    ON CONFLICT (prefix, year)
    DO UPDATE SET last_value = ref_counter.last_value + 1
    RETURNING last_value INTO v_value;

    IF p_with_year THEN
        RETURN format('%s-%s-%s', p_prefix, v_year, lpad(v_value::text, p_pad, '0'));
    END IF;

    RETURN format('%s-%s', p_prefix, lpad(v_value::text, p_pad, '0'));
END;
$$;

INSERT INTO schema_migration (version, description)
VALUES (1, 'M0 setup infrastructure');

COMMIT;
