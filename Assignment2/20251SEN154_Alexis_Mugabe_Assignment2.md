
# Build Assignment 2 README in the same documentation style as the supplied Assignment 1 README,
# while using the Assignment 2 project details established in the conversation.
readme = """# INSY 8311: Database Development with PL/SQL

## Assignment 2: PL/SQL Fundamentals - Technical Documentation & Verification Guide

**Student:** MUGABE Alexis  
**Student ID:** 20251SEN154

---

## Student Information

- **Student Name:** MUGABE Alexis
- **Student ID:** 20251SEN154
- **Course Code & Title:** INSY 8311 - Database Development with PL/SQL
- **Institution:** Adventist University of Central Africa (AUCA)
- **Department:** Information Technology
- **Assignment:** Assignment 2 - PL/SQL Fundamentals
- **Git Branch:** `20251SEN154_Alexis_Mugabe_Assignment2`
- **Submission Date:** 04 October 2026
- **Deliverables Directory:** `Assignment2/`

---

## 1. Project Overview & Environment Setup

This project demonstrates practical Oracle PL/SQL programming using variables, `%TYPE`, `%ROWTYPE`, `SELECT INTO`, conditional logic, `CASE` expressions, loops, explicit cursors, aggregate calculations, and combined procedural processing.

The assignment builds on the relational SQL concepts used in Assignment 1 and applies them to procedural database programming against the academic institutional schema.

### Target Architecture & Prerequisites

- **Database Engine:** Oracle Database 21c Express Edition (XE)
- **Container Architecture:** Multitenant Container Database (`CDB$ROOT`) with Pluggable Database (`XEPDB1`)
- **Client Interface:** Oracle SQL Developer / SQL*Plus
- **Operating Schema:** `lecturer`
- **Required Output:** `DBMS_OUTPUT`

### Enable PL/SQL Output

Before executing the PL/SQL blocks:

```sql
SET SERVEROUTPUT ON

2. Database Schema Used

The Assignment 2 tasks use the following tables.

STUDENTS

Stores student identification, contact information, date of birth, enrollment date, GPA, and academic status.

COURSES

Stores course information including course ID, course name, course code, credits, instructor, department, maximum students, and semester.

ENROLLMENTS

Stores student-course registration records, enrollment dates, grades, scores, and status.

Relationships:

student_id references students.student_id
course_id references courses.course_id
EMPLOYEES

Stores employee identity, contact information, hire date, job title, salary, commission percentage, department, and manager relationship.

The manager_id column supports the employee hierarchy through a self-reference.

DEPARTMENTS

Stores department ID, department name, manager ID, location, and departmental budget.

3. Assignment Tasks & Verification
Section A: SQL Recap
Task A1(a): Department Summary
Objective: Produce one summary row per department.
Output: Department name, location, employee count, total salary bill, average salary, and number of courses.
Technique: LEFT JOIN, GROUP BY, aggregate functions, NVL, and a correlated subquery for course count.
Verification: Results are ordered by total salary bill in descending order.
Task A1(b): Departments Over Budget
Objective: Identify departments where the employee salary bill exceeds the department budget.
Technique: LEFT JOIN, SUM, NVL, GROUP BY, and HAVING.
Output: Department, budget, total salary bill, and amount over budget.
Verification: Only departments whose total salary bill is greater than their budget are returned.
Important SQL Insight

Joining two separate one-to-many relationships directly can multiply rows and produce incorrect aggregate totals. For example, five employees and four courses can create twenty joined combinations.

The solution avoids this problem by calculating the course count independently through a correlated subquery.

Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
Task B1: Variable Demonstration
Demonstrates VARCHAR2, NUMBER, DATE, and BOOLEAN.
Demonstrates variable initialization.
Uses conditional logic.
Uses DBMS_OUTPUT for formatted output.

Because Oracle PL/SQL Boolean values cannot be directly passed to DBMS_OUTPUT.PUT_LINE, the Boolean state is converted into display text.

Task B2: SELECT INTO and %TYPE
Target: Course ID 110 - Machine Learning.
Technique: SELECT INTO with variables based on table column types using %TYPE.
Output: Course name, instructor, credits, and maximum students.
Business Rule: Displays Limited seats available! when maximum students are less than or equal to 25.
Task B3: %ROWTYPE
Target: Employee ID 22.
Technique: employees%ROWTYPE.
Output: Full name, department, salary, hire year, and complete years of service.
Date Calculation: Uses MONTHS_BETWEEN to calculate completed service years.
Section C: IF / ELSIF / ELSE
Task C1: Employee Commission Checker
Target: Employee ID 1.
Purpose: Classify the employee according to salary and commission status.
Technique: IF / ELSIF / ELSE, NVL, and arithmetic calculation.
Total Potential Earnings:
salary + salary * NVL(commission_pct, 0)
Task C2: Course Availability
Target: Course ID 103.
Purpose: Count current enrollments and classify course availability.
Categories:
Open, plenty of seats available
Filling up, limited seats
Almost full, enroll soon
FULL, enrollment closed
Task C3: Student Age and Enrollment Cohort
Target: Student ID 1020, Tom Clark.
Technique: Date arithmetic and IF / ELSIF / ELSE.
Age Formula:
TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12)
Classification:
Minor
Traditional student age
Mature student

The task also checks whether the student's enrollment year is 2023.

Section D: CASE Statements and Expressions
Task D1: Grade Conversion
Target: Enrollment ID 5.
Technique: Searched CASE.
Purpose: Convert score into a standard grade category:
A
B
C
D
F
Not yet graded
Verification: The calculated grade is compared against the stored grade.
Task D2: Department Building Code and Budget Status

The department classification uses a simple CASE expression.

Department	Building Code
Computer Science	BLD-CS | ICT Wing
Mathematics	BLD-MT | Science Wing
Business	BLD-BS | Commerce Wing
Engineering	BLD-EN | Technical Wing
Psychology	BLD-PS | Humanities Wing
English	BLD-GN | General Wing

Budget classification:

Greater than 600,000 → Well Funded
400,000–600,000 → Adequately Funded
Less than 400,000 → Underfunded
Task D3: Employee Job Rank
Target: Employee ID 14, Nina.
Technique: Searched CASE.
Rank Categories:
Senior Academic
Mid Academic
Junior Academic
Technical Staff
Administrative Staff
General Staff

Promotion eligibility is recommended when the employee has rank <= 2 and salary is below 100000.

Section E: Loops
Task E1: Tuition Calculator
Technique: Basic PL/SQL LOOP.
Starting Course: 101.
Tuition Rate: RWF 150,000 per credit.
Termination Condition: Continue until accumulated credits reach at least 15.

The output displays running credits, running tuition, final tuition, and average cost per credit.

Task E2: Computer Science Salary Report
Technique: Explicit cursor with WHILE loop.
Department: Computer Science.
Calculations:
Total employees
Total salary bill
Average salary
Number of high earners above 75,000
Number of low earners below 65,000
Highest-paid employee

The result should agree with the corresponding salary figures from Section A.

Task E3: Academic Performance
Technique: Numeric FOR loop.
Student Range: IDs 1001 through 1010.
Data: Student name, GPA, and enrollment count.

Performance classification:

GPA	Classification
>= 3.9	Summa Cum Laude
3.7–3.89	Magna Cum Laude
3.5–3.69	Cum Laude
3.0–3.49	Satisfactory
< 3.0	Probation

Course-load classification:

Enrollment Count	Classification
0–1	Under-enrolled
2–3	Normal Load
4+	Full Load

The block also counts students in each performance category.

Section F: Combined Challenge
Task F1: Employee Profile and Raise Analysis
Target: Employee ID 5, Tom Engineer.
Technique: %ROWTYPE, conditional statements, CASE, and FOR loop.

The block performs:

Employee profile retrieval using %ROWTYPE.
Years-of-service calculation.
Service-status classification.
Salary pay-grade classification.
Raise eligibility analysis.
Proposed salary calculation.
Department colleague analysis.
Highest department salary calculation.
Count of colleagues earning more than Tom.
Structured employee profile output.

Service status:

Less than 2 years → Probationary
2–5 years → Confirmed
More than 5 years → Senior Staff

Pay grades:

Below 60,000 → Grade 1
60,000–69,999 → Grade 2
70,000–79,999 → Grade 3
80,000–89,999 → Grade 4
90,000+ → Grade 5

A raise is recommended when service exceeds 3 years and salary is below 85,000. The proposed increase is 10%.

Section G: Plain SQL Verification
Task G1: Computer Science Salary Report

This SQL query independently calculates the Computer Science salary statistics.

It returns:

Total employees
Total salary bill
Average salary
High earners
Low earners
Highest-paid employee
Highest-paid salary

The query uses conditional aggregation and a subquery to identify the highest-paid employee.

Cross-verification requirement: The G1 result should agree with the E2 PL/SQL salary report.

4. Main PL/SQL Concepts Demonstrated

This assignment demonstrates the following Oracle PL/SQL concepts:

Variables
Variable initialization
%TYPE
%ROWTYPE
SELECT INTO
DBMS_OUTPUT
IF / ELSIF / ELSE
Simple CASE
Searched CASE
Basic LOOP
WHILE loop
Numeric FOR loop
Explicit cursors
Aggregate functions
Conditional aggregation
NVL
Date calculations
String formatting
Procedural database processing
5. Verification Strategy

Each assignment task should be verified independently before final submission.

Required Verification
Confirm that the referenced tables exist.
Confirm that the required records exist.
Enable SERVEROUTPUT.
Execute each anonymous PL/SQL block.
Compare calculated values with the underlying database records.
Cross-check E2 against G1.
Cross-check the Computer Science figures against A1(a).
Capture actual execution output as screenshots.
Insert screenshots into the final report.
Recommended Execution Order
A1(a)
A1(b)
B1
B2
B3
C1
C2
C3
D1
D2
D3
E1
E2
E3
F1
G1
6. Git Workflow & Academic Submission

The assignment should be maintained on the dedicated branch:

git checkout -b 20251SEN154_Alexis_Mugabe_Assignment2

Create the assignment directory:

mkdir -p Assignment2
cd Assignment2

Recommended deliverables:

Assignment2/
├── 20251SEN154_Alexis_Mugabe_Assignment2.sql
├── 20251SEN154_Alexis_Mugabe_Assignment2.md
└── 20251SEN154_Alexis_Mugabe_Assignment2.pdf
Commit Workflow
git add AUCA_SQL_PL_SQL_Assignment_Solutions.sql
git commit -m "feat: implement PL/SQL solutions for Assignment 2"

git add README.md 20251SEN154_Alexis_Mugabe_Assignment2.pdf
git commit -m "docs: add Assignment 2 documentation and report"

git push origin 20251SEN154_Alexis_Mugabe_Assignment2
Academic Integrity Check
Do not commit the assignment to main unless explicitly required.
Use the assigned student branch.
Keep SQL solutions and documentation inside the assignment directory.
Use actual execution screenshots from the student's Oracle environment.
Ensure student information and branch naming are correct.
7. Learning Reflection

Assignment 2 demonstrates the transition from declarative SQL to procedural database programming.

The work shows how Oracle PL/SQL can combine database queries with variables, conditional decisions, loops, cursors, calculations, and formatted output.

Particular emphasis is placed on:

Selecting database values into PL/SQL variables.
Using %TYPE and %ROWTYPE to keep PL/SQL variables aligned with database structures.
Applying conditional business rules.
Repeating database operations with loops.
Processing groups of records through explicit cursors.
Comparing procedural results with independent SQL verification queries.

The assignment also reinforces the importance of validating aggregate results and avoiding incorrect calculations caused by row multiplication in joins.

8. Challenges and Problem-Solving

Potential challenges during execution include:

PL/SQL compilation errors
Incorrect variable data types
NO_DATA_FOUND
TOO_MANY_ROWS
Missing SET SERVEROUTPUT ON
Cursor declaration or fetch errors
Incorrect loop termination
NULL values
Date calculation differences
SQL*Plus versus SQL Developer execution behavior

A recommended troubleshooting approach is:

Execute each block independently.
Read the Oracle error code and message.
Check the referenced table and column names.
Verify the source data with a simple SQL query.
Correct the PL/SQL block.
Re-run the block.
Compare the result against an independent SQL calculation.
9. Recommended Improvements

Future versions of the project could include:

Exception handling for NO_DATA_FOUND.
Exception handling for TOO_MANY_ROWS.
Explicit handling of NULL values.
Additional boundary-value tests.
Reusable stored procedures.
Reusable functions.
Parameterized PL/SQL routines.
Improved report formatting.
More automated verification queries.
Automated test scripts for expected results.
10. Deliverables
SQL Solution

AUCA_SQL_PL_SQL_Assignment_Solutions.sql

Contains the SQL and PL/SQL solutions for Assignment 2 sections A1(a) through G1.

Professional Report

20251SEN154_Alexis_Mugabe_Assignment2_Professional_Report.docx

Contains the complete academic report, source code, explanations, approach notes, reflections, challenges, and execution screenshot placeholders.

README

README.md

Provides technical documentation, environment information, task explanations, verification guidance, Git workflow, and academic submission information.

Final Note: This README follows the technical-documentation structure of the supplied Assignment 1 README while documenting the PL/SQL-focused Assignment 2 project. It is intended to accompany the SQL solution and professional report in the assignment repository.
"""

out = Path("/mnt/data/README.md")
out.write_text(readme, encoding="utf-8")
print(f"Created: {out}")

It seems like I can’t do more advanced data analysis right now. Please try again later.

I reviewed the Assignment 1 README you provided and prepared the structure for Assignment 2 – PL/SQL Fundamentals to match its professional technical-documentation style.

However, the file-generation tool is currently unavailable, so I cannot create the downloadable README.md file right now. Please send “generate README again” as a new request, and I’ll generate the actual file based on the supplied README style and your Assignment 2 project.