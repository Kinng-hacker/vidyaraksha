# Motivone · Pithru Vidya Raksha — ER Diagrams V3

Companion to `Motivone_PVR_Database_V3.md` (the V3 document). The V3 document defines every column and rule; this file shows **how the tables connect**, in what **order to create them**, and how records **move through their lifecycle**. If a diagram and the V3 document disagree, the V3 document wins; tell the owner so one of them can be fixed.

**How to read the diagrams**
- Crow's-foot notation: `||` exactly one, `o|` zero or one, `o{` zero or many, `|{` one or many.
- `PK` primary key, `FK` foreign key, `UK` unique. Only key columns and the columns that carry a rule are drawn; the V3 document lists all columns.
- Every foreign key is `ON DELETE RESTRICT`. Nothing cascades.
- Diagram 1 is the map; diagrams 2–7 zoom into each area. The same table may appear in more than one diagram.

---

## 1. Map of the whole model (entities only)

```mermaid
erDiagram
  STATE ||--o{ CITY : has
  CITY ||--o{ INSTITUTION : locates
  EDUCATION_STAGE ||--o{ CLASS_LEVEL : groups
  PERSON ||--o| STUDENT : "may be"
  FAMILY ||--o{ STUDENT : groups
  FAMILY ||--o{ FAMILY_INSURED_CHILD : "limits to 2"
  INSTITUTION ||--o{ STUDENT_ADMISSION : admits
  STUDENT ||--o{ STUDENT_ADMISSION : "admitted as"
  STUDENT_ADMISSION ||--o{ STUDENT_ACADEMIC_YEAR : "per year"
  STUDENT_ACADEMIC_YEAR ||--o{ FEE_RECORD : owes
  FEE_CYCLE ||--o{ FEE_RECORD : "billed as"
  INSTITUTION ||--o{ FEE_CYCLE : defines
  INSTITUTION ||--|| CREDIT_ACCOUNT : holds
  CREDIT_ACCOUNT ||--o{ CREDIT_LEDGER : records
  APPLICATION ||--o| POLICY : issues
  STUDENT ||--o{ POLICY : insured
  POLICY ||--o{ POLICY_TERM : "one per year"
  POLICY_TERM |o--o{ CREDIT_LEDGER : "premium debit and restores"
  POLICY ||--|| POLICY_CREDENTIAL : "access ID hash"
  POLICY ||--o{ POLICY_NUMBER_HISTORY : "numbers over time"
  POLICY ||--o{ POLICY_HOF_ASSIGNMENT : "insured HOF"
  POLICY ||--o{ POLICY_NOMINEE : nominates
  POLICY ||--o{ POLICY_ACCESS : "visible to"
  USER_ACCOUNT ||--o{ POLICY_ACCESS : "may view and claim"
  POLICY ||--o{ CLAIM : "subject of"
  CLAIM ||--o{ CLAIM_DECISION : decided
  CLAIM_DECISION ||--o{ BENEFIT_INSTALMENT : schedules
  BENEFIT_INSTALMENT ||--o{ CLAIM_PAYMENT : "paid by"
  CLAIM ||--o{ CLAIM_DOCUMENT : "supported by"
  DOCUMENT ||--o{ CLAIM_DOCUMENT : "file for"
  USER_ACCOUNT ||--o{ USER_SESSION : opens
  USER_ACCOUNT ||--o{ USER_ROLE : granted
  ROLE ||--o{ ROLE_PERMISSION : includes
  USER_ACCOUNT ||--o{ SUPPORT_QUERY : raises
  USER_ACCOUNT ||--o{ AUDIT_EVENT : "acts in"
```

---

## 2. Reference data, people, families, students, institutions, fees

