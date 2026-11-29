# Motivone · Pithru Vidya Raksha — Database Design V3

**Status:** authoritative design for the first PostgreSQL build. It replaces v1 and v2 wherever they differ.
**Companion file:** `Motivone_PVR_ER_Diagrams_V3.md` (diagrams, cardinalities, creation order, state machines).
**Target:** PostgreSQL 15+ (tested design assumptions: 16), run locally in Docker Compose, used through `psql`; the same setup is adapted for cloud later.
**Principle:** a basic database that exists now and changes later by additive migrations. Correct relationships first, features second.

Status tags used everywhere in this document:

| Tag | Meaning |
|---|---|
| **[D#]** | Decided by the product owner in this conversation. Treat as fixed. |
| **[UI]** | Taken from the demo HTML/JS (field, value list, format, limit). Treat as fixed unless a [D#] overrides it. |
| **[A#]** | My assumption. Built as stated, but must be confirmed with the client. Easy to change (see §11). |
| **[O#]** | Open question. Not built, or built with a safe placeholder. Listed in §13. |

---

## 1. Scope

### 1.1 In the first build
Reference data · people, families, students · institutions, admissions, fees · identity, access, roles · documents · applications · policies, terms, credentials, nominees · institution credits and ledger · claims, benefit instalments, payments · support queries · audit log · system settings.

### 1.2 Deliberately left for later (the schema leaves room, §11)
Bank-transfer reconciliation of real premium cash · GST/tax calculation · minor nominees, multiple nominees, institution fallback claims, orphan-child policies · row-level security · notification log · consent register · password history · document requests to claimants · migration fee-cap table (inter-city relocation, T&C 4) · stage/cover-specific premium bands · reports and dashboards (views) · the separate admin portal's own tables.

---

## 2. Decision register

| ID | Decision | Source |
|---|---|---|
| D1 | **Motivone is the insurer.** It takes the premium from institutions and insures policyholders. Motivone staff underwrite, decide claims and pay out. | Owner |
| D2 | **Stages:** Class 1–10 (`SCHOOL`), Class 11–12 (`HIGHER_SEC`, "college"/PUC/Intermediate), Degree = 4 years (`DEGREE`, Year 1–4). Each stage starts with a **new policy**. | Owner, [UI] |
| D3 | **Renewal is yearly; the policy term follows the academic year.** One `policy_term` per policy per academic year. Renewal never creates a new policy. | Owner |
| D4 | **Premium is charged once per policy per academic year** (not per fee payment), chosen by the **annual fee**: below ₹40,000 → ₹2,000; ₹40,000 to ₹80,000 → ₹3,000; above ₹80,000 up to ₹4,00,000 → ₹4,000; above ₹4,00,000 → ₹5,000. | Owner; boundaries [A1] |
| D5 | **Credits:** Motivone issues credits to institutions. **1 credit = ₹1.** The institution uses credits to pay premium on time, because parents may pay fees late. Credits are **returned** to the institution when the parents pay the fees. The balance is **never below 0**. | Owner |
| D6 | The **institution pays** the premium (from credits). Only the **policyholder** can claim. | Owner |
| D7 | **Claim triggers:** death or permanent disability of the Head of Family (HOF). | [UI] T&C 3 |
| D8 | **Benefit:** fees are paid **per fee cycle**, to the **claimant's bank account**, until the **end of the current stage** (not the end of the current class), provided the student continues education. **The policy ends once the claim is done**, and only after the stage ends. | Owner |
| D9 | **Class 10 extension:** if the parent dies (HOF event) while the student is in **Class 10**, the benefit also covers the **two years of PUC/Intermediate (Class 11 and 12)**. | Owner (latest) |
| D10 | **Family cap:** at most **2 insured children per family**. A third child cannot be insured. | Owner |
| D11 | **Nominee (only this case is built):** policyholder + **one nominee aged 18 or more**. Nominee's mobile is **mandatory** and OTP-verified at application; nominee's mobile, email and Aadhaar must **differ** from the policyholder's; **Aadhaar proves the relationship**; a **student can never be a nominee**. If the HOF refuses to pay, the nominee takes the HOF's place and the policy continues. | Owner |
| D12 | **Access ID ("password" for claiming/viewing details):** `MOTIV` + first 2 letters of the child's first name + first 2 letters of the policyholder's first name + admission number + `-` + institution code. It **never changes**. It is stored **only as a hash**. It works like an Aadhaar-style identifier: other factors (mobile OTP) protect the account even if it leaks. | Owner |
| D13 | **Policy number** uses the same format as the access ID. The policy number **changes** if the student changes institution (new admission number and institution code). **Old numbers are kept** and stay searchable. The access ID does **not** change. | Owner |
| D14 | **Policyholder login:** by mobile number **or** policy number, with OTP (MFA). After login the holder sees **all of their policies**; the **access ID is required to open the details** of a policy. **Claims need login + access ID + OTP.** | Owner |
| D15 | **Policyholder portal = dashboard (all policy information) + claim form. Nothing else.** | Owner |
| D16 | **Documents:** Motivone stores **soft copies only** (files outside the database, referenced by key). Required documents follow the UI code (§8.2). Limits: PDF/JPG/PNG, 5 MB each. | Owner, [UI] |
| D17 | **One Motivone staff member is allotted to each institution** (relationship manager) for all operations. | Owner |
| D18 | Employees, school users: **MFA mandatory.** | Owner |
| D19 | **Service area:** Andhra Pradesh, Telangana, Karnataka. | [UI] |
| D20 | **HOF rules** (T&C 2): father by default if alive and in the household; mother only if single (widowed or legally divorced) and not remarried; remarriage → spouse/father becomes HOF; misrepresentation → revocation. | [UI] |
| D21 | **Covered expenses:** school fees and examination fees only. | [UI] T&C 6 |
| D22 | **GST:** not decided; add nullable tax columns now for later use. | Owner |
| D23 | The **admin portal is a separate domain**, concept not planned yet. The database must not block it. | Owner |
| D24 | PostgreSQL in **Docker Compose** locally, accessed via `psql`; later cloud. Build a **basic** database now and **change it later**. | Owner |

---

## 3. Assumptions and open items

### 3.1 Assumptions built in (confirm with the client)
| ID | Assumption | If wrong |
|---|---|---|
| A1 | Band edges: exactly ₹40,000 → ₹3,000; exactly ₹80,000 → ₹3,000; exactly ₹4,00,000 → ₹4,000. | Edit one `premium_band` row. |
| A2 | A policy term becomes `IN_FORCE` when its premium has been debited from the institution's credits. | Change the trigger that sets `in_force_from`. |
| A3 | If credits are insufficient, the debit is rejected, the term stays `PENDING_PREMIUM`, and cover does not start. No grace period. | Add a grace rule later. |
| A4 | Returned credits can be partial (as fee cycles are paid); the total returned for a term never exceeds the premium debited for it. | Relax one check. |
| A5 | **The nominee gets a login and claim right from issuance**, because the HOF himself cannot claim after his own death or disability. This sits against "only the policyholder claims" and needs client confirmation. | Remove the nominee's `policy_access` row/permission. |
| A6 | Exactly one nominee per policy (a `priority = 1` check that can be dropped later). | Drop `ck_policy_nominee_single`. |
| A7 | The family cap of 2 counts **children ever insured**, for the whole lifetime; slots are not freed when a child finishes. The number 2 is a system setting. | Change setting / add a release rule. |
| A8 | One non-rejected, non-withdrawn claim per policy (the policy ends once a claim is done). | Drop one partial unique index. |
| A9 | Class 10 extension: Classes 11 and 12 follow in the next two consecutive academic years; benefit covers the remaining cycles of the event year plus the next two academic years. | Change the benefit-end rule in one function. |
| A10 | After a claim is approved, **no further renewals or premiums** are due on that policy. | Add a premium-waiver rule. |
| A11 | Admission numbers: uppercase letters, digits and hyphens only. Institution codes: 2–12 uppercase letters/digits, **no hyphen**, so the last hyphen-separated part of a policy number is always the institution code. | Loosen the two CHECKs. |
| A12 | Names used in the access ID are uppercase, Latin-letter versions (the app transliterates Telugu/Kannada names into `first_name_latin`). | Add rules in the app. |
| A13 | Academic years run 1 June to 31 May and are seeded for 2024-25 … 2044-45. | Edit rows. |
| A14 | Mobile format `+91` followed by 10 digits; PIN 6 digits; IFSC `AAAA0XXXXXX`. | Edit CHECKs. |
| A15 | Holders have **no stored password**; their login proof is mobile OTP plus the access ID. School users and employees have a password hash and MFA. | Add holder passwords later. |
| A16 | The family is found by the application (match on HOF identity) and passed to the database; the database only enforces the cap. | — |
| A17 | A benefit instalment equals the eligible fee of that fee cycle (school + exam fee only). No per-cycle monetary cap yet; a nullable cap column is reserved. | Add cap. |
| A18 | No row-level security in the first build; access control is enforced by the application using roles and scopes. | Add RLS (§11). |
| A19 | Premium cash from institutions is out of scope; only credit movements are recorded. | Add remittance tables (§11). |
| A20 | The 4 claim documents the form requires are mandatory; the 7-item checklist is stored but inactive (§8.2). | Flip `is_active`. |

### 3.2 Open items
Listed in §13. Nothing in the first build depends on an answer to them.

---

## 4. Core concepts (read this first)

1. **`person`** is any human (student, policyholder/HOF, nominee, claimant). One table, so one human is one row.
2. **`family`** groups the children of one household so the cap of 2 can be enforced by the database. `family_insured_child` holds the slots.
3. **`student`** is a `person` who studies; belongs to one `family`.
4. **`policy`** = contract for **one student for one stage**. **`policy_term`** = one academic year of that policy and carries the premium.
5. **HOF = insured life.** `policy_hof_assignment` says who the insured HOF is over time. After a substitution the nominee becomes the HOF/policyholder.
6. **Access ID** belongs to the **policy** (`policy_credential`), not to the person, because it contains the child's name and admission number.
7. **Credits** belong to the **institution** (`credit_account`); every change is a row in `credit_ledger`.
8. **Claim → decision → instalments → payments.** One instalment per fee cycle, each needing the institution's enrolment confirmation.
9. **Everything that can change later is data, not code:** stages, classes, premium bands, document types, roles, permissions, settings.

---

## 5. Conventions (apply to every table)

| Topic | Rule |
|---|---|
| Names | `snake_case`, singular table names. PK column = `<table>_id`. FK column = referenced PK name. |
| Keys | Business tables: `uuid` PK `DEFAULT gen_random_uuid()`. Small reference tables: `integer`/`smallint` identity, or a text code. Ledgers/logs: `bigint` identity. |
| Standard columns | Mutable tables: `created_at timestamptz NOT NULL DEFAULT now()`, `updated_at timestamptz NOT NULL DEFAULT now()`, `row_version integer NOT NULL DEFAULT 1` (a trigger bumps both). Append-only tables: `created_at` only. Written as **std** below. |
| Enumerations | `text` + a **named** `CHECK` constraint (`ck_<table>_<column>`). **Do not use PostgreSQL `ENUM` types** (they are hard to change). |
| Constraint names | Name every PK, FK, UNIQUE, CHECK, index: `pk_`, `fk_<table>_<ref>`, `uq_`, `ck_`, `ix_`, `ex_` (exclusion). Names let later migrations drop and re-add them. |
| Foreign keys | Every FK is `ON DELETE RESTRICT ON UPDATE RESTRICT` (the default). **No `ON DELETE CASCADE` on business data.** Every FK column has an index. |
| Deletion | No hard deletes of business records. Use a `status` or `deleted_at`. |
| Money | `numeric(12,2)` (ledger balances `numeric(14,2)`), rupees. Never `float`. |
| Time | `timestamptz` for moments, `date` for calendar dates. |
| Secrets | Never store a readable password, OTP, access ID, Aadhaar, account number. Store a hash (`*_hash`), an HMAC (`*_hmac`) or ciphertext (`*_ciphertext bytea`) plus a short `last4`. Hashing/encryption is done by the application (it holds the keys). |
| Extension points | `attributes jsonb NOT NULL DEFAULT '{}'` on `person`, `institution`, `application`, `policy`, `claim` for facts not yet modelled (not for rules or queryable business data). |
| Tunable numbers | In `system_setting`, not hard-coded (§6.1). |
| Reference numbers | Generated by `fn_next_ref(prefix, pad, with_year)` using `ref_counter`: `MOT-APP-YYYY-NNNNN`, `MOT-REN-YYYY-NNNN`, `MOT-CLM-YYYY-NNNN`, `MOT-QRY-YYYY-NNNN`, `MOT-SUB-YYYY-NNNN`, `MOT-SCH-NNNN`, `MOT-EMP-NNN`, `MOT-FAM-NNNNN`. The old UI format `MOT-PVR-YYYY-NNNNN` is **retired** (replaced by D13). |

---

## 6. Table specifications

Legend: PK primary key · FK foreign key · UQ unique · CK check · NN not null. "std" = standard columns (§5).

### 6.1 Reference and settings

**state** — `state_id smallint identity PK`; `code text NN UQ CK ^[A-Z]{2}$`; `name text NN UQ`; `is_serviceable boolean NN default false`.

**city** — `city_id integer identity PK`; `state_id smallint NN FK→state`; `name text NN`; UQ(`state_id`,`name`).

**education_stage** — `stage_code text PK CK ^[A-Z_]+$`; `name NN`; `seq smallint NN UQ`; `duration_years smallint NN CK >0`.
Seed: `SCHOOL`(10), `HIGHER_SEC`(2), `DEGREE`(4).

**class_level** — `class_code text PK CK ^[A-Z0-9]+$`; `stage_code NN FK→education_stage`; `seq_in_stage smallint NN CK >0`; `display_name NN`; UQ(`class_code`,`stage_code`) *(target of composite FKs)*; UQ(`stage_code`,`seq_in_stage`).
Seed: `C1`…`C10` in SCHOOL, `C11`,`C12` in HIGHER_SEC, `Y1`…`Y4` in DEGREE.

**academic_year** — `academic_year_id integer identity PK`; `start_year integer NN UQ`; `label text NN UQ` (e.g. `2026-27`); `start_date date NN`; `end_date date NN`; CK `end_date > start_date`; EXCLUDE no overlapping date ranges.

**premium_band** — `premium_band_id integer identity PK`; `fee_range numrange NN`; `premium_amount numeric(12,2) NN CK >0`; `valid_period daterange NN default [2026-01-01,)`; EXCLUDE (`fee_range` &&, `valid_period` &&) so bands never overlap.
Function `fn_premium_band_for_fee(annual_fee, on_date)` returns the band id (raises if none); `fn_premium_for_fee(...)` returns the amount.
Seed [A1]: `[0,40000)`→2000, `[40000,80000]`→3000, `(80000,400000]`→4000, `(400000,)`→5000.

**document_type** — `doc_type_code text PK`; `name NN`; `applies_to text NN CK IN ('APPLICATION','CLAIM','PERSON')`; `is_required boolean NN default false`; `is_active boolean NN default true`. Seed in §8.2.

**terms_version** — `terms_version_id integer identity PK`; `version_label text NN UQ`; `effective_from date NN`; `effective_to date`; `status text NN CK IN ('DRAFT','APPROVED','RETIRED')`; `wording_ref text`.

**system_setting** — `setting_key text PK`; `value_json jsonb NN`; `description text`; `updated_at timestamptz NN`; `updated_by_user_id uuid FK→user_account NULL` (FK added in the access phase).
Seed: `family.max_insured_children`=2 · `nominee.min_age_years`=18 · `hof.min_age_years`=18 · `document.max_bytes`=5242880 · `otp.max_attempts`=5 · `otp.expiry_minutes`=10 *(otp values are placeholders, [A])*.
Helper functions `fn_setting_int(key)` read these inside triggers.

**ref_counter** — `prefix text NN`, `year integer NN` (0 when the prefix has no year), `last_value integer NN default 0`; PK(`prefix`,`year`).

### 6.2 People, families, students

**person** (std) — `person_id uuid PK`; `first_name text NN CK btrim<>''`; `last_name text`; `full_name text GENERATED STORED (first_name || ' ' || last_name)`; `first_name_latin text` *(uppercase Latin form used for the access ID, A12)*; `dob date CK >= 1900-01-01`; `gender text CK IN ('MALE','FEMALE','OTHER')`; `mobile_e164 text CK ^\+91[0-9]{10}$`; `email citext`; `address_line text`; `city_id FK→city`; `pin_code text CK ^[0-9]{6}$`; `is_deceased boolean NN default false`; `deceased_on date`; `permanent_disability_on date`; `preferred_language text`; `attributes jsonb`.
CK `is_deceased = (deceased_on IS NOT NULL)`. Age is **never stored** (derive from `dob`). Mobile is **not unique** here (uniqueness lives on login identifiers).

**person_identity** (std) — `identity_id uuid PK`; `person_id NN FK→person`; `id_type text NN CK IN ('AADHAAR','PAN')`; `value_ciphertext bytea`; `last4 text NN CK ^[0-9A-Z]{4}$`; `value_hmac text NN`; `verification_status text NN default 'PENDING' CK IN ('PENDING','VERIFIED','REJECTED')`.
UQ(`person_id`,`id_type`); UQ(`id_type`,`value_hmac`) (the same Aadhaar can belong to only one person). [UI] Aadhaar is 12 digits, PAN 10 characters (validated by the app before hashing).

**family** (std) — `family_id uuid PK`; `family_ref text NN UQ default fn_next_ref('MOT-FAM',5,false)`.

**student** (std) — `student_id uuid PK`; `person_id NN UQ FK→person`; `family_id NN FK→family`.

**student_guardian** (std) — `student_guardian_id uuid PK`; `student_id NN FK`; `person_id NN FK→person`; `relationship text NN CK IN ('FATHER','MOTHER','LEGAL_GUARDIAN')`; `is_head_of_family boolean NN default false`; `valid_from date NN default current_date`; `valid_to date`; `verification_status text NN default 'PENDING' CK IN ('PENDING','VERIFIED','REJECTED')`.
CK `valid_to IS NULL OR valid_to > valid_from`; **partial UQ** (`student_id`) WHERE `is_head_of_family AND valid_to IS NULL` (one current HOF per student).

**bank_account** (std) — `bank_account_id uuid PK`; `owner_person_id NN FK→person`; `account_holder_name NN`; `bank_name NN`; `ifsc text NN CK ^[A-Z]{4}0[A-Z0-9]{6}$`; `account_no_ciphertext bytea NN`; `last4 text NN CK ^[0-9]{4}$`; `account_hmac text NN`; `verification_status text NN default 'PENDING' CK IN ('PENDING','VERIFIED','REJECTED')`; `verified_at timestamptz`; `proof_document_id uuid FK→document`.
UQ(`owner_person_id`,`account_hmac`).

### 6.3 Institutions, admissions, fees

**institution** (std) — `institution_id uuid PK`; `institution_code text NN UQ CK ^[A-Z0-9]{2,12}$` *(A11, no hyphen)*; `ref_no text NN UQ default fn_next_ref('MOT-SCH',4,false)`; `name NN`; `institution_type text NN CK IN ('SCHOOL','JUNIOR_COLLEGE','COLLEGE')`; `city_id NN FK→city`; `address_line`; `parent_institution_id uuid FK→institution` *(branches)*; `partner_status text NN default 'ACTIVE' CK IN ('ACTIVE','SUSPENDED','TERMINATED')`; `partner_since date`; `attributes jsonb`.
Trigger: the city's state must have `is_serviceable = true` [D19].
Trigger: after insert, create the institution's `credit_account` with balance 0.

**institution_agreement** (std) — `agreement_id uuid PK`; `institution_id NN FK`; `agreement_no text NN UQ`; `effective_from date NN`; `effective_to date`; `status text NN CK IN ('DRAFT','ACTIVE','SUSPENDED','ENDED')`; `signed_document_id uuid FK→document`; EXCLUDE (`institution_id` =, date range &&) WHERE `status='ACTIVE'`.

**student_admission** (std) — `admission_id uuid PK`; `student_id NN FK`; `institution_id NN FK`; `admission_no text NN CK ^[A-Z0-9-]+$` *(A11)*; `school_id_card_no text`; `admitted_on date NN`; `left_on date`; `status text NN default 'ACTIVE' CK IN ('ACTIVE','LEFT','TRANSFERRED','COMPLETED')`.
UQ(`institution_id`,`admission_no`); UQ(`admission_id`,`institution_id`) *(composite-FK target)*; UQ(`admission_id`,`student_id`) *(composite-FK target)*.

**student_academic_year** (std) — `student_academic_year_id uuid PK`; `student_id NN`; `admission_id NN`; `academic_year_id NN FK`; `class_code NN`; `stage_code NN`; `status text NN default 'ENROLLED' CK IN ('ENROLLED','PROMOTED','REPEATED','DISCONTINUED','COMPLETED')`.
**Composite FKs:** (`admission_id`,`student_id`)→`student_admission(admission_id,student_id)`; (`class_code`,`stage_code`)→`class_level(class_code,stage_code)`.
UQ(`admission_id`,`academic_year_id`); **partial UQ** (`student_id`,`academic_year_id`) WHERE `status <> 'DISCONTINUED'` (a student is enrolled in one class per year).

**fee_cycle** (std) — `fee_cycle_id uuid PK`; `institution_id NN FK`; `academic_year_id NN FK`; `class_code NN FK→class_level`; `cycle_no smallint NN CK >0`; `cycle_label text NN` (e.g. `ANNUAL`, `TERM_1`); `due_date date NN`; `fee_amount numeric(12,2) NN CK >=0`.
UQ(`institution_id`,`academic_year_id`,`class_code`,`cycle_no`).
Function `fn_annual_fee(institution_id, academic_year_id, class_code)` = sum of `fee_amount` (used for the premium band).

**fee_record** (std) — `fee_record_id uuid PK`; `student_academic_year_id NN FK`; `fee_cycle_id NN FK`; `fee_type text NN default 'SCHOOL_FEE' CK IN ('SCHOOL_FEE','EXAM_FEE')` *[D21]*; `amount_due numeric(12,2) NN CK >=0`; `amount_paid numeric(12,2) NN default 0 CK >=0`; `paid_on date`; `receipt_document_id uuid FK→document`; `status text NN default 'PENDING' CK IN ('PENDING','PARTIAL','PAID','WAIVED')`.
UQ(`student_academic_year_id`,`fee_cycle_id`,`fee_type`). Trigger: the fee cycle's institution, year and class must equal those of the student's enrolment row.

### 6.4 Identity and access

**user_account** (std) — `user_id uuid PK`; `principal_type text NN CK IN ('HOLDER','SCHOOL_USER','EMPLOYEE')`; `person_id uuid FK→person`; `email citext`; `password_hash text`; `hash_algo text`; `status text NN default 'PENDING_ACTIVATION' CK IN ('PENDING_ACTIVATION','ACTIVE','LOCKED','DISABLED')`; `mfa_required boolean NN default true`; `failed_attempts integer NN default 0`; `locked_until timestamptz`; `last_login_at timestamptz`.
CK: `HOLDER` ⇒ `person_id NOT NULL AND password_hash IS NULL` [A15]; `SCHOOL_USER`/`EMPLOYEE` ⇒ `email NOT NULL AND password_hash NOT NULL`. UQ(`person_id`) WHERE not null (one holder account per person). CK `mfa_required` must be true for SCHOOL_USER/EMPLOYEE [D18].

**user_login_identifier** (std) — `identifier_id uuid PK`; `user_id NN FK`; `id_type text NN CK IN ('MOBILE','EMAIL')`; `value_normalized text NN`; `is_verified boolean NN default false`; `verified_at timestamptz`; UQ(`id_type`,`value_normalized`).
*Policy-number login is not stored here:* the application finds the policy through `policy_number_history` and then the holder through `policy_access`.

**school_user** (std) — `user_id uuid PK FK→user_account`; `institution_id NN FK`; `designation text`; `status text NN default 'ACTIVE' CK IN ('ACTIVE','INACTIVE')`. Trigger: the account must be `SCHOOL_USER`.

**department** (std) — `department_id integer identity PK`; `code text NN UQ`; `name NN`.

**employee** (std) — `employee_id uuid PK`; `user_id NN UQ FK→user_account`; `emp_code text NN UQ default fn_next_ref('MOT-EMP',3,false)`; `first_name NN`; `last_name`; `job_title`; `department_id FK`; `manager_employee_id FK→employee`; `status text NN default 'ACTIVE' CK IN ('ACTIVE','INACTIVE')`; `joined_on date`. Trigger: the account must be `EMPLOYEE`.

**employee_institution_assignment** (std) — `assignment_id uuid PK`; `employee_id NN FK`; `institution_id NN FK`; `valid_from date NN default current_date`; `valid_to date`; `assigned_by_user_id FK→user_account`; EXCLUDE (`institution_id` =, `daterange(valid_from,valid_to,'[)')` &&) so **exactly one staff member per institution at a time** [D17].

**role** — `role_id integer identity PK`; `code text NN UQ`; `principal_type text NN CK IN ('HOLDER','SCHOOL_USER','EMPLOYEE')`; `name NN`; `is_system boolean NN default true`.
**permission** — `permission_id integer identity PK`; `code text NN UQ` (e.g. `claims.decide`); `module text NN`; `description`.
**role_permission** — `role_id NN FK`; `permission_id NN FK`; `data_scope text NN CK IN ('SELF','OWN_INSTITUTION','ASSIGNED_INSTITUTIONS','DEPARTMENT','ALL')`; PK(`role_id`,`permission_id`).
**user_role** — `user_id NN FK`; `role_id NN FK`; `valid_from date NN default current_date`; `valid_to date`; `scope_institution_id uuid FK→institution`; PK(`user_id`,`role_id`,`valid_from`).
Seed (starter, [A]): roles `POLICYHOLDER`, `NOMINEE`, `SCHOOL_ADMIN`, `SCHOOL_STAFF`, `RELATIONSHIP_MANAGER`, `CLAIMS_OFFICER`, `CLAIMS_APPROVER`, `FINANCE_OFFICER`, `COMPLIANCE_AUDITOR`, `SYSTEM_ADMIN`; permissions in §8.3.

**user_session** — `session_id uuid PK`; `user_id NN FK`; `token_hash text NN UQ`; `client_app text NN CK IN ('HOLDER_PORTAL','INSTITUTION_PORTAL','ADMIN_PORTAL')`; `issued_at`; `expires_at NN`; `revoked_at`; `mfa_verified_at`; `ip inet`; `user_agent text`. CK `expires_at > issued_at`.

**otp_challenge** — `otp_id uuid PK`; `purpose text NN CK IN ('LOGIN','CLAIM_SUBMISSION','CONTACT_VERIFICATION','EMPLOYEE_MFA','PASSWORD_RESET')`; `channel text NN CK IN ('SMS','EMAIL')`; `destination_hash text NN`; `code_hash text NN`; `user_id uuid FK`; `policy_id uuid FK→policy`; `expires_at timestamptz NN`; `attempts integer NN default 0`; `max_attempts integer NN default 5`; `consumed_at timestamptz`; `requested_ip inet`; `created_at`. CK `attempts <= max_attempts`; CK `expires_at > created_at`. Codes are never stored readable.

**password_reset_request** — `reset_id uuid PK`; `user_id NN FK`; `otp_id FK`; `token_hash text NN`; `status text NN CK IN ('REQUESTED','VERIFIED','COMPLETED','EXPIRED')`; `expires_at`; `completed_at`. Trigger: only `SCHOOL_USER`/`EMPLOYEE` accounts (holders' access ID never changes, D12).

### 6.5 Documents

**document** (std) — `document_id uuid PK`; `storage_key text NN UQ` *(location of the soft copy, D16)*; `original_filename NN`; `mime_type text NN CK IN ('application/pdf','image/jpeg','image/png')`; `byte_size integer NN CK >0 AND <= 5242880`; `sha256 text NN CK ^[0-9a-f]{64}$`; `scan_status text NN default 'PENDING' CK IN ('PENDING','CLEAN','INFECTED')`; `uploaded_by_user_id FK→user_account`; `retention_until date`; `deleted_at timestamptz`.

**person_document** — `person_id NN FK`; `document_id NN FK`; `doc_type_code NN FK→document_type`; `is_current boolean NN default true`; PK(`person_id`,`document_id`); **partial UQ** (`person_id`,`doc_type_code`) WHERE `is_current`.
**application_document** — `application_id NN FK`; `document_id NN FK`; `doc_type_code NN FK`; PK(`application_id`,`document_id`).

### 6.6 Applications

**application** (std) — `application_id uuid PK`; `ref_no text NN UQ`; `application_type text NN CK IN ('NEW','RENEWAL','STAGE_TRANSITION')`; `institution_id NN`; `admission_id NN`; `academic_year_id NN FK`; `class_code NN`; `stage_code NN`; `hof_person_id NN FK→person`; `nominee_person_id NN FK→person`; `nominee_relationship text NN`; `nominee_mobile_verified_at timestamptz NN`; `annual_fee_declared numeric(12,2) CK >=0`; `target_policy_id uuid FK→policy` *(RENEWAL: the policy renewed; STAGE_TRANSITION: the previous policy; NEW: null — the issued policy points back through `policy.issuing_application_id`)*; `terms_version_id NN FK`; `submitted_by_user_id FK→user_account`; `school_verified_at`; `school_verified_by_user_id FK`; `applicant_declaration_at`; `status text NN default 'DRAFT' CK IN ('DRAFT','SUBMITTED','SCHOOL_VERIFIED','UNDER_REVIEW','APPROVED','ISSUED','REJECTED','CANCELLED')`; `rejection_reason`; `attributes jsonb`.
**Composite FKs:** (`admission_id`,`institution_id`)→`student_admission(admission_id,institution_id)` (an institution can only apply for its own students); (`class_code`,`stage_code`)→`class_level`.
CK: `application_type='NEW' OR target_policy_id IS NOT NULL`; `status IN ('DRAFT','CANCELLED') OR applicant_declaration_at IS NOT NULL`; `status IN ('SCHOOL_VERIFIED','UNDER_REVIEW','APPROVED','ISSUED') ⇒ school_verified_at IS NOT NULL` *[UI: declaration + verification checklist mandatory]*.
Trigger: nominee rules (§7, rule R-NOM) and HOF age ≥ `hof.min_age_years`; the HOF person must be a guardian of the student.

**hof_declaration** (std) — `declaration_id uuid PK`; `application_id NN UQ FK`; `hof_person_id NN FK`; `relationship_to_student text NN CK IN ('FATHER','MOTHER','LEGAL_GUARDIAN')`; `single_parent_basis text CK IN ('WIDOWED','DIVORCED')`; `father_alive_and_resident boolean`; `remarried boolean NN default false`; `occupation text`; `employer text`; `annual_income numeric(14,2) CK >=0`; `major_illness_declared boolean NN default false`; `illness_details_ciphertext bytea`; `declared_at timestamptz NN`.
CK (D20): `relationship_to_student <> 'MOTHER' OR (single_parent_basis IS NOT NULL AND remarried = false)`.

**eligibility_check** — `check_id uuid PK`; `application_id NN FK`; `rule_code text NN CK IN ('SERVICE_AREA','FAMILY_CAP','HOF_ELIGIBILITY','STAGE_CLASS','NOMINEE_RULES','DUPLICATE_POLICY','FEE_MATCH')`; `result text NN CK IN ('PASS','FAIL','WARN')`; `detail text`; `checked_at timestamptz NN default now()`. Append-only.

**school_verification** (std) — `verification_id uuid PK`; `institution_id NN FK`; `verification_type text NN CK IN ('ENROLMENT','FEE_RECEIPT','CLASS_PROGRESSION','ADMISSION')`; **exactly one of** `application_id | claim_id | fee_record_id` (CK `num_nonnulls(...) = 1`); `status text NN default 'PENDING' CK IN ('PENDING','VERIFIED','QUERIED','REJECTED')`; `performed_by_user_id FK`; `performed_at`; `remarks`. *(Created after `claim` because it references it.)*

### 6.7 Policies

**policy** (std) — `policy_id uuid PK`; `policy_no text NN UQ CK ^MOTIV[A-Z]{4}[A-Z0-9-]+-[A-Z0-9]+$` *(D13: current number)*; `student_id NN FK`; `stage_code NN FK→education_stage`; `issuing_application_id NN UQ FK→application`; `predecessor_policy_id FK→policy`; `stage_end_academic_year_id NN FK→academic_year`; `terms_version_id NN FK`; `issued_on date NN`; `status text NN default 'ACTIVE' CK IN ('ACTIVE','CLAIM_IN_PROGRESS','BENEFIT_PAYING','ENDED','REVOKED','LAPSED')`; `ended_on date`; `end_reason text CK IN ('STAGE_COMPLETED','BENEFIT_COMPLETED','REVOKED_MISREPRESENTATION','INSTITUTION_EXIT','OTHER')`; `attributes jsonb`.
CK: `status = 'ENDED' ⇒ ended_on, end_reason NOT NULL`. **Partial UQ** (`student_id`,`stage_code`) WHERE `status IN ('ACTIVE','CLAIM_IN_PROGRESS','BENEFIT_PAYING','LAPSED')` (one live policy per student per stage).
**Trigger (family cap, D10):** before insert, lock the student's `family` row; if the student has no row in `family_insured_child`, give the next free slot; if the family already has `family.max_insured_children` insured children, **reject**.
**Trigger (policy number history):** after insert, add history row `ISSUED`; after a change of `policy_no`, close the open history row and add a new one `INSTITUTION_CHANGE`.

**policy_number_history** — `policy_number_history_id bigint identity PK`; `policy_id NN FK`; `policy_no text NN UQ` *(a retired number is never reused)*; `valid_from timestamptz NN default now()`; `valid_to timestamptz`; `reason text NN CK IN ('ISSUED','INSTITUTION_CHANGE','CORRECTION')`. Function `fn_find_policy_by_number(text)` searches current **and** retired numbers.

**policy_credential** — `policy_id uuid PK FK→policy`; `credential_hash text NN`; `hash_algo text NN`; `issued_at timestamptz NN default now()`; `failed_attempts integer NN default 0`; `locked_until timestamptz`; `last_verified_at timestamptz`. **Trigger: `credential_hash` can never be updated** (D12: never changes); only the counters may change.

**family_insured_child** — `family_id NN FK→family`; `slot smallint NN CK >=1`; `student_id NN UQ FK→student`; `assigned_at timestamptz NN default now()`; PK(`family_id`,`slot`). The trigger above fills it; the limit comes from the setting, so the cap can change without altering the table.

**policy_term** (std) — `policy_term_id uuid PK`; `policy_id NN FK`; `academic_year_id NN FK`; `institution_id NN FK` *(the institution paying this term)*; `annual_fee_snapshot numeric(12,2) NN CK >=0`; `premium_band_id NN FK→premium_band`; `premium_amount numeric(12,2) NN CK >0`; `tax_rate numeric(5,2)`; `tax_amount numeric(12,2)`; `source_application_id NN FK→application`; `status text NN default 'PENDING_PREMIUM' CK IN ('PENDING_PREMIUM','IN_FORCE','EXPIRED','CANCELLED')`; `in_force_from timestamptz`.
UQ(`policy_id`,`academic_year_id`) (one term per academic year, D3). CK `status <> 'IN_FORCE' OR in_force_from IS NOT NULL`. Trigger: `premium_amount` must equal the band amount for `annual_fee_snapshot`; the academic year must not be after the policy's `stage_end_academic_year_id`; no new term once a claim on the policy is approved (A10). `tax_*` stay NULL until GST is decided (D22).

**policy_hof_assignment** (std) — `assignment_id uuid PK`; `policy_id NN FK`; `person_id NN FK→person`; `valid_from date NN`; `valid_to date`; `reason text NN CK IN ('INITIAL','NOMINEE_SUBSTITUTION','CORRECTION')`; EXCLUDE (`policy_id` =, date range &&) so one insured HOF at any time.

**policy_nominee** (std) — `nominee_id uuid PK`; `policy_id NN FK`; `nominee_person_id NN FK→person`; `relationship text NN`; `priority smallint NN default 1 CK ck_policy_nominee_single (priority = 1)` *(A6)*; `status text NN default 'ACTIVE' CK IN ('ACTIVE','ACTIVE_SUBSTITUTE','REMOVED')`; `mobile_verified_at timestamptz NN`; `nominated_on date NN default current_date`.
**Partial UQ** (`policy_id`,`priority`) WHERE `status <> 'REMOVED'`. Trigger: nominee rules (R-NOM).

**hof_substitution** (std) — `substitution_id uuid PK`; `ref_no text NN UQ default fn_next_ref('MOT-SUB',4,true)`; `policy_id NN FK`; `nominee_id NN FK→policy_nominee`; `reason text NN CK IN ('HOF_REFUSED_PAYMENT','HOF_DECEASED','HOF_DISABLED','OTHER')`; `requested_by_user_id FK`; `evidence_document_id FK→document`; `status text NN default 'REQUESTED' CK IN ('REQUESTED','UNDER_REVIEW','APPROVED','REJECTED')`; `decided_by_employee_id FK`; `decided_at`; `effective_date date`.
Function `fn_apply_hof_substitution(substitution_id)` (one transaction): closes the current `policy_hof_assignment`, opens one for the nominee (`NOMINEE_SUBSTITUTION`), sets the nominee `ACTIVE_SUBSTITUTE`, adds the nominee's HOF-role `policy_access`, leaves the policy and its terms untouched (D11).

**policy_institution_history** (std) — `id uuid PK`; `policy_id NN FK`; `institution_id NN FK`; `admission_id NN FK→student_admission`; `valid_from date NN`; `valid_to date`; `reason text NN CK IN ('INITIAL','SAME_CITY_BRANCH','RELOCATION_AFTER_HOF_DEATH','OTHER')`; `approved_by_employee_id FK`; EXCLUDE one institution at a time per policy. The current row decides the institution code in the policy number.

**policy_access** (std) — `policy_access_id uuid PK`; `user_id NN FK`; `policy_id NN FK`; `access_role text NN CK IN ('HOF','NOMINEE')`; `can_view boolean NN default true`; `can_claim boolean NN default true`; `valid_from date NN default current_date`; `valid_to date`; UQ(`user_id`,`policy_id`,`access_role`). **Who may see or claim a policy** (D14, D15).

### 6.8 Institution credits

**credit_account** (std) — `credit_account_id uuid PK`; `institution_id NN UQ FK`; `balance numeric(14,2) NN default 0 CK ck_credit_balance_nonneg (balance >= 0)` [D5].

**credit_ledger** (append-only) — `entry_id bigint identity PK`; `credit_account_id NN FK`; `entry_type text NN CK IN ('ISSUE','PREMIUM_DEBIT','RESTORE','ADJUST_CREDIT','ADJUST_DEBIT')`; `direction text GENERATED STORED` (`CR` for ISSUE/RESTORE/ADJUST_CREDIT, `DR` for PREMIUM_DEBIT/ADJUST_DEBIT); `amount numeric(14,2) NN CK >0`; `balance_after numeric(14,2) NN`; `policy_term_id uuid FK`; `fee_record_id uuid FK`; `external_ref text` *(reserved for bank/receipt references later)*; `note text`; `created_by_user_id FK`; `created_at timestamptz NN default now()`.
CK: PREMIUM_DEBIT and RESTORE need `policy_term_id`; ADJUST_* need `note`. **Partial UQ** (`policy_term_id`) WHERE `entry_type='PREMIUM_DEBIT'` (one debit per term).
Trigger (before insert): lock the account row, apply ± amount, set `balance_after`; a negative result is rejected [D5]; for PREMIUM_DEBIT the amount must equal the term's `premium_amount` and the account must belong to the term's institution; for RESTORE the running total for that term must not exceed its debit [A4]. After a PREMIUM_DEBIT, set the term `IN_FORCE` [A2]. Updates/deletes are blocked.

### 6.9 Claims and benefit

**claim** (std) — `claim_id uuid PK`; `ref_no text NN UQ default fn_next_ref('MOT-CLM',4,true)`; `policy_id NN FK`; `policy_term_id NN FK`; `student_id NN FK`; `submitted_by_user_id NN FK→user_account`; `claimant_person_id NN FK→person`; `insured_person_id NN FK→person` *(the HOF who died or was disabled)*; `event_type text NN CK IN ('DEATH','PERMANENT_DISABILITY')`; `event_date date NN`; `description text`; `class_code_at_event text NN FK→class_level`; `credential_verified_at timestamptz NN`; `submission_otp_id NN UQ FK→otp_challenge`; `declaration_accepted_at timestamptz NN`; `status text NN default 'NOTIFIED' CK IN ('NOTIFIED','DOCUMENTS_PENDING','UNDER_VERIFICATION','ASSESSMENT','APPROVED','REJECTED','BENEFIT_PAYING','COMPLETED','WITHDRAWN')`; `assigned_employee_id FK`; `benefit_end_academic_year_id FK→academic_year`; `benefit_extension text CK IN ('NONE','CLASS10_TO_HIGHER_SEC')`; `opened_at`; `closed_at`; `attributes jsonb`.
**Partial UQ** (`policy_id`) WHERE `status NOT IN ('REJECTED','WITHDRAWN')` [A8].
Triggers: (1) the term belongs to the policy, the student matches the policy, and `event_date` lies inside the term's academic year and the term is `IN_FORCE`; (2) the submitter has an active `policy_access` with `can_claim` on this policy, and `claimant_person_id` equals the submitter's person; (3) `insured_person_id` equals the insured HOF on `event_date` (`policy_hof_assignment`); (4) the OTP is `CLAIM_SUBMISSION`, consumed, for the same user and policy; (5) `class_code_at_event` equals the student's class in that academic year; (6) on insert set the policy to `CLAIM_IN_PROGRESS`; (7) moving past `DOCUMENTS_PENDING` needs the 4 required claim documents present and none rejected.

**claim_status_history** — `id bigint identity PK`; `claim_id NN FK`; `from_status`; `to_status NN`; `changed_by_user_id FK`; `reason`; `changed_at NN default now()`. Written by a trigger on `claim.status`; append-only.

**claim_document** (std) — `claim_document_id uuid PK`; `claim_id NN FK`; `document_id NN FK`; `doc_type_code NN FK` (type must apply to CLAIM); `review_status text NN default 'RECEIVED' CK IN ('RECEIVED','ACCEPTED','REJECTED')`; `review_note`; `reviewed_by_employee_id FK`; UQ(`claim_id`,`document_id`).

**claim_decision** (std) — `decision_id uuid PK`; `claim_id NN FK`; `decision text NN CK IN ('APPROVE','REJECT')`; `rationale text`; `decided_by_employee_id NN FK`; `approved_by_employee_id NN FK`; `decided_at timestamptz NN default now()`; CK `decided_by_employee_id <> approved_by_employee_id` (maker ≠ checker).
**Benefit-end rule (function `fn_benefit_end_year(claim_id)`)**: normally the policy's `stage_end_academic_year_id`; **if `class_code_at_event = 'C10'` the end is the academic year two years after the event's academic year** (covers Classes 11–12) and `benefit_extension = 'CLASS10_TO_HIGHER_SEC'` [D9, A9]. After an APPROVE decision the trigger writes both onto the claim and sets claim `APPROVED` and policy `BENEFIT_PAYING`.

**benefit_instalment** (std) — `instalment_id uuid PK`; `claim_id NN FK`; `decision_id NN FK→claim_decision`; `fee_record_id NN FK`; `scheduled_amount numeric(12,2) NN CK >0`; `cap_amount numeric(12,2)` *(reserved, A17)*; `approved_amount numeric(12,2) CK >=0`; `enrolment_verification_id uuid FK→school_verification`; `status text NN default 'SCHEDULED' CK IN ('SCHEDULED','AWAITING_ENROLMENT','APPROVED','PAID','STOPPED_DISCONTINUED','STOPPED_BENEFIT_ENDED','REJECTED')`; `approved_by_employee_id FK`; `approved_at`; UQ(`claim_id`,`fee_record_id`).
CK `approved_amount IS NULL OR approved_amount <= scheduled_amount`. Triggers: the fee record belongs to the claim's student; its academic year is not after `claim.benefit_end_academic_year_id` and not before the event's academic year; the fee type is school/exam (D21); `APPROVED`/`PAID` needs a `VERIFIED` enrolment verification for that fee record and `approved_by_employee_id`.
*(Spelling note: "instalment" is used consistently in table and column names.)*

**claim_payment** (std) — `claim_payment_id uuid PK`; `instalment_id NN FK`; `bank_account_id NN FK`; `amount numeric(12,2) NN CK >0`; `status text NN default 'INITIATED' CK IN ('INITIATED','SUCCESS','FAILED','REVERSED')`; `utr_ref text UQ`; `paid_at`.
Triggers [D8]: the bank account's owner is the claim's `claimant_person_id` and is `VERIFIED`; the instalment is `APPROVED`; the sum of `SUCCESS` payments never exceeds `approved_amount`.

### 6.10 Support and audit

**support_query** (std) — `query_id uuid PK`; `ref_no text NN UQ default fn_next_ref('MOT-QRY',4,true)`; `source text NN CK IN ('SCHOOL_PORTAL','PUBLIC_FORM','STAFF_ENTERED')` *(no holder source, D15)*; `submitted_by_user_id FK`; `contact_name NN`; `contact_value NN`; `category text NN CK IN ('POLICY_INFORMATION','PREMIUM_PAYMENT','RENEWAL','CLAIM_SUPPORT','SCHOOL_VERIFICATION','DATA_CORRECTION','OTHER')` *[UI]*; `policy_id FK`; `claim_id FK`; `entered_reference_text`; `body text NN`; `status text NN default 'RECEIVED' CK IN ('RECEIVED','OPEN','IN_PROGRESS','RESOLVED','CLOSED')`; `assigned_employee_id FK`; `closed_at`.

**query_message** — `message_id uuid PK`; `query_id NN FK`; `author_type text NN CK IN ('REQUESTER','STAFF','SYSTEM')`; `author_user_id FK`; `body NN`; `is_internal boolean NN default false`; `created_at`.

**audit_event** (append-only) — `audit_id bigint identity PK`; `occurred_at timestamptz NN default now()`; `actor_user_id uuid FK`; `client_app text`; `action text NN` (`INSERT`,`UPDATE`,`DELETE`,`LOGIN_OK`,`LOGIN_FAIL`,`OTP_SENT`,`OTP_FAIL`,`VIEW_PII`,`EXPORT`,`PERMISSION_DENIED`,…); `entity_type text NN`; `entity_id text`; `changed_columns text[]`; `details jsonb`; `request_id text`; `ip inet`. UPDATE/DELETE blocked by trigger.
A generic trigger function `fn_audit_row()` is attached to: `policy`, `policy_term`, `policy_nominee`, `policy_credential`, `hof_substitution`, `credit_ledger`, `claim`, `claim_decision`, `benefit_instalment`, `claim_payment`, `bank_account`, `institution`, `user_account`, `person_identity`. It logs table, key, action and **changed column names**; **values of sensitive columns are never logged** (`*_hash`, `*_hmac`, `*_ciphertext`, `mobile_e164`, `email`, `dob`, `address_line`). The actor comes from the session setting `app.user_id`.

---

## 7. Business rules and where they are enforced

| ID | Rule | Enforced by |
|---|---|---|
| R-FAM | Max 2 insured children per family; the third is rejected; safe under simultaneous requests. | Trigger on `policy` with row lock on `family`; `family_insured_child` PK(`family_id`,`slot`), UQ(`student_id`); setting `family.max_insured_children`. |
| R-NOM | Nominee: age ≥ `nominee.min_age_years` on the nomination date; mobile OTP-verified; mobile differs from the HOF's; email differs from the HOF's when both exist; Aadhaar hash differs from the HOF's; nominee ≠ HOF; nominee is **not a student** (no row in `student`); Aadhaar copy uploaded (proves relationship). | Function `fn_validate_nominee(hof_person_id, nominee_person_id)` called by triggers on `application` and `policy_nominee`; NOT NULL `mobile_verified_at`; document requirement checked at application approval. |
| R-STAGE | Class must belong to the stage. | Composite FK to `class_level`. |
| R-ONE | One live policy per student per stage; one term per policy per academic year. | Partial UQ on `policy`; UQ on `policy_term`. |
| R-PREM | Premium equals the band for the annual fee. | Trigger on `policy_term` using `fn_premium_for_fee`. |
| R-CRED | Credits never negative; every movement logged; one debit per term; returns ≤ debit. | CK on `credit_account.balance`; trigger on `credit_ledger`; append-only. |
| R-LIVE | Cover is in force only after the premium debit. | Ledger trigger sets `IN_FORCE`; claim trigger requires `IN_FORCE`. |
| R-NUM | Policy number unique; every old number kept and findable; never reused. | UQ on `policy.policy_no` and `policy_number_history.policy_no`; `fn_find_policy_by_number`. |
| R-CRD | Access ID hash never changes. | Trigger on `policy_credential`. |
| R-HOF | Mother as HOF only if single and not remarried. | CK on `hof_declaration`. |
| R-AREA | Institution must be in a serviceable state. | Trigger on `institution`. |
| R-CLM | Claim only by a logged-in holder with `can_claim` on that policy, verified access ID, consumed claim OTP; insured = HOF on event date. | Claim NOT NULL columns and triggers. |
| R-DOC | 4 required claim documents before verification; file ≤ 5 MB, PDF/JPG/PNG. | Trigger on claim status; CK on `document`. |
| R-BEN | Benefit ends at stage end, or two years later after a Class 10 event; never beyond. | `fn_benefit_end_year`; trigger on `benefit_instalment`. |
| R-PAY | Payment only to the claimant's verified bank account, only for an approved instalment, never above the approved amount. | Triggers on `claim_payment`. |
| R-4EYE | The decider and the approver of a claim differ. | CK on `claim_decision`. |
| R-STAFF | One Motivone staff member per institution at a time. | EXCLUDE on `employee_institution_assignment`. |
| R-APPEND | Ledger, audit, status history, eligibility checks cannot be edited or deleted. | `fn_block_mutation` triggers. |
| R-ONECLAIM | One live claim per policy. | Partial UQ on `claim`. |

---

## 8. Seed data (reference rows the database needs on day one)

### 8.1 Basic reference
- `state`: AP, TS, KA (`is_serviceable = true`). No cities seeded; they are added with the first institution. [UI] lists no cities.
- `education_stage`, `class_level` as in §6.1.
- `academic_year`: 2024-25 … 2044-45, 1 June – 31 May [A13].
- `premium_band` as in §6.1.
- `system_setting` as in §6.1.
- `terms_version`: one row `PROPOSED-V1`, status `DRAFT`.
- `department`: `OPERATIONS`, `CLAIMS`, `FINANCE`, `COMPLIANCE`, `SUPPORT` *(starter, [A])*.

### 8.2 Document types
| Code | Applies to | Required | Active | Note |
|---|---|---|---|---|
| `STUDENT_PHOTO` | APPLICATION | no | yes | [UI] upload slot |
| `HOF_PHOTO` | APPLICATION | no | yes | [UI] |
| `STUDENT_AADHAAR_COPY` | APPLICATION | no | yes | [UI] |
| `MOTHER_AADHAAR_COPY` | APPLICATION | no | yes | [UI] (single-parent HOF) |
| `ADMISSION_PROOF` | APPLICATION | no | yes | [UI] |
| `APP_FEE_RECEIPT` | APPLICATION | no | yes | [UI] latest fee receipt |
| `NOMINEE_AADHAAR_COPY` | APPLICATION | **yes** | yes | [D11] proves relationship |
| `HOF_AADHAAR_COPY` | APPLICATION | no | **no** | gap: UI collects the number but has no upload slot |
| `CLAIM_FEE_RECEIPT` | CLAIM | **yes** | yes | [UI] `hcFeeReceipt` |
| `CLAIM_EVENT_PROOF` | CLAIM | **yes** | yes | [UI] death certificate / disability evidence |
| `CLAIM_STUDENT_PROOF` | CLAIM | **yes** | yes | [UI] student identity/admission proof |
| `CLAIM_BANK_PROOF` | CLAIM | **yes** | yes | [UI] bank proof |
| `CLAIM_OTHER` | CLAIM | no | yes | [UI] optional, multiple |
| `CLAIM_INSURED_ID`, `CLAIM_RELATIONSHIP_PROOF`, `CLAIM_ENROLMENT_CERT`, `CLAIM_FEE_STRUCTURE`, `CLAIM_FORM` | CLAIM | no | **no** | from the UI's 7-item checklist, which conflicts with the 4-item form [A20, O9] |

### 8.3 Starter permissions (assign to roles with a data scope)
`policies.read` · `applications.create` · `applications.verify` · `applications.review` · `claims.submit` · `claims.read` · `claims.verify` · `claims.decide` · `claims.approve` · `instalments.approve` · `payments.release` · `credits.read` · `credits.issue` · `institutions.manage` · `employees.manage` · `support.manage` · `documents.read` · `audit.read` · `reports.read`.
Starter mapping [A]: `POLICYHOLDER`/`NOMINEE` → `policies.read`, `claims.submit` (SELF); `SCHOOL_ADMIN`/`SCHOOL_STAFF` → `applications.create`, `applications.verify`, `policies.read`, `claims.read`, `documents.read`, `support.manage` (OWN_INSTITUTION); `RELATIONSHIP_MANAGER` → institution and application work (ASSIGNED_INSTITUTIONS); `CLAIMS_OFFICER` → `claims.verify`, `claims.decide`; `CLAIMS_APPROVER` → `claims.approve`, `instalments.approve`; `FINANCE_OFFICER` → `credits.*`, `payments.release`; `COMPLIANCE_AUDITOR` → `audit.read`; `SYSTEM_ADMIN` → `institutions.manage`, `employees.manage` (ALL). The full employee role catalogue is open [O8].

---

## 9. End-to-end data flows

**F1 Institution onboarding.** Staff creates `institution` (city in AP/TS/KA) → `institution_agreement` → trigger creates `credit_account` → `employee_institution_assignment` (one staff member) → `school_user` accounts + `user_role` → `fee_cycle` rows per academic year and class → Finance posts `credit_ledger` `ISSUE`.

**F2 New policy (school-originated).** School user finds or creates `person` (student, HOF, nominee), `person_identity` (hashed Aadhaar), `family`, `student`, `student_guardian` (HOF), `student_admission`, `student_academic_year` → nominee mobile verified by OTP (`otp_challenge` `CONTACT_VERIFICATION`) → `application` (+ `hof_declaration`, `application_document`, `person_document`) → `eligibility_check` rows (service area, family cap, HOF rule, stage/class, nominee rules) → `school_verification` (checklist) → applicant declaration → staff review → **issuance in one transaction:** `policy` (family cap trigger assigns slot) → `policy_number_history` → `policy_credential` (hash of access ID) → `policy_hof_assignment` → `policy_nominee` → `policy_institution_history` → holder and nominee `user_account` + `user_login_identifier` + `policy_access` → `policy_term` (annual fee from `fn_annual_fee`, band from `fn_premium_for_fee`) → `credit_ledger` `PREMIUM_DEBIT` → term `IN_FORCE`. If credits are short the debit is rejected and the term waits in `PENDING_PREMIUM`.

**F3 Annual renewal.** School confirms continued enrolment (`school_verification` `CLASS_PROGRESSION`) and records the new `student_academic_year` → `application` type `RENEWAL` → new `policy_term` for the next academic year → `PREMIUM_DEBIT`. Same policy, same number.

**F4 Fee payment and credit return.** Parent pays the school → `fee_record.amount_paid` updated → Finance/app posts `credit_ledger` `RESTORE` against the term (A4).

**F5 Stage transition.** At the end of Class 10, Class 12 or Year 4 the policy becomes `ENDED` (`STAGE_COMPLETED`) → a fresh `application` of type `STAGE_TRANSITION` → new `policy` (`predecessor_policy_id`) → new family-slot check does **not** consume another slot (same student).

**F6 Policyholder login.** Mobile or policy number → find user (via `user_login_identifier`, or `fn_find_policy_by_number` then `policy_access`) → `otp_challenge` `LOGIN` → `user_session` (`HOLDER_PORTAL`) → dashboard lists all policies from `policy_access` → opening one policy requires the access ID, checked against `policy_credential` (failed attempts counted, lockout).

**F7 Claim.** Logged-in holder or nominee opens the claim form → access ID verified (`credential_verified_at`) → event details + 4 required documents (`document`, `claim_document`) → claim OTP (`CLAIM_SUBMISSION`) → `claim` `NOTIFIED` (policy → `CLAIM_IN_PROGRESS`) → staff verification, institution confirmations (`school_verification`) → `claim_decision` (decider ≠ approver) → on APPROVE the benefit end year is set (Class 10 rule) and one `benefit_instalment` per remaining fee cycle is scheduled.

**F8 Benefit per fee cycle.** Instalment `SCHEDULED` → institution confirms the student is still enrolled for that cycle (`school_verification` `ENROLMENT`) → staff approves → `claim_payment` to the claimant's verified bank account → `PAID`. Student discontinues → `STOPPED_DISCONTINUED`; benefit end reached → `STOPPED_BENEFIT_ENDED`, claim `COMPLETED`, policy `ENDED` (`BENEFIT_COMPLETED`).

**F9 Nominee substitution.** Request (`hof_substitution`, evidence document) → staff review → approve → `fn_apply_hof_substitution`.

**F10 Institution change.** Staff approves → new `student_admission` at the new institution → `policy_institution_history` updated → `policy.policy_no` rewritten with the new admission number and institution code (old number stays in history) → access ID unchanged.

**F11 Employee / school user sign-in and recovery.** Email + password → MFA (`EMPLOYEE_MFA` OTP) → `user_session`; password recovery through `password_reset_request` (holders excluded).

**F12 Support query.** `support_query` + first `query_message` → staff assigns and replies → resolved/closed.

---

## 10. Security and privacy (design-level)

1. Aadhaar, PAN, bank account numbers: ciphertext + HMAC + last4 only; the application holds keys. Full values never leave the application layer and never appear in the audit log.
2. Access ID: stored hashed; shown to nobody after issuance; lockout after repeated failures (`policy_credential`). It is an identifier-class secret (D12); the OTP is the real second factor.
3. OTP: hashed, expiring, attempt-limited, single-use, tied to a purpose, user and (for claims) policy.
4. The student is a child: keep student data minimal; the consent register is deferred but `person` carries no more than the UI collects.
5. The major-illness answer is sensitive: only a flag plus encrypted details.
6. Documents: soft copies stored outside the database (D16), referenced by `storage_key`, scanned before use, size and type limited.
7. Separation of duties: decider ≠ approver; school users cannot decide claims; the audit log cannot be edited.
8. The application, not the database, enforces who can see what in the first build (A18). Because `institution_id` and `policy_id` are present throughout, row-level security can be added later without reshaping tables.
9. Regulatory review (IRDAI, DPDP Act, Aadhaar rules) is required before launch; this design does not claim compliance.

---

## 11. Room for future add-ons (how each one fits)

**Rules for every change:** only additive migrations (new table, new nullable column, new CHECK value by dropping and re-adding the *named* CHECK, new reference row). Never drop or rename a column, key or table that another table references until all dependants have been migrated. New columns on existing tables are **nullable first**, back-filled, then tightened. Never edit an applied migration; add a new one.

| Future need | What to add | What already makes it easy |
|---|---|---|
| New stage (e.g. PG) or class | Rows in `education_stage`, `class_level`. | Stages are data; composite FKs only reference the table. |
| Different family cap / nominee age / file size | Change a `system_setting` row. | Triggers read settings. |
| Cover options, stage-specific or age-based premium | Nullable `stage_code` / `cover_code` on `premium_band`; replace the exclusion constraint to include them. Add `cover_option`. | Premium is looked up by one function, stored as a snapshot on the term. |
| GST | Fill `tax_rate`, `tax_amount`; add `tax_rate` table; ledger debit = premium + tax. | Nullable tax columns exist. |
| Real premium cash from institutions | `premium_remittance`, `premium_remittance_line` referencing `credit_ledger` / `institution`. | `credit_ledger.external_ref`, `entry_type` list is a named CHECK. |
| Minor nominee, guardian, several nominees | `policy_nominee.guardian_person_id`, `nominee_type`; drop `ck_policy_nominee_single`; make the age rule setting-driven (already). | `priority` column and partial UQ already exist. |
| Institution claims when holder and nominee have died | New `access_role` value `INSTITUTION` (re-add `ck_policy_access_role`); new `claim.claimant_type`. | `claim.claimant_person_id` can be paired with an institution column; payments use `bank_account`. |
| Child with no living policyholder/nominee (orphan policy) | Product decision first; likely a `policy.insured_basis` column and a new application type. | `policy_hof_assignment` is separate from `policy`. |
| Inter-city relocation and fee cap (T&C 4) | `migration_fee_cap` table; `claim_decision.fee_cap_id`. | `policy_institution_history.reason` already has `RELOCATION_AFTER_HOF_DEATH`. |
| More claim documents | Rows in `document_type`; flip `is_active`/`is_required`. | Document rules are data. |
| Row-level security | `ALTER TABLE … ENABLE ROW LEVEL SECURITY` + policies on `institution_id` / `policy_access`. | Tenant keys present. |
| Separate admin portal | Its own tables prefixed `adm_`; same `user_account`, roles, permissions; `client_app = 'ADMIN_PORTAL'`. | Employees are a distinct principal type; sessions and audit carry `client_app`. |
| Notifications, consent, password history, retention | New tables referencing `person`, `user_account`, `document`. | `document.retention_until`, `deleted_at` already exist. |
| New fact on a core entity | Put in `attributes jsonb` first; promote to a real column when stable. | `attributes` exists on core tables. |
| Languages | Use `person.preferred_language`; add translation tables for reference names. | Text columns are Unicode. |
| Reports, dashboards | SQL views / materialized views (never stored counters). | Fully normalised data. |

---

## 12. Acceptance tests (the build must prove these)

Each test is a statement that must **fail with a constraint error** (F) or **succeed** (S).

| # | Test | Result |
|---|---|---|
| 1 | Insert a policy for a third insured child of a family. | F |
| 2 | Two simultaneous policy inserts for the 2nd and 3rd child of one family. | exactly one succeeds |
| 3 | Nominee born less than 18 years before nomination. | F |
| 4 | Nominee with the same mobile as the HOF. | F |
| 5 | Nominee with the same email as the HOF (both present). | F |
| 6 | Nominee with the same Aadhaar hash as the HOF. | F |
| 7 | A student's person set as nominee. | F |
| 8 | Nominee without a verified mobile (`mobile_verified_at` null). | F |
| 9 | Credit debit larger than the balance. | F |
| 10 | Two premium debits for the same term. | F |
| 11 | RESTORE totals exceeding the debit. | F |
| 12 | Premium debit sets the term `IN_FORCE`. | S |
| 13 | UPDATE or DELETE on `credit_ledger`, `audit_event`, `claim_status_history`. | F |
| 14 | Class `C11` with stage `SCHOOL`. | F |
| 15 | Two live policies for one student and stage. | F |
| 16 | A second `policy_term` for the same policy and academic year. | F |
| 17 | `policy_term.premium_amount` not equal to the band (annual fee 39,999 → 2,000; 40,000 → 3,000; 80,000 → 3,000; 80,001 → 4,000; 400,000 → 4,000; 400,001 → 5,000). | F on mismatch, S on match |
| 18 | Changing `policy_credential.credential_hash`. | F |
| 19 | Changing `policy.policy_no` keeps the old number in history and `fn_find_policy_by_number(old)` still finds the policy. | S |
| 20 | Reusing a retired policy number for another policy. | F |
| 21 | Policy number not starting with `MOTIV` + 4 letters, or without `-code`. | F |
| 22 | Claim by a user with no `policy_access` for the policy. | F |
| 23 | Claim with an unconsumed, reused or wrong-purpose OTP. | F |
| 24 | Claim whose `insured_person_id` is not the HOF on `event_date`. | F |
| 25 | Claim on a term that is not `IN_FORCE`. | F |
| 26 | Second non-rejected claim on one policy. | F |
| 27 | Moving a claim to `UNDER_VERIFICATION` with fewer than 4 required documents. | F |
| 28 | Decision where decider = approver. | F |
| 29 | Claim event in Class 10 → benefit end = event year + 2; event in Class 7 → benefit end = stage end. | S |
| 30 | Instalment for a fee record after the benefit end, or for another student. | F |
| 31 | Approving an instalment without a verified enrolment confirmation. | F |
| 32 | Payment to a bank account that is not the claimant's, or not verified. | F |
| 33 | Payments totalling more than the approved amount. | F |
| 34 | Two active staff assignments for one institution. | F |
| 35 | Institution in a state that is not serviceable. | F |
| 36 | Mother as HOF with `remarried = true`. | F |
| 37 | Document of 5,242,881 bytes, or MIME `text/html`. | F |
| 38 | Duplicate Aadhaar hash for two people. | F |
| 39 | Application for a student of another institution. | F |
| 40 | A holder `user_account` with a password hash, or an employee without MFA. | F |

---

## 13. Open items for the client

**Money**
- **O1** How do credits turn into cash for Motivone, and when? If every credit comes back when parents pay, where does Motivone's premium income come from? (Today only the credit ledger is built, A19.)
- **O2** Who approves credit issue, and is there a credit limit per institution?
- **O3** What if parents never pay by the end of the year? Is the credit lost to the institution?
- **O4** Does the band use school fee only or school + exam fee? Annual fee changes mid-year?
- **O5** Benefit amount: full eligible fee per cycle, or a cap per cycle/year/total? (A17)
- **O6** Are premiums waived after a claim? Any grace period for credit shortfalls? (A3, A10)

**People and policy**
- **O7** How is a family identified across schools; do first-enrolled children take the two places; do places ever free up? (A7, A16)
- **O8** Full employee/role list and permissions.
- **O9** Which claim document list is final: the form's 4 items or the checklist's 7? Is a HOF Aadhaar copy needed at application?
- **O10** Policy-number collision: a student who stays in the same institution with the same admission number gets the identical number for the next stage. What suffix or rule is used?
- **O11** What does "HOF refuses to pay" mean when the institution pays the premium (parent refuses to pay school fees)? Who proves it?
- **O12** Do nominees really have login and claim rights from day one? (A5)
- **O13** Can an institution change be approved when T&C 4 restricts transfers? Who approves it?

**Compliance**
- **O14** Retention periods, privacy notice, consent for children's data, data location (India), and whether collecting Aadhaar is legally permitted.
- **O15** Licensing and approval status of the product (the demo calls it a concept, not an approved product).
- **O16** Languages for notices and names; SMS/e-mail providers and templates.
