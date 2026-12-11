# Autism Care and Development Support Monitoring System

## Project Overview
The Autism Care and Development Support Monitoring System is a secure, structured database project designed to help parents, guardians, and authorized caregivers organize and monitor support activities for autistic children. 

The system provides a structured way to maintain child profiles, individual support goals, completed activities, and observations. It also generates reports that help caregivers review recorded activities and monitor changes over time.

**Database:** PostgreSQL 17  
**Language:** PL/pgSQL  

## Problem Statement
Parents and caregivers may face challenges organizing daily support activities, keeping records of a child's individual goals, monitoring changes over time, and sharing information between home and care centers. The proposed system addresses these challenges by providing a centralized and controlled environment for recording and reviewing support information.

## Architecture
- **Database:** PostgreSQL with strict constraints, PL/pgSQL business rules, and automated audit triggers.
- **Security:** Database-level access control (Caregivers can only access assigned children).
- **Data Pipeline:** Staging tables for large-scale NSCH dataset import (51,375 rows) with rejected-row quarantine.

## Public Dataset

Rwanda Demographic and Health Survey (RDHS) 2019–2020 — Persons
Records (RWPR81FL)**

- Source: National Institute of Statistics of Rwanda
- Records: 55,920
- Variables: 581
- Dataset purpose: General household and population context analysis.

The dataset is not autism-specific and will not be used to identify
autistic children or make clinical conclusions.

Dataset source:
https://microdatabk.statistics.gov.rw/catalog/98/data-dictionary/F8


## User Roles
1. **Parent/Guardian:** Registers a child, views goals, records home activities, and reviews reports.
2. **Caregiver/Support Worker:** Views assigned children, records completed activities, and adds observations.
3. **System Administrator:** Manages accounts, permissions, activity records, and generates overall reports.

## Project Structure
- `db/migration/`: Sequential database scripts (V1 to V8) for tables, functions, triggers, and views.
- `db/scripts/`: Seed data for development and demonstration.
- `docs/`: Complete project documentation, ERD, data dictionary, and commit reports.

## How to Run
1. Create a PostgreSQL database named `autism_care_db`.
2. Run the migration scripts in `db/migration/` in numerical order (V1 through V8).
3. Run `db/scripts/seed_data.sql` to populate the database with demo data.

## Academic Context
Developed for the Database Development with PL/SQL course (2026-2027). 