```mermaid
erDiagram
  STATE ||--o{ CITY : contains
  CITY ||--o{ INSTITUTION : locates
  CITY |o--o{ PERSON : "lives in"
  INSTITUTION |o--o{ INSTITUTION : "parent of branch"
  INSTITUTION ||--o{ INSTITUTION_AGREEMENT : "contracts with Motivone"
  EDUCATION_STAGE ||--o{ CLASS_LEVEL : groups
  PERSON ||--o{ PERSON_IDENTITY : "Aadhaar and PAN hashes"
  PERSON ||--o| STUDENT : "may be"
  FAMILY ||--o{ STUDENT : groups
  FAMILY ||--o{ FAMILY_INSURED_CHILD : "has slots"
  STUDENT ||--o| FAMILY_INSURED_CHILD : "holds one slot"
  STUDENT ||--o{ STUDENT_GUARDIAN : has
  PERSON ||--o{ STUDENT_GUARDIAN : "acts as"
  PERSON ||--o{ BANK_ACCOUNT : owns
  STUDENT ||--o{ STUDENT_ADMISSION : "admitted as"
  INSTITUTION ||--o{ STUDENT_ADMISSION : admits
  STUDENT_ADMISSION ||--o{ STUDENT_ACADEMIC_YEAR : "placed each year"
  ACADEMIC_YEAR ||--o{ STUDENT_ACADEMIC_YEAR : calendar
  CLASS_LEVEL ||--o{ STUDENT_ACADEMIC_YEAR : "studies in"
  INSTITUTION ||--o{ FEE_CYCLE : defines
  ACADEMIC_YEAR ||--o{ FEE_CYCLE : within
  CLASS_LEVEL ||--o{ FEE_CYCLE : "for class"
  STUDENT_ACADEMIC_YEAR ||--o{ FEE_RECORD : owes
  FEE_CYCLE ||--o{ FEE_RECORD : "billed as"

  PERSON {
    uuid person_id PK
    text first_name
    text first_name_latin "used for access ID"
    date dob
    text mobile_e164
    citext email
    boolean is_deceased
  }
  PERSON_IDENTITY {
    uuid identity_id PK
    uuid person_id FK
    text id_type "AADHAAR or PAN"
    text value_hmac UK "unique per id_type"
    text last4
  }
  FAMILY {
    uuid family_id PK
    text family_ref UK
  }
  FAMILY_INSURED_CHILD {
    uuid family_id PK, FK
    smallint slot PK "limit from system_setting"
    uuid student_id FK, UK
  }
  STUDENT {
    uuid student_id PK
    uuid person_id FK, UK
    uuid family_id FK
  }
  STUDENT_GUARDIAN {
    uuid student_guardian_id PK
    uuid student_id FK
    uuid person_id FK
    text relationship
    boolean is_head_of_family "one current per student"
    date valid_from
    date valid_to
  }
  INSTITUTION {
    uuid institution_id PK
    text institution_code UK "no hyphen"
    text ref_no UK
    uuid city_id FK
    uuid parent_institution_id FK
    text partner_status
  }
  STUDENT_ADMISSION {
    uuid admission_id PK
    uuid student_id FK
    uuid institution_id FK
    text admission_no "UK with institution_id"
  }
  STUDENT_ACADEMIC_YEAR {
    uuid student_academic_year_id PK
    uuid student_id FK
    uuid admission_id FK
    integer academic_year_id FK
    text class_code FK
    text stage_code FK "class and stage must match"
    text status
  }
  FEE_CYCLE {
    uuid fee_cycle_id PK
    uuid institution_id FK
    integer academic_year_id FK
    text class_code FK
    smallint cycle_no
    numeric fee_amount
  }
  FEE_RECORD {
    uuid fee_record_id PK
    uuid student_academic_year_id FK
    uuid fee_cycle_id FK
    text fee_type "SCHOOL_FEE or EXAM_FEE"
    numeric amount_due
    numeric amount_paid
  }
  CLASS_LEVEL {
    text class_code PK
    text stage_code FK
    smallint seq_in_stage
  }
  ACADEMIC_YEAR {
    integer academic_year_id PK
    integer start_year UK
    date start_date
    date end_date
  }
```

---

## 3. Identity, access, roles, staff allotment

```mermaid
erDiagram
  PERSON |o--o| USER_ACCOUNT : "holder login"
  USER_ACCOUNT ||--o{ USER_LOGIN_IDENTIFIER : "signs in with"
  USER_ACCOUNT ||--o| SCHOOL_USER : "may be"
  INSTITUTION ||--o{ SCHOOL_USER : employs
  USER_ACCOUNT ||--o| EMPLOYEE : "may be"
  DEPARTMENT ||--o{ EMPLOYEE : "staffed by"
  EMPLOYEE |o--o{ EMPLOYEE : manages
  EMPLOYEE ||--o{ EMPLOYEE_INSTITUTION_ASSIGNMENT : "is allotted"
  INSTITUTION ||--o{ EMPLOYEE_INSTITUTION_ASSIGNMENT : "has one staff at a time"
  USER_ACCOUNT ||--o{ USER_ROLE : granted
  ROLE ||--o{ USER_ROLE : "assigned as"
  INSTITUTION |o--o{ USER_ROLE : "scope"
  ROLE ||--o{ ROLE_PERMISSION : includes
  PERMISSION ||--o{ ROLE_PERMISSION : "granted via"
  USER_ACCOUNT ||--o{ USER_SESSION : opens
  USER_ACCOUNT |o--o{ OTP_CHALLENGE : "issued to"
  POLICY |o--o{ OTP_CHALLENGE : "for policy"
  USER_ACCOUNT ||--o{ PASSWORD_RESET_REQUEST : requests
  OTP_CHALLENGE |o--o{ PASSWORD_RESET_REQUEST : verifies
  USER_ACCOUNT ||--o{ POLICY_ACCESS : "may view and claim"
  POLICY ||--o{ POLICY_ACCESS : "visible to"
  USER_ACCOUNT |o--o{ SYSTEM_SETTING : updates

  USER_ACCOUNT {
    uuid user_id PK
    text principal_type "HOLDER SCHOOL_USER EMPLOYEE"
    uuid person_id FK, UK "holders only"
    citext email
    text password_hash "null for holders"
    text status
    boolean mfa_required
  }
  USER_LOGIN_IDENTIFIER {
    uuid identifier_id PK
    uuid user_id FK
    text id_type "MOBILE or EMAIL"
    text value_normalized "UK with id_type"
  }
  EMPLOYEE_INSTITUTION_ASSIGNMENT {
    uuid assignment_id PK
    uuid employee_id FK
    uuid institution_id FK "no overlap per institution"
    date valid_from
    date valid_to
  }
  OTP_CHALLENGE {
    uuid otp_id PK
    text purpose "LOGIN CLAIM_SUBMISSION CONTACT_VERIFICATION EMPLOYEE_MFA PASSWORD_RESET"
    text code_hash
    uuid user_id FK
    uuid policy_id FK
    timestamptz expires_at
    integer attempts
    timestamptz consumed_at
  }
  ROLE_PERMISSION {
    integer role_id PK, FK
    integer permission_id PK, FK
    text data_scope "SELF OWN_INSTITUTION ASSIGNED_INSTITUTIONS DEPARTMENT ALL"
  }
  USER_SESSION {
    uuid session_id PK
    uuid user_id FK
    text client_app "HOLDER_PORTAL INSTITUTION_PORTAL ADMIN_PORTAL"
    timestamptz expires_at
  }
  SYSTEM_SETTING {
    text setting_key PK
    jsonb value_json
  }
```

