# Relationship Register

Generated from `db/tools/fk_map.sql` after each applied milestone, then expanded with purpose and change-risk assessments.

| Child column(s) | Parent | Cardinality | Purpose | Change risk |
|---|---|---|---|---|
| `city.state_id` | `state(state_id)` | 1:N | Locates each city within one state; later institution service-area validation depends on it. | Low |
| `class_level.stage_code` | `education_stage(stage_code)` | 1:N | Places each class in one education stage and supports future composite class/stage foreign keys. | Medium |
