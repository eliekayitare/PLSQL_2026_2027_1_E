# Commit 10 — Analytical Views & Reporting

Date: December 9, 2026  
Project: Autism Care and Development Support Monitoring System  

## 1. Objective
Create database views to encapsulate complex reporting queries. These views will directly answer the questions posed in the approved proposal and feed the application dashboards.

## 2. Work Completed
- Created `vw_child_activity_history`: Joins children, activities, goals, and users to show a full timeline of what was done, when, and by whom.
- Created `vw_activity_completion_summary`: Groups activities by month and status to track completion trends over time.
- Created `vw_caregiver_participation`: Counts how many activities and observations each caregiver has logged.
- Created `vw_nsch_autism_summary`: Aggregates the staging dataset to show population-level autism indicators by age and gender.

## 3. Files Added
- `db/migration/V7__reporting_views.sql`
- `docs/commit-reports/commit-10-reporting-views.md`

## 4. Verification
- Tested `vw_child_activity_history` after inserting a dummy activity record to ensure the `JOIN` logic correctly displayed the user email and activity name.
- Confirmed `vw_nsch_autism_summary` correctly groups the staging data without throwing errors.
- Verified that all views can be queried with standard `SELECT * FROM view_name` syntax.

## 5. Project Impact
These views abstract away complex SQL from the frontend. When the Java/React application is built, the developers simply call `SELECT * FROM vw_child_activity_history` instead of writing complex joins in the application code.

## 6. Next Step
Commit 11: Backend API (Java Spring Boot). Begin setting up the application layer to securely connect to PostgreSQL and expose these views via REST endpoints.