---

## 4. Applications, documents, eligibility

```mermaid
erDiagram
  INSTITUTION ||--o{ APPLICATION : "originates"
  STUDENT_ADMISSION ||--o{ APPLICATION : "for"
  ACADEMIC_YEAR ||--o{ APPLICATION : "for year"
  CLASS_LEVEL ||--o{ APPLICATION : "for class"
  PERSON ||--o{ APPLICATION : "named as HOF"
  PERSON ||--o{ APPLICATION : "named as nominee"
  TERMS_VERSION ||--o{ APPLICATION : "accepted terms"
  USER_ACCOUNT |o--o{ APPLICATION : "submitted by"
  POLICY |o--o{ APPLICATION : "renewal or stage target"
  APPLICATION ||--o| HOF_DECLARATION : declares
  APPLICATION ||--o{ ELIGIBILITY_CHECK : "evaluated by"
  APPLICATION ||--o{ SCHOOL_VERIFICATION : "verified by school"
  APPLICATION ||--o{ APPLICATION_DOCUMENT : "supported by"
  DOCUMENT ||--o{ APPLICATION_DOCUMENT : "file for"
  DOCUMENT_TYPE ||--o{ APPLICATION_DOCUMENT : classifies
  PERSON ||--o{ PERSON_DOCUMENT : "has files"
  DOCUMENT ||--o{ PERSON_DOCUMENT : "file for"
  DOCUMENT_TYPE ||--o{ PERSON_DOCUMENT : classifies
  USER_ACCOUNT |o--o{ DOCUMENT : uploads
  APPLICATION ||--o| POLICY : "issues"

  APPLICATION {
    uuid application_id PK
    text ref_no UK
    text application_type "NEW RENEWAL STAGE_TRANSITION"
    uuid institution_id FK
    uuid admission_id FK "with institution_id"
    integer academic_year_id FK
    text class_code FK
    text stage_code FK
    uuid hof_person_id FK
    uuid nominee_person_id FK
    timestamptz nominee_mobile_verified_at
    uuid target_policy_id FK "null for NEW"
    text status
    timestamptz applicant_declaration_at
    timestamptz school_verified_at
  }
  HOF_DECLARATION {
    uuid declaration_id PK
    uuid application_id FK, UK
    text relationship_to_student
    text single_parent_basis
    boolean remarried
    boolean major_illness_declared
  }
  ELIGIBILITY_CHECK {
    uuid check_id PK
    uuid application_id FK
    text rule_code
    text result "PASS FAIL WARN"
  }
  DOCUMENT {
    uuid document_id PK
    text storage_key UK "soft copy location"
    text mime_type "pdf jpeg png"
    integer byte_size "max 5 MB"
    text sha256
    text scan_status
  }
  DOCUMENT_TYPE {
    text doc_type_code PK
    text applies_to "APPLICATION CLAIM PERSON"
    boolean is_required
    boolean is_active
  }
```

---

## 5. Policy, nominee, credentials, premium and institution credits

