# Assignment 1 - SQL Mastery

**Name:** Djamaladine Salim
**ID:** 25962
**Branch:** 25962_djamaladine_salim_assignment1

## About

Plain SQL on the class database (students, courses, enrollments,
employees, departments). 22 tasks, A1 to F1. No cursors or loops.

## Setup

Oracle Database XE, database XEPDB1, connected as lecturer. I used SQL
Developer as the client. The tables were already loaded (50 students,
15 courses, 75 enrollments, 40 employees, 6 departments), so I could
run the queries straight away.

## Files

- `25962_djamaladine_salim_assignment1.sql` - my SQL answers, commented
- `readme.md` - this file
- `25962_djamaladine_salim_assignment1.pdf` - report with screenshots

## How to run

Open the `.sql` file in SQL Developer as lecturer on XEPDB1 and run it top
to bottom. Sections A to D only read data. Section E changes the tables,
so run it last (E2 and E3 need a COMMIT to save).

## What I noticed

- C4 and D4 give no rows. At first I thought something was wrong, but it
  is correct - every student has an enrollment and every course has one
  too, so there is nothing to return.
- The English department has no employees, so its average salary is empty
  in B1 and its count is 0 in C5. An empty value is not the same as 0.
- Courses match departments by name, not by an id, so C2 needs a LEFT
  JOIN to keep every course even if the name does not match.
- In F1 there are ties (two students with the same GPA in the same
  group), so I used RANK(). It gives them the same rank and skips the
  next number.

## Problems I had

The biggest one was in C3 and C5. I used NVL to show 'No Manager' for
people with no manager, but the result came out blank instead. I found
out that in Oracle, joining NULL with a space gives a space and not NULL,
so NVL never worked. I changed it to NVL2 and checked the manager's id
instead, and then 'No Manager' showed correctly. The rest of the queries
ran fine after I tested each one and checked the row counts.

## Git

I worked only on my branch `25962_djamaladine_salim_assignment1` from the
class repo, committed section by section, and pushed the branch. I did not
push to main and did not open a pull request.