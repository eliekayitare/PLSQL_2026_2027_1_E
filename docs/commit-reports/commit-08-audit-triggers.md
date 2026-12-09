# Commit 08 — Audit Triggers & Automation

Date: December 9, 2026  
Project: Autism Care and Development Support Monitoring System  

## 1. Objective
Implement automatic database actions using PostgreSQL Triggers to ensure audit history is maintained transparently and to block unauthorized assignments automatically.

## 2. Work Completed
- Created `trg_fn_audit_log()` function using `JSONB` to capture the exact state of a row before (`OLD`) and after (`NEW`) a change.
- Attached audit triggers to the `child`, `activity_record`, `support_goal`, and `app_user` tables.
- Built the audit trail to capture the **Application User ID** using PostgreSQL's `current_setting('app.current_user_id')`.
- Created `trg_fn_check_caregiver_status()` to automatically block the insertion of an inactive caregiver into the `caregiver_assignment` table.

## 3. Files Added
- `db/migration/V4__audit_triggers.sql`
- `docs/commit-reports/commit-08-audit-triggers.md`

## 4. Verification
- Tested by updating a child's name. The `audit_event` table automatically logged the `UPDATE`, the `child_id`, and the `old_data` vs `new_data`.
- Tested inserting an inactive caregiver. The trigger intercepted the insert and threw a custom exception.
- Confirmed that the application user ID can be passed to the database via session variables (via Spring Boot later).

## 5. Project Impact
The system now has a tamper-resistant history log. If a parent complains "Who changed my child's goal?", the Administrator can query the audit table and see exactly who did it, when, and what the previous value was.

## 6. Next Step
Commit 09: Dataset Staging and Loading. Prepare the tables and the `COPY` script to load the 2024 NSCH dataset, ensuring rejected rows are kept with a reason.