```mermaid
erDiagram
  APPLICATION ||--o| POLICY : "issued by"
  STUDENT ||--o{ POLICY : "insured as"
  EDUCATION_STAGE ||--o{ POLICY : "for stage"
  ACADEMIC_YEAR ||--o{ POLICY : "stage ends in"
  TERMS_VERSION ||--o{ POLICY : "under terms"
  POLICY |o--o| POLICY : "predecessor"
  POLICY ||--|| POLICY_CREDENTIAL : "access ID hash"
  POLICY ||--o{ POLICY_NUMBER_HISTORY : "numbers over time"
  POLICY ||--o{ POLICY_HOF_ASSIGNMENT : "insured HOF over time"
  PERSON ||--o{ POLICY_HOF_ASSIGNMENT : "is insured"
  POLICY ||--o{ POLICY_NOMINEE : nominates
  PERSON ||--o{ POLICY_NOMINEE : "named as"
  POLICY_NOMINEE ||--o{ HOF_SUBSTITUTION : "takes place via"
  POLICY ||--o{ HOF_SUBSTITUTION : undergoes
  POLICY ||--o{ POLICY_INSTITUTION_HISTORY : "designated institution"
  INSTITUTION ||--o{ POLICY_INSTITUTION_HISTORY : designated
  STUDENT_ADMISSION ||--o{ POLICY_INSTITUTION_HISTORY : "admission used"
  POLICY ||--o{ POLICY_ACCESS : "visible to"
  USER_ACCOUNT ||--o{ POLICY_ACCESS : "may view and claim"
  FAMILY ||--o{ FAMILY_INSURED_CHILD : "slots"
  STUDENT ||--o| FAMILY_INSURED_CHILD : "uses a slot"
  POLICY ||--o{ POLICY_TERM : "one per academic year"
  ACADEMIC_YEAR ||--o{ POLICY_TERM : "term period"
  INSTITUTION ||--o{ POLICY_TERM : "pays premium"
  PREMIUM_BAND ||--o{ POLICY_TERM : "prices"
  APPLICATION ||--o{ POLICY_TERM : "creates"
  INSTITUTION ||--|| CREDIT_ACCOUNT : holds
  CREDIT_ACCOUNT ||--o{ CREDIT_LEDGER : records
  POLICY_TERM |o--o{ CREDIT_LEDGER : "premium debit and restore"
  FEE_RECORD |o--o{ CREDIT_LEDGER : "triggers restore"

  POLICY {
    uuid policy_id PK
    text policy_no UK "current number"
    uuid student_id FK
    text stage_code FK
    uuid issuing_application_id FK, UK
    uuid predecessor_policy_id FK
    integer stage_end_academic_year_id FK
    text status
  }
  POLICY_NUMBER_HISTORY {
    bigint policy_number_history_id PK
    uuid policy_id FK
    text policy_no UK "never reused"
    timestamptz valid_from
    timestamptz valid_to
    text reason
  }
  POLICY_CREDENTIAL {
    uuid policy_id PK, FK
    text credential_hash "never changes"
    integer failed_attempts
    timestamptz locked_until
  }
  POLICY_TERM {
    uuid policy_term_id PK
    uuid policy_id FK
    integer academic_year_id FK "UK with policy_id"
    uuid institution_id FK
    numeric annual_fee_snapshot
    integer premium_band_id FK
    numeric premium_amount
    numeric tax_amount "reserved for GST"
    text status
  }
  POLICY_NOMINEE {
    uuid nominee_id PK
    uuid policy_id FK
    uuid nominee_person_id FK
    smallint priority "single nominee for now"
    timestamptz mobile_verified_at
    text status
  }
  POLICY_ACCESS {
    uuid policy_access_id PK
    uuid user_id FK
    uuid policy_id FK
    text access_role "HOF or NOMINEE"
    boolean can_claim
  }
  PREMIUM_BAND {
    integer premium_band_id PK
    numrange fee_range "no overlap"
    numeric premium_amount
    daterange valid_period
  }
  CREDIT_ACCOUNT {
    uuid credit_account_id PK
    uuid institution_id FK, UK
    numeric balance "never below 0"
  }
  CREDIT_LEDGER {
    bigint entry_id PK
    uuid credit_account_id FK
    text entry_type "ISSUE PREMIUM_DEBIT RESTORE ADJUST_CREDIT ADJUST_DEBIT"
    numeric amount
    numeric balance_after
    uuid policy_term_id FK
    uuid fee_record_id FK
  }
```

---

## 6. Claims, benefit instalments, payments

```mermaid
erDiagram
  POLICY ||--o{ CLAIM : "subject of"
  POLICY_TERM ||--o{ CLAIM : "in force at event"
  STUDENT ||--o{ CLAIM : beneficiary
  USER_ACCOUNT ||--o{ CLAIM : "submits after login"
  PERSON ||--o{ CLAIM : "claimant"
  PERSON ||--o{ CLAIM : "insured life at event"
  OTP_CHALLENGE ||--o| CLAIM : "verifies submission"
  CLASS_LEVEL ||--o{ CLAIM : "class at event"
  ACADEMIC_YEAR |o--o{ CLAIM : "benefit ends in"
  EMPLOYEE |o--o{ CLAIM : "assigned to"
  CLAIM ||--o{ CLAIM_STATUS_HISTORY : "trail"
  CLAIM ||--o{ CLAIM_DOCUMENT : "supported by"
  DOCUMENT ||--o{ CLAIM_DOCUMENT : "file for"
  DOCUMENT_TYPE ||--o{ CLAIM_DOCUMENT : classifies
  CLAIM ||--o{ SCHOOL_VERIFICATION : "verified by school"
  FEE_RECORD ||--o{ SCHOOL_VERIFICATION : "enrolment per cycle"
  INSTITUTION ||--o{ SCHOOL_VERIFICATION : performs
  CLAIM ||--o{ CLAIM_DECISION : decided
  EMPLOYEE ||--o{ CLAIM_DECISION : "decides or approves"
  CLAIM_DECISION ||--o{ BENEFIT_INSTALMENT : schedules
  CLAIM ||--o{ BENEFIT_INSTALMENT : "paid per fee cycle"
  FEE_RECORD ||--o{ BENEFIT_INSTALMENT : "covers"
  SCHOOL_VERIFICATION |o--o{ BENEFIT_INSTALMENT : "enrolment confirmed by"
  BENEFIT_INSTALMENT ||--o{ CLAIM_PAYMENT : "money movement"
  BANK_ACCOUNT ||--o{ CLAIM_PAYMENT : "credited to"
  PERSON ||--o{ BANK_ACCOUNT : owns

  CLAIM {
    uuid claim_id PK
    text ref_no UK
    uuid policy_id FK "one live claim per policy"
    uuid policy_term_id FK
    uuid student_id FK
    uuid submitted_by_user_id FK
    uuid claimant_person_id FK
    uuid insured_person_id FK
    text event_type "DEATH or PERMANENT_DISABILITY"
    date event_date
    text class_code_at_event FK
    timestamptz credential_verified_at
    uuid submission_otp_id FK, UK
    text status
    integer benefit_end_academic_year_id FK
    text benefit_extension "NONE or CLASS10_TO_HIGHER_SEC"
  }
  CLAIM_DECISION {
    uuid decision_id PK
    uuid claim_id FK
    text decision "APPROVE or REJECT"
    uuid decided_by_employee_id FK
    uuid approved_by_employee_id FK "different person"
  }
  BENEFIT_INSTALMENT {
    uuid instalment_id PK
    uuid claim_id FK
    uuid decision_id FK
    uuid fee_record_id FK "UK with claim_id"
    numeric scheduled_amount
    numeric approved_amount
    uuid enrolment_verification_id FK
    text status
  }
  CLAIM_PAYMENT {
    uuid claim_payment_id PK
    uuid instalment_id FK
    uuid bank_account_id FK "claimant verified account"
    numeric amount
    text utr_ref UK
    text status
  }
  SCHOOL_VERIFICATION {
    uuid verification_id PK
    uuid institution_id FK
    text verification_type
    uuid application_id FK "exactly one of three"
    uuid claim_id FK
    uuid fee_record_id FK
    text status
  }
  CLAIM_DOCUMENT {
    uuid claim_document_id PK
    uuid claim_id FK
    uuid document_id FK
    text doc_type_code FK
    text review_status
  }
  BANK_ACCOUNT {
    uuid bank_account_id PK
    uuid owner_person_id FK
    text ifsc
    text last4
    text verification_status
  }
```

