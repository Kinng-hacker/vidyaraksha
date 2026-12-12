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
