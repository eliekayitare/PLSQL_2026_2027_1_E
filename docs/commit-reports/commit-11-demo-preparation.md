# Commit 11 — Demo Preparation and Seed Data

Date: December 11, 2026  
Project: Autism Care and Development Support Monitoring System  

## 1. Objective
Create a reliable seed data script to populate the database for the live demonstration. This allows us to test the application workflows, views, and business rules without manually typing data.

## 2. Work Completed
- Created `seed_data.sql` containing the full lifecycle of a patient (User creation, Child registration, Caregiver assignment, Goal setting, Activity logging, and Observation).
- Included intentionally inactive users and unassigned relationships to test the access control functions during the demo.
- Documented the exact UUIDs of the dummy data so they can be referenced easily during the presentation.

## 3. Files Added
- `db/scripts/seed_data.sql`
- `docs/commit-reports/commit-11-demo-preparation.md`

## 4. Verification
- Ran the script on a clean database.
- Verified that `vw_child_activity_history` correctly shows the seeded activity.
- Confirmed that the audit table has captured all the inserts from the seed script.

## 5. Next Step
Update the main `README.md` to reflect the completed project and prepare the final commit (Commit 12) for the final project submission.