---

## 7. Support and audit

```mermaid
erDiagram
  USER_ACCOUNT |o--o{ SUPPORT_QUERY : submits
  POLICY |o--o{ SUPPORT_QUERY : "about"
  CLAIM |o--o{ SUPPORT_QUERY : "about"
  EMPLOYEE |o--o{ SUPPORT_QUERY : "handled by"
  SUPPORT_QUERY ||--o{ QUERY_MESSAGE : thread
  USER_ACCOUNT |o--o{ QUERY_MESSAGE : writes
  USER_ACCOUNT |o--o{ AUDIT_EVENT : "acts in"

  SUPPORT_QUERY {
    uuid query_id PK
    text ref_no UK
    text source "SCHOOL_PORTAL PUBLIC_FORM STAFF_ENTERED"
    text category
    uuid policy_id FK
    uuid claim_id FK
    text status
  }
  AUDIT_EVENT {
    bigint audit_id PK
    timestamptz occurred_at
    uuid actor_user_id FK
    text client_app
    text action
    text entity_type
    text entity_id
    text changed_columns "names only, never values"
  }
```

---

## 8. Order in which to create tables (so no foreign key points at a missing table)

```mermaid
flowchart TD
  L0["Layer 0 · extensions, helper functions, ref_counter"]
  L1["Layer 1 · state, city, education_stage, class_level, academic_year, premium_band, document_type, terms_version"]
  L2["Layer 2 · person, person_identity, family, student, student_guardian"]
  L3["Layer 3 · institution, institution_agreement, student_admission, student_academic_year, fee_cycle, fee_record"]
  L4["Layer 4 · user_account, user_login_identifier, school_user, department, employee, employee_institution_assignment, role, permission, role_permission, user_role, user_session, otp_challenge, password_reset_request, system_setting"]
  L5["Layer 5 · document, bank_account<br/>then ADD the deferred document FKs"]
  L6["Layer 6 · application, hof_declaration, eligibility_check, application_document, person_document"]
  L7["Layer 7 · policy, policy_number_history, policy_credential, family_insured_child, policy_term, policy_hof_assignment, policy_nominee, hof_substitution, policy_institution_history, policy_access<br/>then ADD application.target_policy_id and otp_challenge.policy_id FKs"]
  L8["Layer 8 · credit_account, credit_ledger<br/>then ATTACH the institution trigger that creates credit_account"]
  L9["Layer 9 · claim, claim_status_history, claim_document, school_verification, claim_decision, benefit_instalment, claim_payment"]
  L10["Layer 10 · support_query, query_message, audit_event<br/>then ATTACH audit triggers"]
  L11["Layer 11 · seed data, then acceptance tests"]
  L0 --> L1 --> L2 --> L3 --> L4 --> L5 --> L6 --> L7 --> L8 --> L9 --> L10 --> L11
```

**Foreign keys that must be added after their table exists (circular or forward references)**

