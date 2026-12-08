# Entity-Relationship Diagram (ERD)

The database is built using PostgreSQL. Below is the visual representation of the database schema.

```mermaid
erDiagram
    APP_USER ||--o{ USER_ROLE : has
    ROLE ||--o{ USER_ROLE : assigned_to
    ROLE ||--o{ ROLE_PERMISSION : has
    PERMISSION ||--o{ ROLE_PERMISSION : assigned_to

    APP_USER ||--o{ GUARDIAN_CHILD : guardians
    CHILD ||--o{ GUARDIAN_CHILD : is_guarded_by

    APP_USER ||--o{ CAREGIVER_ASSIGNMENT : caregiver
    CHILD ||--o{ CAREGIVER_ASSIGNMENT : assigned_to

    CHILD ||--o{ SUPPORT_GOAL : has
    CHILD ||--o{ ACTIVITY_RECORD : has
    CHILD ||--o{ OBSERVATION : has

    SUPPORT_GOAL ||--o{ ACTIVITY_RECORD : linked_to
    SUPPORT_GOAL ||--o{ OBSERVATION : linked_to

    ACTIVITY_CATALOGUE ||--o{ ACTIVITY_RECORD : describes
    APP_USER ||--o{ ACTIVITY_RECORD : records
    APP_USER ||--o{ OBSERVATION : records

    APP_USER ||--o{ AUDIT_EVENT : performs