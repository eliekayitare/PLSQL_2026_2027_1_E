# INSY 8311: Database Development with PL/SQL
## Assignment 2: PL/SQL Fundamentals — Technical Documentation & Verification Guide

**Student:** MUGABE Alexis
**Student ID:** 20251SEN154

---

## Student Information

- **Student Name:** MUGABE Alexis
- **Student ID:** 20251SEN154
- **Course Code & Title:** INSY 8311 – Database Development with PL/SQL
- **Institution:** Adventist University of Central Africa (AUCA)
- **Faculity:** Information Technology
**Department:** Software Engineering
- **Assignment:** Assignment 2 – PL/SQL Fundamentals
- **Git Branch:** `20251SEN154_Alexis_Mugabe_Assignment2`
- **Deliverables Directory:** `Assignment2/`

---

## 1. Project Overview & Environment Setup

This project demonstrates practical Oracle PL/SQL programming: variables, `%TYPE`,
`%ROWTYPE`, `SELECT INTO`, conditional logic, `CASE` expressions, the three loop types,
explicit cursors, aggregate calculations, and combined procedural processing. It builds
on the relational SQL from Assignment 1 and applies it inside procedural PL/SQL blocks
against the same academic institutional schema.

### Target Architecture & Prerequisites

- **Database Engine:** Oracle Database 21c Express Edition (XE)
- **Container Architecture:** Multitenant Container Database (`CDB$ROOT`) hosting the Pluggable Database (`XEPDB1`)
- **Client Interface:** Oracle SQL Developer / SQL\*Plus
- **Operating Schema:** `lecturer`
- **Required Output Channel:** `DBMS_OUTPUT`

### Enable PL/SQL Output

Before executing any PL/SQL block in this script, run:

```sql
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;
```

`SERVEROUTPUT` must be enabled every session, or `DBMS_OUTPUT.PUT_LINE` calls in
Sections B–F will produce no visible output.

---

## 2. Database Schema Used

| Table | Contents |
|---|---|
| **STUDENTS** | Student identification, contact information, date of birth, enrollment date, GPA, academic status |
| **COURSES** | Course ID, course name, course code, credits, instructor, department, max_students, semester |
| **ENROLLMENTS** | Student–course registration records, enrollment date, grade, score, status. References `students.student_id` and `courses.course_id` |
| **EMPLOYEES** | Employee identity, contact information, hire date, job title, salary, commission percentage, department, and a self-referencing `manager_id` for the reporting hierarchy |
| **DEPARTMENTS** | Department ID, department name, manager ID, location, departmental budget |

---

## 3. Assignment Tasks

### Section A — SQL Recap

**Task A1(a): Department Summary**
- **Objective:** One summary row per department — name, location, employee count,
  total salary bill, average salary, and number of courses offered.
- **Technique:** `LEFT JOIN` to `EMPLOYEES`, `GROUP BY`, aggregate functions, `NVL`,
  and a correlated subquery for the course count.
- **Ordering:** Descending by total salary bill.

**Task A1(b): Departments Over Budget**
- **Objective:** Departments whose employee salary bill exceeds their budget.
- **Technique:** `LEFT JOIN`, `SUM`, `NVL`, `GROUP BY`, `HAVING`.
- **Output:** Department, budget, total salary bill, amount over budget.

> **SQL Insight:** Joining `EMPLOYEES` and `COURSES` to `DEPARTMENTS` in a single query
> multiplies rows across two independent one-to-many relationships — e.g. 5 employees
> × 4 courses produces 20 joined combinations, corrupting both counts. A1(a) avoids this
> by calculating the course count independently through a correlated subquery.

---

### Section B — Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

**Task B1: Variable Demonstration**
Declares `VARCHAR2`, `NUMBER`, `DATE`, and `BOOLEAN` variables, initializes them, and
prints all four. Since `DBMS_OUTPUT.PUT_LINE` cannot accept a `BOOLEAN` directly, the
value is converted to `'TRUE'`/`'FALSE'` text before printing.

**Task B2: SELECT INTO and %TYPE**
- **Target:** `course_id = 110` (Machine Learning)
- **Technique:** `SELECT INTO` with variables declared via `%TYPE` against the
  `COURSES` columns.
- **Business rule:** Prints `Limited seats available!` when `max_students <= 25`.

**Task B3: %ROWTYPE**
- **Target:** `employee_id = 22`
- **Technique:** `employees%ROWTYPE`.
- **Output:** Full name, department, salary, hire year, and complete years of service
  via `MONTHS_BETWEEN`.

---

### Section C — IF / ELSIF / ELSE

**Task C1: Employee Commission Checker**
Classifies `employee_id = 1` by commission status and salary using `IF/ELSIF/ELSE`
and `NVL`. Prints total potential earnings: `salary + salary * NVL(commission_pct, 0)`.