| Foreign key | Added in layer | Why it is late |
|---|---|---|
| `bank_account.proof_document_id` → `document` | 5 (created with `document`) | `document` comes after the access tables. |
| `institution_agreement.signed_document_id` → `document` | 5 (`ALTER TABLE`) | `institution_agreement` is created before `document`. |
| `fee_record.receipt_document_id` → `document` | 5 (`ALTER TABLE`) | same |
| `application.target_policy_id` → `policy` | 7 (`ALTER TABLE`) | `policy.issuing_application_id` already points at `application`; two tables cannot both be created first. |
| `otp_challenge.policy_id` → `policy` | 7 (`ALTER TABLE`) | `otp_challenge` is created before `policy`. |
| `school_verification.*` → `application`, `claim`, `fee_record` | 9 | needs `claim`. |
| `benefit_instalment.enrolment_verification_id` → `school_verification` | 9 | created after `school_verification` in the same layer. |

---

## 9. Lifecycles (allowed status changes)

### 9.1 Application
```mermaid
stateDiagram-v2
  [*] --> DRAFT
  DRAFT --> SUBMITTED : declaration signed
  SUBMITTED --> SCHOOL_VERIFIED : checklist done
  SCHOOL_VERIFIED --> UNDER_REVIEW : Motivone review
  UNDER_REVIEW --> APPROVED
  APPROVED --> ISSUED : policy created
  DRAFT --> CANCELLED
  SUBMITTED --> REJECTED
  UNDER_REVIEW --> REJECTED
  ISSUED --> [*]
  REJECTED --> [*]
  CANCELLED --> [*]
```

### 9.2 Policy
```mermaid
stateDiagram-v2
  [*] --> ACTIVE : issued
  ACTIVE --> CLAIM_IN_PROGRESS : claim notified
  CLAIM_IN_PROGRESS --> ACTIVE : claim rejected or withdrawn
  CLAIM_IN_PROGRESS --> BENEFIT_PAYING : claim approved
  BENEFIT_PAYING --> ENDED : benefit end reached
  ACTIVE --> ENDED : stage completed
  ACTIVE --> LAPSED
  LAPSED --> ACTIVE
  ACTIVE --> REVOKED : misrepresentation
  ENDED --> [*]
  REVOKED --> [*]
```

### 9.3 Policy term (one academic year)
```mermaid
stateDiagram-v2
  [*] --> PENDING_PREMIUM : term created
  PENDING_PREMIUM --> IN_FORCE : premium debited from credits
  PENDING_PREMIUM --> CANCELLED
  IN_FORCE --> EXPIRED : academic year over
  EXPIRED --> [*]
  CANCELLED --> [*]
```

### 9.4 Claim
```mermaid
stateDiagram-v2
  [*] --> NOTIFIED : login, access ID, OTP, declaration
  NOTIFIED --> DOCUMENTS_PENDING
  DOCUMENTS_PENDING --> UNDER_VERIFICATION : 4 required documents present
  UNDER_VERIFICATION --> ASSESSMENT
  ASSESSMENT --> APPROVED : decider and approver differ
  ASSESSMENT --> REJECTED
  APPROVED --> BENEFIT_PAYING : instalments scheduled
  BENEFIT_PAYING --> COMPLETED : benefit end reached
  NOTIFIED --> WITHDRAWN
  DOCUMENTS_PENDING --> WITHDRAWN
  UNDER_VERIFICATION --> WITHDRAWN
  REJECTED --> [*]
  WITHDRAWN --> [*]
  COMPLETED --> [*]
```

### 9.5 Benefit instalment (one per fee cycle)
```mermaid
stateDiagram-v2
  [*] --> SCHEDULED
  SCHEDULED --> AWAITING_ENROLMENT : fee cycle reached
  AWAITING_ENROLMENT --> APPROVED : institution confirms enrolment
  APPROVED --> PAID : payment SUCCESS
  AWAITING_ENROLMENT --> STOPPED_DISCONTINUED : student left
  SCHEDULED --> STOPPED_BENEFIT_ENDED
  AWAITING_ENROLMENT --> REJECTED
  PAID --> [*]
  STOPPED_DISCONTINUED --> [*]
  STOPPED_BENEFIT_ENDED --> [*]
  REJECTED --> [*]
```

### 9.6 Nominee substitution
```mermaid
stateDiagram-v2
  [*] --> REQUESTED
  REQUESTED --> UNDER_REVIEW
  UNDER_REVIEW --> APPROVED : nominee becomes HOF, policy continues
  UNDER_REVIEW --> REJECTED
  APPROVED --> [*]
  REJECTED --> [*]
```

---

## 10. Relationship catalogue (every foreign key)

All are `ON DELETE RESTRICT`. "1:N" reads parent to child. **Composite** keys use two columns together.

