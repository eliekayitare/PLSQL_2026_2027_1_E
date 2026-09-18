# Assignment 1 - SQL Mastery

**Name:** Djamaladine Salim
**ID:** 25962
**Branch:** 25962_djamaladine_salim_assignment1

## What this is

This is my Assignment 1 for the PL/SQL course. It has 22 SQL tasks
from A1 to F1. I used only plain SQL (SELECT, JOIN, GROUP BY,
subqueries, and some ALTER/UPDATE/DELETE). No loops or cursors.

## My setup

I used Oracle SQL Developer and connected as lecturer on the XEPDB1
database. The tables were already there (students, courses,
enrollments, employees, departments), so I just ran my queries on them.

## Files in this folder

- `25962_djamaladine_salim_assignment1.sql` - my SQL answers, with a
  comment on top of each one
- `readme.md` - this file
- `25962_djamaladine_salim_assignment1.pdf` - my report with the
  screenshots of each result

## How to run it

Open the `.sql` file in SQL Developer (as lecturer on XEPDB1) and run
it from top to bottom. Sections A to D only read data. Section E
changes the tables, so I run it last.

## Things I noticed

- C4 and D4 give 0 rows. First I thought it was wrong, but it is
  correct - every student is enrolled and every course has students.
- The English department has no employees, so its salary is empty and
  its count is 0.
- Courses link to departments by name, so C2 needs a LEFT JOIN.
- F1 has students with the same GPA, so RANK() gives them the same rank.

## A problem I had

In C3 and C5 I wanted to show 'No Manager' for people with no manager,
but it came out blank. I learned that in Oracle, joining NULL with a
space gives a space, not NULL, so NVL did not work. I used NVL2 and
checked the manager id instead, and then it worked.

## Git

I worked only on my branch, committed step by step, and pushed the
branch. I did not push to main and did not open a pull request.