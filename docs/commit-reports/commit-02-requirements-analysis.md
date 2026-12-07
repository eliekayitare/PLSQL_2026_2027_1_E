
# Commit 02 — Requirements Analysis

Date: December 8, 2026  
Project: Autism Care and Development Support Monitoring System  
Database: PostgreSQL  
Database Programming Language: PL/pgSQL

## 1. Objective

Translate the approved project proposal into documented functional
requirements, user stories and an initial role-permission matrix.

## 2. Work Completed

- Documented the system's functional requirements.
- Defined user stories for Parent/Guardian users.
- Defined user stories for Caregiver/Support Worker users.
- Defined user stories for Administrator/Coordinator users.
- Created an initial role-permission matrix.
- Documented access-control principles.
- Defined PostgreSQL as the selected relational database platform.
- Identified PL/pgSQL as the database programming language.
- Documented the intended use of PostgreSQL constraints,
  functions, procedures and triggers.
- Distinguished individual child support records from public
  population-level dataset analysis.

## 3. Files Added

- docs/requirements/functional-requirements.md
- docs/requirements/user-stories.md
- docs/requirements/role-permission-matrix.md
- docs/commit-reports/commit-02-requirements-analysis.md

## 4. Verification

- Checked that the requirements reflect the approved proposal.
- Checked that the three intended user roles are represented.
- Checked that the main business rules are reflected in the
  requirements and access-control principles.
- Checked that reporting requirements correspond to the questions
  identified in the approved proposal.
- Checked that database implementation references PostgreSQL
  and PL/pgSQL rather than Oracle PL/SQL.

## 5. Project Impact

The project now has a clearer description of what the system must do,
which users will perform its operations and which database platform
will support implementation.

These documents will guide PostgreSQL database design, PL/pgSQL
implementation, testing and future application integration.

## 6. Limitations

The requirements and permission matrix are initial specifications.
Detailed validation rules and exact permissions will be refined during
system and database design.

No database tables, PL/pgSQL programs or application functionality
have been implemented in this commit.

## 7. Next Step

Commit 03: Dataset documentation, source verification, data inventory
and data quality planning.