### 10.1 Reference, people, education
| Child column(s) | Parent | Cardinality | Notes |
|---|---|---|---|
| `city.state_id` | `state` | 1:N | |
| `class_level.stage_code` | `education_stage` | 1:N | |
| `person.city_id` | `city` | 1:N optional | |
| `person_identity.person_id` | `person` | 1:N | one row per `id_type` per person |
| `student.person_id` | `person` | 1:0..1 | unique |
| `student.family_id` | `family` | 1:N | |
| `family_insured_child.family_id` | `family` | 1:N | PK (`family_id`,`slot`) |
| `family_insured_child.student_id` | `student` | 1:0..1 | unique |
| `student_guardian.student_id` | `student` | 1:N | one current HOF per student |
| `student_guardian.person_id` | `person` | 1:N | |
| `bank_account.owner_person_id` | `person` | 1:N | |
| `institution.city_id` | `city` | 1:N | state must be serviceable |
| `institution.parent_institution_id` | `institution` | 1:N optional | branches |
| `institution_agreement.institution_id` | `institution` | 1:N | one ACTIVE at a time |
| `student_admission.student_id` | `student` | 1:N | |
| `student_admission.institution_id` | `institution` | 1:N | unique with `admission_no` |
| `student_academic_year` (`admission_id`,`student_id`) | `student_admission` (`admission_id`,`student_id`) | **composite** | row belongs to the same student as its admission |
| `student_academic_year.academic_year_id` | `academic_year` | 1:N | |
| `student_academic_year` (`class_code`,`stage_code`) | `class_level` (`class_code`,`stage_code`) | **composite** | class must belong to stage |
| `fee_cycle.institution_id` / `.academic_year_id` / `.class_code` | `institution` / `academic_year` / `class_level` | 1:N each | unique with `cycle_no` |
| `fee_record.student_academic_year_id` | `student_academic_year` | 1:N | |
| `fee_record.fee_cycle_id` | `fee_cycle` | 1:N | institution, year, class must match the enrolment |

### 10.2 Access
| Child column(s) | Parent | Cardinality | Notes |
|---|---|---|---|
| `user_account.person_id` | `person` | 1:0..1 | holders only |
| `user_login_identifier.user_id` | `user_account` | 1:N | (`id_type`,`value_normalized`) unique |
| `school_user.user_id` | `user_account` | 1:0..1 | shares the key |
| `school_user.institution_id` | `institution` | 1:N | |
| `employee.user_id` | `user_account` | 1:0..1 | |
| `employee.department_id` | `department` | 1:N | |
| `employee.manager_employee_id` | `employee` | 1:N optional | |
| `employee_institution_assignment.employee_id` / `.institution_id` / `.assigned_by_user_id` | `employee` / `institution` / `user_account` | 1:N each | one staff per institution at a time |
| `role_permission.role_id` / `.permission_id` | `role` / `permission` | N:M | carries `data_scope` |
| `user_role.user_id` / `.role_id` / `.scope_institution_id` | `user_account` / `role` / `institution` | N:M | dated |
| `user_session.user_id` | `user_account` | 1:N | |
| `otp_challenge.user_id` | `user_account` | 1:N optional | |
| `otp_challenge.policy_id` | `policy` | 1:N optional | **added late (layer 7)** |
| `password_reset_request.user_id` / `.otp_id` | `user_account` / `otp_challenge` | 1:N | school users and employees only |
| `system_setting.updated_by_user_id` | `user_account` | 1:N optional | |
| `policy_access.user_id` / `.policy_id` | `user_account` / `policy` | N:M | who may view and claim |

### 10.3 Documents, applications
| Child column(s) | Parent | Cardinality | Notes |
|---|---|---|---|
| `document.uploaded_by_user_id` | `user_account` | 1:N optional | |
| `person_document` (`person_id`,`document_id`,`doc_type_code`) | `person` / `document` / `document_type` | N:M | one current per type |
| `application_document` (`application_id`,`document_id`,`doc_type_code`) | `application` / `document` / `document_type` | N:M | |
| `institution_agreement.signed_document_id`, `fee_record.receipt_document_id`, `bank_account.proof_document_id`, `hof_substitution.evidence_document_id` | `document` | 1:N optional | **added late (layer 5)** except the last |
| `application.institution_id` | `institution` | 1:N | |
| `application` (`admission_id`,`institution_id`) | `student_admission` (`admission_id`,`institution_id`) | **composite** | an institution can only apply for its own students |
| `application.academic_year_id` | `academic_year` | 1:N | |
| `application` (`class_code`,`stage_code`) | `class_level` | **composite** | |
| `application.hof_person_id` / `.nominee_person_id` | `person` | 1:N each | nominee rules checked by trigger |
| `application.terms_version_id` | `terms_version` | 1:N | |
| `application.submitted_by_user_id` / `.school_verified_by_user_id` | `user_account` | 1:N optional | |
| `application.target_policy_id` | `policy` | 1:N optional | **added late (layer 7)** |
| `hof_declaration.application_id` | `application` | 1:0..1 | unique |
| `hof_declaration.hof_person_id` | `person` | 1:N | |
| `eligibility_check.application_id` | `application` | 1:N | append-only |

