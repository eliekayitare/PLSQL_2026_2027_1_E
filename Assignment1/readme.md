# Assignment 1: SQL Mastery

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** Nicolas Kavumbagu
**Student ID:** 28289
**Branch:** `28289_nicolas_kavumbagu_assignment1`

## Overview

This assignment demonstrates core SQL skills — filtering, sorting, aggregation,
joins, subqueries, and data definition/manipulation — against the schema built
in the install/config guide (`STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`,
`DEPARTMENTS`) inside the `XEPDB1` pluggable database, connected as the
`lecturer` user.

## Contents of this folder

| File | Description |
|---|---|
| `28289_nicolas_kavumbagu_assignment1.sql` | All 25 queries (Sections A–F), each preceded by a comment explaining its purpose. |
| `readme.md` | This file. |
| `28289_nicolas_kavumbagu_assignment1.pdf` | Report explaining the approach and reasoning behind every query. |

## How to run

1. Open Oracle SQL Developer and connect to `XEPDB1` as the `lecturer` user.
2. Open `28289_nicolas_kavumbagu_assignment1.sql` in a SQL Worksheet.
3. Run statements individually (F9) or the full script (F5) from top to bottom.
   Section E contains an `ALTER TABLE`, an `UPDATE`, and a `DELETE` — review
   `E3a` (the confirmation `SELECT`) before running `E3b` (the `DELETE`).

## Approach notes

- Every task was solved with set-based SQL only — no PL/SQL loops or cursors,
  per the assignment's ground rules.
- Tasks that specified a technique (join vs. subquery vs. correlated subquery)
  use exactly that technique.
- No values are hardcoded where they could be derived (e.g. D1 looks up the
  `course_id` for `CS202` via a subquery rather than hardcoding it).
- All queries were tested and confirmed working against my own XEPDB1 instance.

## Academic Integrity

All SQL in this submission is my own work, written and tested against my own
database instance.
