-- Milestone: M1 Reference data
-- Purpose: load the V3 day-one reference rows. Run after 002_m1_reference_data.sql.
-- Depends on: 002_m1_reference_data.sql.

BEGIN;

INSERT INTO state (code, name, is_serviceable) VALUES
    ('AP', 'Andhra Pradesh', true),
    ('TS', 'Telangana', true),
    ('KA', 'Karnataka', true);

INSERT INTO education_stage (stage_code, name, seq, duration_years) VALUES
    ('SCHOOL', 'School', 1, 10),
    ('HIGHER_SEC', 'Higher Secondary', 2, 2),
    ('DEGREE', 'Degree', 3, 4);

INSERT INTO class_level (class_code, stage_code, seq_in_stage, display_name) VALUES
    ('C1', 'SCHOOL', 1, 'Class 1'),
    ('C2', 'SCHOOL', 2, 'Class 2'),
    ('C3', 'SCHOOL', 3, 'Class 3'),
    ('C4', 'SCHOOL', 4, 'Class 4'),
    ('C5', 'SCHOOL', 5, 'Class 5'),
    ('C6', 'SCHOOL', 6, 'Class 6'),
    ('C7', 'SCHOOL', 7, 'Class 7'),
    ('C8', 'SCHOOL', 8, 'Class 8'),
    ('C9', 'SCHOOL', 9, 'Class 9'),
    ('C10', 'SCHOOL', 10, 'Class 10'),
    ('C11', 'HIGHER_SEC', 1, 'Class 11'),
    ('C12', 'HIGHER_SEC', 2, 'Class 12'),
    ('Y1', 'DEGREE', 1, 'Year 1'),
    ('Y2', 'DEGREE', 2, 'Year 2'),
    ('Y3', 'DEGREE', 3, 'Year 3'),
    ('Y4', 'DEGREE', 4, 'Year 4');

INSERT INTO academic_year (start_year, label, start_date, end_date)
SELECT
    year_value,
    format('%s-%s', year_value, right((year_value + 1)::text, 2)),
    make_date(year_value, 6, 1),
    make_date(year_value + 1, 5, 31)
FROM generate_series(2024, 2044) AS series(year_value);

INSERT INTO premium_band (fee_range, premium_amount, valid_period) VALUES
    (numrange(0, 40000, '[)'), 2000.00, daterange(DATE '2026-01-01', NULL, '[)')),
    (numrange(40000, 80000, '[]'), 3000.00, daterange(DATE '2026-01-01', NULL, '[)')),
    (numrange(80000, 400000, '(]'), 4000.00, daterange(DATE '2026-01-01', NULL, '[)')),
    (numrange(400000, NULL, '()'), 5000.00, daterange(DATE '2026-01-01', NULL, '[)'));

INSERT INTO document_type (doc_type_code, name, applies_to, is_required, is_active) VALUES
    ('STUDENT_PHOTO', 'Student photo', 'APPLICATION', false, true),
    ('HOF_PHOTO', 'Head of family photo', 'APPLICATION', false, true),
    ('STUDENT_AADHAAR_COPY', 'Student Aadhaar copy', 'APPLICATION', false, true),
    ('MOTHER_AADHAAR_COPY', 'Mother Aadhaar copy', 'APPLICATION', false, true),
    ('ADMISSION_PROOF', 'Admission proof', 'APPLICATION', false, true),
    ('APP_FEE_RECEIPT', 'Application fee receipt', 'APPLICATION', false, true),
    ('NOMINEE_AADHAAR_COPY', 'Nominee Aadhaar copy', 'APPLICATION', true, true),
    ('HOF_AADHAAR_COPY', 'Head of family Aadhaar copy', 'APPLICATION', false, false),
    ('CLAIM_FEE_RECEIPT', 'Claim fee receipt', 'CLAIM', true, true),
    ('CLAIM_EVENT_PROOF', 'Claim event proof', 'CLAIM', true, true),
    ('CLAIM_STUDENT_PROOF', 'Claim student proof', 'CLAIM', true, true),
    ('CLAIM_BANK_PROOF', 'Claim bank proof', 'CLAIM', true, true),
    ('CLAIM_OTHER', 'Other claim document', 'CLAIM', false, true),
    ('CLAIM_INSURED_ID', 'Claim insured identity', 'CLAIM', false, false),
    ('CLAIM_RELATIONSHIP_PROOF', 'Claim relationship proof', 'CLAIM', false, false),
    ('CLAIM_ENROLMENT_CERT', 'Claim enrolment certificate', 'CLAIM', false, false),
    ('CLAIM_FEE_STRUCTURE', 'Claim fee structure', 'CLAIM', false, false),
    ('CLAIM_FORM', 'Claim form', 'CLAIM', false, false);

INSERT INTO terms_version (version_label, effective_from, status, wording_ref)
VALUES ('PROPOSED-V1', DATE '2027-04-01', 'DRAFT', NULL);

INSERT INTO system_setting (setting_key, value_json, description, updated_at) VALUES
    ('family.max_insured_children', '2'::jsonb, 'Maximum insured children per family', now()),
    ('nominee.min_age_years', '18'::jsonb, 'Minimum nominee age in years', now()),
    ('hof.min_age_years', '18'::jsonb, 'Minimum head of family age in years', now()),
    ('document.max_bytes', '5242880'::jsonb, 'Maximum document size in bytes', now()),
    ('otp.max_attempts', '5'::jsonb, 'Maximum OTP attempts', now()),
    ('otp.expiry_minutes', '10'::jsonb, 'OTP expiry in minutes', now());

COMMIT;
