# Commit 07 — PL/pgSQL Business Rules

Date: December 9, 2026  
Project: Autism Care and Development Support Monitoring System  

## 1. Objective
Implement core business rules using PostgreSQL stored procedures to prevent invalid data entry at the database level, ensuring no bad data enters the system.

## 2. Work Completed
- Created `sp_record_activity` stored procedure.
- Integrated access control: Calls `sec_check_user_active` and `sec_check_caregiver_assignment` before allowing an insert.
- Enforced Rule: Activity dates cannot be in the future.
- Enforced Rule: A goal can only be linked to an activity if that goal actually belongs to the child.
- Enforced Rule: Status must be one of the pre-defined valid values.
- Used `RAISE EXCEPTION` to send clear, human-readable error messages back to the application.

## 3. Files Added
- `db/migration/V3__business_rules.sql`
- `docs/commit-reports/commit-07-business-rules.md`

## 4. Verification
- Tested `sp_record_activity` with a future date (Threw custom error: "Activity date cannot be in the future").
- Tested with a caregiver not assigned to the child (Threw "Access Denied" error).
- Tested with valid data (Successfully inserted and returned "Activity recorded successfully").

## 5. Project Impact
The database now actively protects itself against bad data. The application layer (or a developer writing raw SQL) cannot bypass these rules. This fulfills the "Break the rules on purpose" demo requirement.

## 6. Next Step
Commit 08: Audit Triggers. Automatically log any changes made to the database into the `audit_event` table.