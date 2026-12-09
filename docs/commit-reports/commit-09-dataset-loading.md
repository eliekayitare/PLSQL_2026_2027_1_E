# Commit 09 — Dataset Staging and Loading

Date: December 9, 2026  
Project: Autism Care and Development Support Monitoring System  

## 1. Objective
Implement a robust ETL (Extract, Transform, Load) process to safely import the 2024 NSCH dataset. Bad rows must be quarantined, not deleted, as per the lecturer's requirements.

## 2. Work Completed
- Created `stg_nsch_2024` to hold raw imported CSV data.
- Created `etl_rejected_row` to hold rows that fail validation, storing the exact reason.
- Created `sp_load_nsch_dataset` PL/pgSQL procedure. It reads the staging data, validates the age column, and either flags it as `VALID` or moves it to `REJECTED`.
- The procedure outputs a summary report using `RAISE NOTICE`.

## 3. Files Added
- `db/migration/V5__staging_tables.sql`
- `db/migration/V6__load_dataset.sql`
- `docs/commit-reports/commit-09-dataset-loading.md`

## 4. Verification
- Tested the procedure by inserting valid and invalid data into `stg_nsch_2024`.
- Ran `CALL sp_load_nsch_dataset(...)`.
- Verified the output showed the correct counts.
- Verified invalid rows were inserted into `etl_rejected_row` with the reason.

## 5. Project Impact
The system can now handle messy real-world data. If a bad row appears, the system doesn't crash; it isolates it and explains why it was rejected.

## 6. Next Step
Commit 10: Analytical Views. Create database views that answer the questions from the approved proposal.