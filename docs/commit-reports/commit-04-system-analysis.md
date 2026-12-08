# Commit 04 — System Analysis and Database Design

Date: December 8, 2026  
Project: Autism Care and Development Support Monitoring System  

## 1. Objective
Translate the approved project requirements into a logical database design, creating the Entity-Relationship Diagram (ERD) and the initial Data Dictionary.

## 2. Work Completed
- Designed the logical database schema containing 10 core tables.
- Created the ER Diagram mapping Primary Keys (PK) and Foreign Keys (FK).
- Defined the Data Dictionary mapping out constraints (Unique, Not Null, Check).
- Explicitly designed the `audit_event` table to capture application users (not just database users).

## 3. Files Added
- `docs/design/erd.md`
- `docs/design/data-dictionary.md`
- `docs/commit-reports/commit-04-system-analysis.md`

## 4. Verification
- The schema satisfies the business rule that a caregiver must be assigned to a child (`caregiver_assignment`).
- The schema satisfies the audit requirement by linking `audit_event` to `app_user`.
- The ERD is drawn using Mermaid syntax for version control and easy viewing on GitHub.

## 5. Project Impact
This design forms the blueprint for the PostgreSQL implementation in Commit 05. The tables are normalized and ready for PL/pgSQL constraints and triggers.

## 6. Next Step
Commit 05: PostgreSQL Schema Implementation (DDL). We will write the `CREATE TABLE` scripts with named constraints.