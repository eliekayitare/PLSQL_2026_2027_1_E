
```markdown
# Data Dictionary

This document defines the core tables and their primary constraints.

## 1. app_user
Stores authentication and profile data.
- `user_id` (PK, UUID): Unique identifier for the user.
- `email` (Unique, Not Null): Login identifier.
- `password_hash` (Not Null): Hashed password.
- `is_active` (Boolean): Used by PL/pgSQL to block inactive accounts.
- `created_at` (Timestamp): When the user was registered.

## 2. child
Stores the profile of the child.
- `child_id` (PK, UUID): Unique identifier.
- `first_name` (Not Null): Child's first name.
- `date_of_birth` (Date, Not Null): Used to calculate age.
- `unique_identifier` (Unique, Not Null): e.g., a school or medical ID.

## 3. caregiver_assignment
Determines which caregiver is allowed to access which child.
- `assignment_id` (PK, UUID)
- `caregiver_id` (FK -> app_user)
- `child_id` (FK -> child)
- `status` (Check: 'ACTIVE', 'INACTIVE'): Enforces that a caregiver must be actively assigned.

## 4. support_goal
Individual goals for the child.
- `goal_id` (PK, UUID)
- `child_id` (FK -> child)
- `description` (Not Null)
- `status` (Check: 'PLANNED', 'IN_PROGRESS', 'ACHIEVED')

## 5. activity_record
The actual log of a completed activity.
- `record_id` (PK, UUID)
- `child_id` (FK -> child)
- `activity_id` (FK -> activity_catalogue)
- `goal_id` (FK -> support_goal, Nullable)
- `recorded_by` (FK -> app_user)
- `activity_date` (Date, Not Null)
- `status` (Check: 'COMPLETED', 'MISSED', 'PARTIAL')

## 6. audit_event
Tracks history.
- `audit_id` (PK, UUID)
- `table_name` (Text)
- `action_type` (Check: 'INSERT', 'UPDATE', 'DELETE')
- `changed_by` (FK -> app_user): **This is crucial for the lecturer's requirements.**
- `change_timestamp` (Timestamp)
- `old_data` (JSONB): PostgreSQL's JSON column to store the previous state.
- `new_data` (JSONB): Stores the new state.