**Task C2: Course Availability**
Counts enrollments for `course_id = 103` and classifies availability as *Open*,
*Filling up*, *Almost full*, or *FULL* based on thresholds of `max_students`.

**Task C3: Student Age and Enrollment Cohort**
For `student_id = 1020` (Tom Clark), computes age via
`TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12)` and classifies as *Minor*,
*Traditional student age*, or *Mature student*. Separately flags whether the
enrollment year is 2023.

---

### Section D — CASE Statements and Expressions

**Task D1: Grade Conversion**
For `enrollment_id = 5`, converts score to a letter grade (`A`/`B`/`C`/`D`/`F`/`Not yet
graded`) using a searched `CASE`, then compares the computed grade against the stored
grade.

**Task D2: Department Building Code and Budget Status**

| Department | Building Code |
|---|---|
| Computer Science | BLD-CS \| ICT Wing |
| Mathematics | BLD-MT \| Science Wing |
| Business | BLD-BS \| Commerce Wing |
| Engineering | BLD-EN \| Technical Wing |
| Psychology | BLD-PS \| Humanities Wing |
| Any other | BLD-GN \| General Wing |

Budget status: **> 600,000** → Well Funded · **400,000–600,000** → Adequately Funded ·
**< 400,000** → Underfunded.

**Task D3: Employee Job Rank**
For `employee_id = 14` (Nina), a searched `CASE` on `job_title` assigns a rank (Senior
Academic / Mid Academic / Junior Academic / Technical Staff / Administrative Staff /
General Staff). Promotion is flagged eligible when rank ≤ 2 and salary < 100,000.

---

### Section E — Loops

**Task E1: Tuition Calculator (basic LOOP)**
Starting at `course_id = 101`, accumulates credits and tuition (RWF 150,000/credit)
until accumulated credits reach 15, printing a running total each iteration, then the
final total and average cost per credit.

**Task E2: Computer Science Salary Report (WHILE loop + explicit cursor)**
Processes every Computer Science employee via an explicit cursor and `WHILE` loop,
computing total employees, total salary bill, average salary, high earners (>75,000),
low earners (<65,000), and the highest-paid employee. **Must agree with A1(a)'s
Computer Science row.**

**Task E3: Academic Performance Table (numeric FOR loop)**
Loops over `student_id` 1001–1010, fetching name, GPA, and enrollment count; classifies
performance (Summa/Magna/Cum Laude/Satisfactory/Probation by GPA) and course load
(Under-enrolled/Normal Load/Full Load by enrollment count), with per-category counts.

---

### Section F — Combined Challenge

**Task F1: Employee Profile and Raise Analysis**
For `employee_id = 5` (Tom Engineer), combines `%ROWTYPE`, `IF/ELSIF/ELSE`, `CASE`,
and a `FOR` loop to produce:
- Years of service and status (Probationary <2yr / Confirmed 2–5yr / Senior Staff >5yr)
- Pay grade 1–5 by salary band
- Raise recommendation (service > 3yr and salary < 85,000 → +10% proposed salary)
- Department colleague count, department's highest salary, and count of colleagues
  earning more than Tom
- A formatted profile report

---

### Section G — Plain SQL Verification

**Task G1: Computer Science Salary Report (plain SQL)**
Independently recomputes the same figures as E2 using conditional aggregation and a
subquery for the highest-paid employee. **Must agree with E2's PL/SQL result** —
this is the cross-check for the procedural approach.

---

## 4. Main PL/SQL Concepts Demonstrated

Variables and initialization · `%TYPE` · `%ROWTYPE` · `SELECT INTO` · `DBMS_OUTPUT` ·
`IF`/`ELSIF`/`ELSE` · simple `CASE` · searched `CASE` · basic `LOOP` · `WHILE` loop ·
numeric `FOR` loop · explicit cursors · aggregate functions · conditional aggregation ·
`NVL` · date arithmetic · string/number formatting · procedural database processing.

---

## 5. Verification Strategy

Recommended process for confirming each task before submission:

1. Confirm the referenced tables and records exist in your schema instance.
2. Run `SET SERVEROUTPUT ON SIZE UNLIMITED;` at the start of the session.
3. Execute each anonymous block and inspect the printed output for `ORA-` errors.
4. Compare calculated values against the underlying table data where practical.
5. Cross-check **E2 against G1** (PL/SQL vs. plain SQL for the same report).
6. Cross-check the **Computer Science figures in E2 against A1(a)**.
7. Capture the actual execution output as screenshots for the PDF report.

### Recommended Execution Order
A1(a) → A1(b) → B1 → B2 → B3 → C1 → C2 → C3 → D1 → D2 → D3 → E1 → E2 → E3 → F1 → G1

