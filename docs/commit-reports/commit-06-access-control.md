# Commit 06 — PL/pgSQL Access Control

Date: December 8, 2026  
Project: Autism Care and Development Support Monitoring System  

## 1. Objective
Implement database-level security in PL/pgSQL to ensure unauthorized users or unassigned caregivers cannot interact with sensitive data, even if they bypass the application UI.

## 2. Work Completed
- Created `sec_check_user_active()`: Ensures the user account exists and is not deactivated before any action.
- Created `sec_check_caregiver_assignment()`: Verifies an active relationship between a caregiver and a child.
- Created `sec_check_user_role()`: Validates that the user holds the required role (e.g., 'PARENT', 'ADMIN') for restricted actions.
- Used PostgreSQL's `RAISE EXCEPTION` to throw custom error messages that can be caught by the application layer.

## 3. Files Added
- `db/migration/V2__access_control.sql`
- `docs/commit-reports/commit-06-access-control.md`

## 4. Verification
- Tested `sec_check_user_active` with an inactive user (throws exception).
- Tested `sec_check_caregiver_assignment` with an unassigned child (throws exception).
- Tested `sec_check_user_role` with a mismatched role (throws exception).
- Confirmed these functions can be called directly from SQL to enforce rules.

## 5. Project Impact
This fulfills the lecturer's requirement for database-level security. The application backend (Spring Boot) will call these functions before executing any critical transaction.

## 6. Next Step
Commit 07: Business Rule Enforcement. We will implement the core PL/pgSQL procedures that enforce rules like "No future activity dates" and "Child must exist before activity".