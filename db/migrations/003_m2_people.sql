-- Milestone: M2 People
-- Purpose: create people, identity, family, student, and guardian tables with their integrity rules.
-- Depends on: 001_m0_setup.sql and 002_m1_reference_data.sql.

BEGIN;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM schema_migration WHERE version = 2) THEN
        RAISE EXCEPTION 'Migration 003_m2_people requires migration 002_m1_reference_data'
            USING ERRCODE = 'P0001';
    END IF;

    IF EXISTS (SELECT 1 FROM schema_migration WHERE version = 3) THEN
        RAISE EXCEPTION 'Migration 003_m2_people has already been recorded'
            USING ERRCODE = '42P07';
    END IF;
END;
$$;

CREATE TABLE person (
    person_id uuid NOT NULL DEFAULT gen_random_uuid(),
    first_name text NOT NULL,
    last_name text,
    full_name text GENERATED ALWAYS AS (first_name || ' ' || last_name) STORED,
    first_name_latin text,
    dob date,
    gender text,
    mobile_e164 text,
    email citext,
    address_line text,
    city_id integer,
    pin_code text,
    is_deceased boolean NOT NULL DEFAULT false,
    deceased_on date,
    permanent_disability_on date,
    preferred_language text,
    attributes jsonb NOT NULL DEFAULT '{}'::jsonb,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_person PRIMARY KEY (person_id),
    CONSTRAINT ck_person_first_name_not_blank CHECK (btrim(first_name) <> ''),
    CONSTRAINT ck_person_dob_minimum CHECK (dob >= DATE '1900-01-01'),
    CONSTRAINT ck_person_gender CHECK (gender IN ('MALE', 'FEMALE', 'OTHER')),
    CONSTRAINT ck_person_mobile_e164 CHECK (mobile_e164 ~ '^\+91[0-9]{10}$'),
    CONSTRAINT ck_person_pin_code CHECK (pin_code ~ '^[0-9]{6}$'),
    CONSTRAINT ck_person_deceased_on CHECK (is_deceased = (deceased_on IS NOT NULL)),
    CONSTRAINT fk_person_city FOREIGN KEY (city_id)
        REFERENCES city (city_id) ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE INDEX ix_person_city_id ON person (city_id);

CREATE TRIGGER trg_person_touch
BEFORE UPDATE ON person
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

CREATE TABLE person_identity (
    identity_id uuid NOT NULL DEFAULT gen_random_uuid(),
    person_id uuid NOT NULL,
    id_type text NOT NULL,
    value_ciphertext bytea,
    last4 text NOT NULL,
    value_hmac text NOT NULL,
    verification_status text NOT NULL DEFAULT 'PENDING',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_person_identity PRIMARY KEY (identity_id),
    CONSTRAINT uq_person_identity_person_type UNIQUE (person_id, id_type),
    CONSTRAINT uq_person_identity_id_type_hmac UNIQUE (id_type, value_hmac),
    CONSTRAINT ck_person_identity_id_type CHECK (id_type IN ('AADHAAR', 'PAN')),
    CONSTRAINT ck_person_identity_last4 CHECK (last4 ~ '^[0-9A-Z]{4}$'),
    CONSTRAINT ck_person_identity_verification_status CHECK (verification_status IN ('PENDING', 'VERIFIED', 'REJECTED')),
    CONSTRAINT fk_person_identity_person FOREIGN KEY (person_id)
        REFERENCES person (person_id) ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE INDEX ix_person_identity_person_id ON person_identity (person_id);

CREATE TRIGGER trg_person_identity_touch
BEFORE UPDATE ON person_identity
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

CREATE TABLE family (
    family_id uuid NOT NULL DEFAULT gen_random_uuid(),
    family_ref text NOT NULL DEFAULT fn_next_ref('MOT-FAM', 5, false),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_family PRIMARY KEY (family_id),
    CONSTRAINT uq_family_ref UNIQUE (family_ref)
);

CREATE TRIGGER trg_family_touch
BEFORE UPDATE ON family
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

CREATE TABLE student (
    student_id uuid NOT NULL DEFAULT gen_random_uuid(),
    person_id uuid NOT NULL,
    family_id uuid NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_student PRIMARY KEY (student_id),
    CONSTRAINT uq_student_person UNIQUE (person_id),
    CONSTRAINT fk_student_person FOREIGN KEY (person_id)
        REFERENCES person (person_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_student_family FOREIGN KEY (family_id)
        REFERENCES family (family_id) ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE INDEX ix_student_person_id ON student (person_id);
CREATE INDEX ix_student_family_id ON student (family_id);

CREATE TRIGGER trg_student_touch
BEFORE UPDATE ON student
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

CREATE TABLE student_guardian (
    student_guardian_id uuid NOT NULL DEFAULT gen_random_uuid(),
    student_id uuid NOT NULL,
    person_id uuid NOT NULL,
    relationship text NOT NULL,
    is_head_of_family boolean NOT NULL DEFAULT false,
    valid_from date NOT NULL DEFAULT current_date,
    valid_to date,
    verification_status text NOT NULL DEFAULT 'PENDING',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_student_guardian PRIMARY KEY (student_guardian_id),
    CONSTRAINT ck_student_guardian_relationship CHECK (relationship IN ('FATHER', 'MOTHER', 'LEGAL_GUARDIAN')),
    CONSTRAINT ck_student_guardian_valid_dates CHECK (valid_to IS NULL OR valid_to > valid_from),
    CONSTRAINT ck_student_guardian_verification_status CHECK (verification_status IN ('PENDING', 'VERIFIED', 'REJECTED')),
    CONSTRAINT fk_student_guardian_student FOREIGN KEY (student_id)
        REFERENCES student (student_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_student_guardian_person FOREIGN KEY (person_id)
        REFERENCES person (person_id) ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE INDEX ix_student_guardian_student_id ON student_guardian (student_id);
CREATE INDEX ix_student_guardian_person_id ON student_guardian (person_id);
CREATE UNIQUE INDEX uq_student_guardian_current_hof
    ON student_guardian (student_id)
    WHERE is_head_of_family AND valid_to IS NULL;

CREATE TRIGGER trg_student_guardian_touch
BEFORE UPDATE ON student_guardian
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

INSERT INTO schema_migration (version, description)
VALUES (3, 'M2 people, families, students, and guardians');

COMMIT;
