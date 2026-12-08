# Commit 05 — PostgreSQL Schema Implementation (DDL)

Date: December 8, 2026  
Project: Autism Care and Development Support Monitoring System  

## 1. Objective
Translate the logical ERD design into physical PostgreSQL Data Definition Language (DDL) scripts, implementing strict constraints to enforce data integrity at the database level.

## 2. Work Completed
- Created the `db/migration/` directory structure for version-controlled database migrations.
- Wrote `V1__initial_schema.sql` containing all `CREATE TABLE` statements.
- Implemented UUID primary keys using `gen_random_uuid()` for security and scalability.
- Named all constraints explicitly (`pk_`, `fk_`, `ck_`, `uq_`) as per best practices and lecturer requirements.
- Implemented `CHECK` constraints (e.g., preventing future dates for activities, validating role names, ensuring email format).
- Designed the `audit_event` table using PostgreSQL `JSONB` columns to track old and new data states.

## 3. Files Added
- `db/migration/V1__initial_schema.sql`
- `docs/commit-reports/commit-05-schema-implementation.md`

## 4. Verification
- The schema contains exactly 10 tables (excluding Flyway metadata).
- Every table has a defined Primary Key.
- All relationships (Foreign Keys) match the ERD created in Commit 04.
- Check constraints (`ck_`) are in place to reject invalid data before it enters the system.

## 5. Project Impact
The database design now physically exists as code. This script can be run on any clean PostgreSQL instance to instantly recreate the entire database structure.

## 6. Next Step
Commit 06: PL/pgSQL Access Control. Implement database-level role checking to ensure caregivers can only access assigned children.