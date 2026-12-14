-- Milestone: M3 Institutions and fees
-- Purpose: create institutions, admissions, academic enrolment, fee cycles, and fee records.
-- Depends on: 001_m0_setup.sql, 002_m1_reference_data.sql, and 003_m2_people.sql.

BEGIN;

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM schema_migration WHERE version = 3) THEN
        RAISE EXCEPTION 'Migration 004_m3_institutions_and_fees requires migration 003_m2_people'
            USING ERRCODE = 'P0001';
    END IF;

    IF EXISTS (SELECT 1 FROM schema_migration WHERE version = 4) THEN
        RAISE EXCEPTION 'Migration 004_m3_institutions_and_fees has already been recorded'
            USING ERRCODE = '42P07';
    END IF;
END;
$$;

CREATE TABLE institution (
    institution_id uuid NOT NULL DEFAULT gen_random_uuid(),
    institution_code text NOT NULL,
    ref_no text NOT NULL DEFAULT fn_next_ref('MOT-SCH', 4, false),
    name text NOT NULL,
    institution_type text NOT NULL,
    city_id integer NOT NULL,
    address_line text,
    parent_institution_id uuid,
    partner_status text NOT NULL DEFAULT 'ACTIVE',
    partner_since date,
    attributes jsonb NOT NULL DEFAULT '{}'::jsonb,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_institution PRIMARY KEY (institution_id),
    CONSTRAINT uq_institution_code UNIQUE (institution_code),
    CONSTRAINT uq_institution_ref_no UNIQUE (ref_no),
    CONSTRAINT ck_institution_code CHECK (institution_code ~ '^[A-Z0-9]{2,12}$'),
    CONSTRAINT ck_institution_type CHECK (institution_type IN ('SCHOOL', 'JUNIOR_COLLEGE', 'COLLEGE')),
    CONSTRAINT ck_institution_partner_status CHECK (partner_status IN ('ACTIVE', 'SUSPENDED', 'TERMINATED')),
    CONSTRAINT fk_institution_city FOREIGN KEY (city_id)
        REFERENCES city (city_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_institution_parent FOREIGN KEY (parent_institution_id)
        REFERENCES institution (institution_id) ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE INDEX ix_institution_city_id ON institution (city_id);
CREATE INDEX ix_institution_parent_institution_id ON institution (parent_institution_id);

CREATE OR REPLACE FUNCTION fn_validate_institution_service_area()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_is_serviceable boolean;
BEGIN
    SELECT state.is_serviceable INTO v_is_serviceable
    FROM city
    JOIN state ON state.state_id = city.state_id
    WHERE city.city_id = NEW.city_id;

    IF FOUND AND NOT v_is_serviceable THEN
        RAISE EXCEPTION '% rejects institutions outside the service area', TG_NAME
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_institution_service_area
BEFORE INSERT OR UPDATE OF city_id ON institution
FOR EACH ROW
EXECUTE FUNCTION fn_validate_institution_service_area();

CREATE TRIGGER trg_institution_touch
BEFORE UPDATE ON institution
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

CREATE TABLE institution_agreement (
    agreement_id uuid NOT NULL DEFAULT gen_random_uuid(),
    institution_id uuid NOT NULL,
    agreement_no text NOT NULL,
    effective_from date NOT NULL,
    effective_to date,
    status text NOT NULL,
    signed_document_id uuid,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_institution_agreement PRIMARY KEY (agreement_id),
    CONSTRAINT uq_institution_agreement_no UNIQUE (agreement_no),
    CONSTRAINT ck_institution_agreement_status CHECK (status IN ('DRAFT', 'ACTIVE', 'SUSPENDED', 'ENDED')),
    CONSTRAINT ex_institution_agreement_active_overlap EXCLUDE USING gist (
        institution_id WITH =,
        daterange(effective_from, effective_to, '[)') WITH &&
    ) WHERE (status = 'ACTIVE'),
    CONSTRAINT fk_institution_agreement_institution FOREIGN KEY (institution_id)
        REFERENCES institution (institution_id) ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE INDEX ix_institution_agreement_institution_id ON institution_agreement (institution_id);

CREATE TRIGGER trg_institution_agreement_touch
BEFORE UPDATE ON institution_agreement
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

CREATE TABLE student_admission (
    admission_id uuid NOT NULL DEFAULT gen_random_uuid(),
    student_id uuid NOT NULL,
    institution_id uuid NOT NULL,
    admission_no text NOT NULL,
    school_id_card_no text,
    admitted_on date NOT NULL,
    left_on date,
    status text NOT NULL DEFAULT 'ACTIVE',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_student_admission PRIMARY KEY (admission_id),
    CONSTRAINT uq_student_admission_institution_no UNIQUE (institution_id, admission_no),
    CONSTRAINT uq_student_admission_institution UNIQUE (admission_id, institution_id),
    CONSTRAINT uq_student_admission_student UNIQUE (admission_id, student_id),
    CONSTRAINT ck_student_admission_no CHECK (admission_no ~ '^[A-Z0-9-]+$'),
    CONSTRAINT ck_student_admission_status CHECK (status IN ('ACTIVE', 'LEFT', 'TRANSFERRED', 'COMPLETED')),
    CONSTRAINT fk_student_admission_student FOREIGN KEY (student_id)
        REFERENCES student (student_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_student_admission_institution FOREIGN KEY (institution_id)
        REFERENCES institution (institution_id) ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE INDEX ix_student_admission_student_id ON student_admission (student_id);
CREATE INDEX ix_student_admission_institution_id ON student_admission (institution_id);

CREATE TRIGGER trg_student_admission_touch
BEFORE UPDATE ON student_admission
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

CREATE TABLE student_academic_year (
    student_academic_year_id uuid NOT NULL DEFAULT gen_random_uuid(),
    student_id uuid NOT NULL,
    admission_id uuid NOT NULL,
    academic_year_id integer NOT NULL,
    class_code text NOT NULL,
    stage_code text NOT NULL,
    status text NOT NULL DEFAULT 'ENROLLED',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_student_academic_year PRIMARY KEY (student_academic_year_id),
    CONSTRAINT uq_student_academic_year_admission_year UNIQUE (admission_id, academic_year_id),
    CONSTRAINT ck_student_academic_year_status CHECK (status IN ('ENROLLED', 'PROMOTED', 'REPEATED', 'DISCONTINUED', 'COMPLETED')),
    CONSTRAINT fk_student_academic_year_admission_student FOREIGN KEY (admission_id, student_id)
        REFERENCES student_admission (admission_id, student_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_student_academic_year_academic_year FOREIGN KEY (academic_year_id)
        REFERENCES academic_year (academic_year_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_student_academic_year_class_stage FOREIGN KEY (class_code, stage_code)
        REFERENCES class_level (class_code, stage_code) ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE INDEX ix_student_academic_year_admission_student ON student_academic_year (admission_id, student_id);
CREATE INDEX ix_student_academic_year_academic_year_id ON student_academic_year (academic_year_id);
CREATE INDEX ix_student_academic_year_class_stage ON student_academic_year (class_code, stage_code);
CREATE INDEX ix_student_academic_year_student_id ON student_academic_year (student_id);
CREATE UNIQUE INDEX uq_student_academic_year_student_live
    ON student_academic_year (student_id, academic_year_id)
    WHERE status <> 'DISCONTINUED';

CREATE TRIGGER trg_student_academic_year_touch
BEFORE UPDATE ON student_academic_year
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

CREATE TABLE fee_cycle (
    fee_cycle_id uuid NOT NULL DEFAULT gen_random_uuid(),
    institution_id uuid NOT NULL,
    academic_year_id integer NOT NULL,
    class_code text NOT NULL,
    cycle_no smallint NOT NULL,
    cycle_label text NOT NULL,
    due_date date NOT NULL,
    fee_amount numeric(12,2) NOT NULL,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_fee_cycle PRIMARY KEY (fee_cycle_id),
    CONSTRAINT uq_fee_cycle_institution_year_class_no UNIQUE (institution_id, academic_year_id, class_code, cycle_no),
    CONSTRAINT ck_fee_cycle_no CHECK (cycle_no > 0),
    CONSTRAINT ck_fee_cycle_amount CHECK (fee_amount >= 0),
    CONSTRAINT fk_fee_cycle_institution FOREIGN KEY (institution_id)
        REFERENCES institution (institution_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_fee_cycle_academic_year FOREIGN KEY (academic_year_id)
        REFERENCES academic_year (academic_year_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_fee_cycle_class FOREIGN KEY (class_code)
        REFERENCES class_level (class_code) ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE INDEX ix_fee_cycle_institution_id ON fee_cycle (institution_id);
CREATE INDEX ix_fee_cycle_academic_year_id ON fee_cycle (academic_year_id);
CREATE INDEX ix_fee_cycle_class_code ON fee_cycle (class_code);

CREATE TRIGGER trg_fee_cycle_touch
BEFORE UPDATE ON fee_cycle
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

CREATE OR REPLACE FUNCTION fn_annual_fee(
    p_institution_id uuid,
    p_academic_year_id integer,
    p_class_code text
)
RETURNS numeric(12,2)
LANGUAGE sql
STABLE
AS $$
    SELECT COALESCE(sum(fee_amount), 0)::numeric(12,2)
    FROM fee_cycle
    WHERE institution_id = p_institution_id
      AND academic_year_id = p_academic_year_id
      AND class_code = p_class_code;
$$;

CREATE TABLE fee_record (
    fee_record_id uuid NOT NULL DEFAULT gen_random_uuid(),
    student_academic_year_id uuid NOT NULL,
    fee_cycle_id uuid NOT NULL,
    fee_type text NOT NULL DEFAULT 'SCHOOL_FEE',
    amount_due numeric(12,2) NOT NULL,
    amount_paid numeric(12,2) NOT NULL DEFAULT 0,
    paid_on date,
    receipt_document_id uuid,
    status text NOT NULL DEFAULT 'PENDING',
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    row_version integer NOT NULL DEFAULT 1,
    CONSTRAINT pk_fee_record PRIMARY KEY (fee_record_id),
    CONSTRAINT uq_fee_record_enrolment_cycle_type UNIQUE (student_academic_year_id, fee_cycle_id, fee_type),
    CONSTRAINT ck_fee_record_type CHECK (fee_type IN ('SCHOOL_FEE', 'EXAM_FEE')),
    CONSTRAINT ck_fee_record_amount_due CHECK (amount_due >= 0),
    CONSTRAINT ck_fee_record_amount_paid CHECK (amount_paid >= 0),
    CONSTRAINT ck_fee_record_status CHECK (status IN ('PENDING', 'PARTIAL', 'PAID', 'WAIVED')),
    CONSTRAINT fk_fee_record_student_academic_year FOREIGN KEY (student_academic_year_id)
        REFERENCES student_academic_year (student_academic_year_id) ON DELETE RESTRICT ON UPDATE RESTRICT,
    CONSTRAINT fk_fee_record_fee_cycle FOREIGN KEY (fee_cycle_id)
        REFERENCES fee_cycle (fee_cycle_id) ON DELETE RESTRICT ON UPDATE RESTRICT
);

CREATE INDEX ix_fee_record_student_academic_year_id ON fee_record (student_academic_year_id);
CREATE INDEX ix_fee_record_fee_cycle_id ON fee_record (fee_cycle_id);

CREATE OR REPLACE FUNCTION fn_validate_fee_record_cycle()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM student_academic_year say
        JOIN student_admission admission
          ON admission.admission_id = say.admission_id
         AND admission.student_id = say.student_id
        JOIN fee_cycle cycle ON cycle.fee_cycle_id = NEW.fee_cycle_id
        WHERE say.student_academic_year_id = NEW.student_academic_year_id
          AND admission.institution_id = cycle.institution_id
          AND say.academic_year_id = cycle.academic_year_id
          AND say.class_code = cycle.class_code
    ) THEN
        RAISE EXCEPTION '% requires fee cycle institution, academic year, and class to match enrolment', TG_NAME
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_fee_record_validate_cycle
BEFORE INSERT OR UPDATE OF student_academic_year_id, fee_cycle_id ON fee_record
FOR EACH ROW
EXECUTE FUNCTION fn_validate_fee_record_cycle();

CREATE TRIGGER trg_fee_record_touch
BEFORE UPDATE ON fee_record
FOR EACH ROW
EXECUTE FUNCTION fn_touch();

INSERT INTO schema_migration (version, description)
VALUES (4, 'M3 institutions, admissions, and fees');

COMMIT;