---

## 6. Git Workflow & Academic Submission

```bash
# Create and switch to the dedicated assignment branch
git checkout -b 20251SEN154_Alexis_Mugabe_Assignment2

# Create the assignment directory
mkdir -p Assignment2
cd Assignment2

# Stage and commit incrementally
git add 20251SEN154_Alexis_Mugabe_Assignment2.sql
git commit -m "feat: implement PL/SQL solutions for Assignment 2 Sections A-G"

git add README.md 20251SEN154_Alexis_Mugabe_Assignment2.pdf
git commit -m "docs: add Assignment 2 documentation and report"

# Push the branch
git push origin 20251SEN154_Alexis_Mugabe_Assignment2
```

**Deliverables directory structure:**
```
Assignment2/
├── 20251SEN154_Alexis_Mugabe_Assignment2.sql
├── 20251SEN154_Alexis_Mugabe_Assignment2.pdf
└── README.md
```

**Academic integrity checklist:**
- [ ] No commits or pushes made to `main`
- [ ] No pull request opened into `main`
- [ ] Work done exclusively on the student branch
- [ ] File and branch names follow the prescribed naming convention
- [ ] Screenshots in the PDF report are from your own Oracle environment

---

## 7. General Troubleshooting Guidance

Common issues when running PL/SQL blocks of this kind, and how to approach them:

| Symptom | Likely Cause | Fix |
|---|---|---|
| No output after running a block | `SERVEROUTPUT` not enabled | Run `SET SERVEROUTPUT ON SIZE UNLIMITED;` first |
| `ORA-01403: no data found` | A hardcoded ID doesn't exist in your instance | Confirm your schema matches the install guide's reference data |
| `ORA-01422: exact fetch returns more than requested number of rows` | `SELECT INTO` matched more than one row | Check the `WHERE` clause is selective enough for a single row |
| Output columns misaligned | `LINESIZE` not set | Run `SET LINESIZE 200;` before report-style blocks (E1–E3, F1) |
| E2 totals don't match A1(a) or G1 | Ran against different data states, or a mismatched filter | Re-run A1(a), E2, and G1 in the same session and compare |

General debugging approach: isolate and run one block at a time, read the full Oracle
error code and message, verify the referenced table/column names and source data with
a plain `SELECT`, correct the block, and re-run.

---

## 8. Possible Future Enhancements (General)

Technical directions this kind of script could be extended in, independent of any
specific issue encountered:
- Exception handling for `NO_DATA_FOUND` and `TOO_MANY_ROWS`
- Explicit `NULL`-value handling in calculations
- Reusable stored procedures/functions instead of repeated anonymous blocks
- Parameterized PL/SQL routines
- Additional automated verification queries

---

## 9. Your Approach, Lessons Learned and Challenges

### Approach

I approached the assignment by solving each task step by step. I first identified the required inputs, then created the formulas needed to calculate the outputs. For the fuel-cost task, I used double values because distance, consumption, and fuel prices can contain decimal values. For the airtime and storage tasks, I used integer division and the remainder operator (%) to calculate equal shares, file counts, and remaining values. I also added input validation to prevent invalid values from being processed.

### Lessons Learned

I learned how important it is to choose the correct data type depending on the problem. I also understood better how division (/) and the remainder operator (%) work in C. The assignment helped me understand how formulas can be translated into C statements and how conditional statements can be used to handle special cases such as overtime and the number of fuel tanks required.

### Challenges

One challenge I faced was understanding why some calculations required division by 100. For example, fuel consumption is given in liters per 100 km, so I had to divide the distance and consumption calculation by 100. I also had to understand how to calculate the number of full tanks using ceiling logic without using the math.h library. I solved this by first using integer conversion and then checking whether there was any remaining fuel amount.

### Improvements

With more time, I would test the programs with more different inputs, including decimal values, zero values, very large values, and invalid inputs. I would also improve the programs by making the input validation more detailed and organizing repeated calculations into separate functions.

---

## 10. Deliverables

| File | Description |
|---|---|
| `20251SEN154_Alexis_Mugabe_Assignment2.sql` | SQL and PL/SQL solutions for Sections A–G, each block preceded by a task header comment |
| `20251SEN154_Alexis_Mugabe_Assignment2.pdf` | Full report: code, explanations, approach notes, execution screenshots, and reflection |
| `README.md` | This file — technical documentation, environment setup, task explanations, verification guidance, and Git workflow |

---

*This README follows the technical-documentation structure used for Assignment 1,
adapted for the PL/SQL-focused tasks of Assignment 2.*


## DEVELOPED AND CONCEPTURIZED BY MUGABE Alexis 20251SEN154.