### 10.4 Policy, credits
| Child column(s) | Parent | Cardinality | Notes |
|---|---|---|---|
| `policy.student_id` | `student` | 1:N | one live policy per stage |
| `policy.stage_code` | `education_stage` | 1:N | |
| `policy.issuing_application_id` | `application` | 1:0..1 | unique |
| `policy.predecessor_policy_id` | `policy` | 1:0..1 | stage chain |
| `policy.stage_end_academic_year_id` | `academic_year` | 1:N | |
| `policy.terms_version_id` | `terms_version` | 1:N | |
| `policy_number_history.policy_id` | `policy` | 1:N | number unique forever |
| `policy_credential.policy_id` | `policy` | 1:1 | hash never changes |
| `policy_term.policy_id` | `policy` | 1:N | unique with `academic_year_id` |
| `policy_term.academic_year_id` / `.institution_id` / `.premium_band_id` / `.source_application_id` | `academic_year` / `institution` / `premium_band` / `application` | 1:N each | |
| `policy_hof_assignment.policy_id` / `.person_id` | `policy` / `person` | 1:N each | one insured HOF at a time |
| `policy_nominee.policy_id` / `.nominee_person_id` | `policy` / `person` | 1:N each | |
| `hof_substitution.policy_id` / `.nominee_id` / `.requested_by_user_id` / `.decided_by_employee_id` | `policy` / `policy_nominee` / `user_account` / `employee` | 1:N each | |
| `policy_institution_history.policy_id` / `.institution_id` / `.admission_id` / `.approved_by_employee_id` | `policy` / `institution` / `student_admission` / `employee` | 1:N each | one institution at a time |
| `credit_account.institution_id` | `institution` | 1:1 | created by trigger |
| `credit_ledger.credit_account_id` | `credit_account` | 1:N | append-only |
| `credit_ledger.policy_term_id` / `.fee_record_id` / `.created_by_user_id` | `policy_term` / `fee_record` / `user_account` | 1:N optional | one debit per term |

### 10.5 Claims, support, audit
| Child column(s) | Parent | Cardinality | Notes |
|---|---|---|---|
| `claim.policy_id` | `policy` | 1:N | one live claim per policy |
| `claim.policy_term_id` | `policy_term` | 1:N | must be IN_FORCE and belong to the policy |
| `claim.student_id` | `student` | 1:N | must be the policy's student |
| `claim.submitted_by_user_id` | `user_account` | 1:N | must hold `policy_access` with `can_claim` |
| `claim.claimant_person_id` / `.insured_person_id` | `person` | 1:N each | insured = HOF on event date |
| `claim.class_code_at_event` | `class_level` | 1:N | drives the Class 10 rule |
| `claim.submission_otp_id` | `otp_challenge` | 1:0..1 | one OTP, one claim |
| `claim.benefit_end_academic_year_id` | `academic_year` | 1:N optional | set on approval |
| `claim.assigned_employee_id` | `employee` | 1:N optional | |
| `claim_status_history.claim_id` / `.changed_by_user_id` | `claim` / `user_account` | 1:N | append-only |
| `claim_document.claim_id` / `.document_id` / `.doc_type_code` / `.reviewed_by_employee_id` | `claim` / `document` / `document_type` / `employee` | N:M | |
| `school_verification.institution_id` | `institution` | 1:N | |
| `school_verification.application_id` / `.claim_id` / `.fee_record_id` | `application` / `claim` / `fee_record` | 1:N optional | **exactly one** is set |
| `school_verification.performed_by_user_id` | `user_account` | 1:N optional | |
| `claim_decision.claim_id` | `claim` | 1:N | |
| `claim_decision.decided_by_employee_id` / `.approved_by_employee_id` | `employee` | 1:N each | must differ |
| `benefit_instalment.claim_id` / `.decision_id` / `.fee_record_id` | `claim` / `claim_decision` / `fee_record` | 1:N each | unique (`claim_id`,`fee_record_id`) |
| `benefit_instalment.enrolment_verification_id` | `school_verification` | 1:N optional | needed before APPROVED |
| `claim_payment.instalment_id` | `benefit_instalment` | 1:N | |
| `claim_payment.bank_account_id` | `bank_account` | 1:N | owner = claimant, verified |
| `support_query.submitted_by_user_id` / `.policy_id` / `.claim_id` / `.assigned_employee_id` | `user_account` / `policy` / `claim` / `employee` | 1:N optional | |
| `query_message.query_id` / `.author_user_id` | `support_query` / `user_account` | 1:N | |
| `audit_event.actor_user_id` | `user_account` | 1:N optional | append-only |

---

## 11. Where the future add-ons attach (no existing relationship changes)

```mermaid
erDiagram
  PREMIUM_BAND ||--o{ POLICY_TERM : "prices (today)"
  PREMIUM_BAND }o..o| COVER_OPTION : "FUTURE: cover or stage specific"
  CREDIT_LEDGER }o..o| PREMIUM_REMITTANCE_LINE : "FUTURE: real premium cash"
  PREMIUM_REMITTANCE ||..o{ PREMIUM_REMITTANCE_LINE : "FUTURE"
  INSTITUTION ||..o{ PREMIUM_REMITTANCE : "FUTURE"
  POLICY_NOMINEE }o..o| GUARDIAN_LINK : "FUTURE: minor nominee"
  POLICY_ACCESS }o..o| INSTITUTION : "FUTURE: institution claim role"
  CLAIM_DECISION }o..o| MIGRATION_FEE_CAP : "FUTURE: relocation fee cap"
  POLICY_TERM }o..o| TAX_RATE : "FUTURE: GST"
  PERSON ||..o{ CONSENT_RECORD : "FUTURE: child-data consent"
  USER_ACCOUNT ||..o{ NOTIFICATION_LOG : "FUTURE"
  USER_ACCOUNT ||..o{ ADM_ADMIN_PORTAL_TABLES : "FUTURE: adm_ prefix"
```

Dotted lines are **not built yet**. Each attaches to an existing table by a **new** table or a **new nullable column**, never by changing a key that already exists.
