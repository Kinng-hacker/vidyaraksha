# Relationship Register

Generated from `db/tools/fk_map.sql` after each applied milestone, then expanded with purpose and change-risk assessments.

| Child column(s) | Parent | Cardinality | Purpose | Change risk |
|---|---|---|---|---|
| `city.state_id` | `state(state_id)` | 1:N | Locates each city within one state; later institution service-area validation depends on it. | Low |
| `class_level.stage_code` | `education_stage(stage_code)` | 1:N | Places each class in one education stage and supports future composite class/stage foreign keys. | Medium |
| `person.city_id` | `city(city_id)` | 1:N optional | Records a person's city where supplied. | Low |
| `person_identity.person_id` | `person(person_id)` | 1:N | Associates a person's encrypted identity records with their person record. | Low |
| `student.person_id` | `person(person_id)` | 1:0..1 | Makes a person a student at most once. | Low |
| `student.family_id` | `family(family_id)` | 1:N | Groups students into a family for later insured-child-cap enforcement. | High |
| `student_guardian.student_id` | `student(student_id)` | 1:N | Associates guardians with a student and supports one current HOF rule. | Medium |
| `student_guardian.person_id` | `person(person_id)` | 1:N | Identifies the person acting as a student's guardian. | Medium |
| `institution.city_id` | `city(city_id)` | 1:N | Locates each institution in a city; service-area validation uses the city's state. | Low |
| `institution.parent_institution_id` | `institution(institution_id)` | 1:N optional | Represents a branch's parent institution. | Medium |
| `institution_agreement.institution_id` | `institution(institution_id)` | 1:N | Associates agreements with an institution; active periods cannot overlap. | Low |
| `student_admission.student_id` | `student(student_id)` | 1:N | Records a student's admission history. | Medium |
| `student_admission.institution_id` | `institution(institution_id)` | 1:N | Identifies the admitting institution and scopes admission-number uniqueness. | Medium |
| `student_academic_year(admission_id, student_id)` | `student_admission(admission_id, student_id)` | Composite | Ensures an enrolment row belongs to the same student as its admission. | High |
| `student_academic_year.academic_year_id` | `academic_year(academic_year_id)` | 1:N | Places enrolment in an academic year. | Low |
| `student_academic_year(class_code, stage_code)` | `class_level(class_code, stage_code)` | Composite | Enforces that each enrolled class belongs to the stated education stage. | High |
| `fee_cycle.institution_id` | `institution(institution_id)` | 1:N | Associates a fee schedule with an institution. | Medium |
| `fee_cycle.academic_year_id` | `academic_year(academic_year_id)` | 1:N | Associates a fee schedule with an academic year. | Low |
| `fee_cycle.class_code` | `class_level(class_code)` | 1:N | Associates a fee schedule with a class. | Low |
| `fee_record.student_academic_year_id` | `student_academic_year(student_academic_year_id)` | 1:N | Identifies the student's enrolment for a billed fee. | High |
| `fee_record.fee_cycle_id` | `fee_cycle(fee_cycle_id)` | 1:N | Identifies the scheduled fee cycle; trigger matches its institution/year/class to enrolment. | High |
