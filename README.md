# PL/SQL Assignment 2 – Anonymous Blocks, Conditions, CASE and Loops

**Names:** Barahira Shimwa Organ | **ID:** 28993
**Course:** Database Development with PL/SQL (INSY 8311)
**Branch:** `28993_barahira_shimwa_organ_assignment2`

## 1. Approach

**Environment.** I work on Debian Linux. Oracle Database XE 21c runs in a Docker container (`gvenzl/oracle-xe:21-slim`), because I do not have admin rights to install Oracle directly from the unpacked 21c software folder. I connect with Oracle SQL Developer 24.3 (Java 21) as the `lecturer` user on `XEPDB1`.

**Dataset.** The official lab setup script was not available to me, so I rebuilt the five tables (STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, DEPARTMENTS) from the table descriptions in the course notes (columns, constraints, row counts) and wrote my own data. I built the data so that it contains every ID the assignment names (employees 1, 5, 14 and 22, student 1020, courses 101, 103 and 110, enrollment 5). A count query confirmed 50 students, 15 courses, 75 enrollments, 40 employees and 6 departments. Because the data is my own, my numbers may differ from the official database. The setup script is not part of this submission.

**How I worked.** I wrote all tasks in one `.sql` file. Each block starts with the required comment header and has comments explaining the code. I ran the whole file with F5 (Run Script) after `SET SERVEROUTPUT ON`, read the output in Script Output, and took one screenshot per task for the PDF.

**Technique used per section**
- **A1:** a LEFT JOIN from DEPARTMENTS to EMPLOYEES plus a correlated subquery for the course count; GROUP BY with HAVING for the over-budget query.
- **B:** variables, `%TYPE` with SELECT INTO, and `%ROWTYPE`; the BOOLEAN is converted to text with CASE before printing.
- **C:** IF / ELSIF / ELSE, with the conditions ordered so that exactly one branch runs.
- **D:** a searched CASE (D1, D3) and a simple CASE (D2), plus a CASE expression inside PUT_LINE.
- **E1:** a basic LOOP with `EXIT WHEN`. **E2:** an explicit cursor with a WHILE loop. **E3:** a numeric FOR loop.
- **F1:** one block combining `%ROWTYPE`, IF, CASE and a FOR loop. **G1:** one plain SQL query with `KEEP (DENSE_RANK FIRST ...)`.

## 2. Why joining EMPLOYEES and COURSES to DEPARTMENTS in one query gives wrong counts (A1)

Each department row would be matched with every employee row and every course row, so each employee is repeated once per course. For example, Computer Science has 10 employees and 5 courses, so the join produces 50 rows. COUNT would then report 50 employees and SUM would multiply the salary bill by 5. I avoided this by joining only EMPLOYEES and using a correlated subquery for the course count.

## 3. How I tested

I ran the whole file and compared each result with the values I expected from my data. These are the results I saw.

| Task | Result I saw |
|---|---|
| A1(a) | 6 departments; Computer Science 10 employees, bill 743,000, average 74,300, 5 courses; Administration shows 0 courses |
| A1(b) | Mathematics over budget by 11,000; Business over by 32,000 |
| B1 | `Course: Database Management Systems Credits: 4`, `Semester Start: 01-SEP-24 Heavy Course: TRUE` |
| B2 | Machine Learning, Claire Mutesi, 4 credits, 25 seats, `Limited seats available!` |
| B3 | Amy Carter, Engineering, RWF 105,000, hire year 2011, 15 complete years |
| C1 | `High-value manager with commission`, total earnings 104,500.00 |
| C2 | PL/SQL Programming, capacity 10, enrolled 7, `Filling up, limited seats` |
| C3 | Tom Clark, age 25, `Traditional student age`, `First-year cohort (2023)` |
| D1 | Score 85.5, computed B, stored B, `Grade match: YES` |
| D2 | `BLD-CS \| ICT Wing`, budget 800,000, `Well Funded` |
| D3 | Nina Kayitesi, Assistant Professor, rank 3 (Junior Academic), 71,000, `Not eligible for promotion yet` |
| E1 | 5 courses added, 18 credits, RWF 2,700,000, 150,000 per credit |
| E2 | 10 employees, bill 743,000, average 74,300.00, 4 high earners, 2 low earners, highest paid John Manager (95,000) |
| E3 | 10 students (1001–1010); Summa 2, Magna 2, Cum Laude 2, Satisfactory 3, Probation 1 |
| F1 | Tom Engineer, 7.1 years, Senior Staff, pay grade 4, raise recommended (88,000), 9 colleagues, highest salary 95,000, 2 colleagues earn more |
| G1 | **[CONFIRM: write the values you saw, e.g. count, total, average, high, low, highest paid]** |

**Checks I carried out**
- E2's totals agree with the Computer Science row of my A1(a) answer (10 employees, 743,000, 74,300).
- **[CONFIRM if done]** G1 returns the same figures as E2.
- **[CONFIRM if done]** In B1 I changed `v_credits` to 2 and the heavy-course flag became FALSE; then I changed it back to 4.
- **[CONFIRM if done]** I ran `SELECT * FROM employees WHERE employee_id = 5;` and the hire date and salary matched the F1 report.
- **[CONFIRM if done]** I ran `SELECT COUNT(*) FROM enrollments WHERE course_id = 103;` and it matched the enrollment printed by C2.
- Two problems showed up while testing (see section 5); I fixed both and re-ran the blocks.

## 4. Lessons learned

- `%TYPE` and `%ROWTYPE` keep variables in step with the table columns, so I did not have to guess data types.
- A BOOLEAN cannot be printed directly with DBMS_OUTPUT, so I converted it to text with CASE.
- The order of conditions matters in IF / ELSIF. In C2 I test the fullest condition first, so each branch is unambiguous.
- A searched CASE tests full conditions; a simple CASE compares one expression with fixed values.
- A WHILE loop over an explicit cursor needs a first fetch before the loop and another fetch at the end of each pass, otherwise it never starts or never ends.
- Number format models must be valid; `FM999,999,999.99` leaves a trailing full stop on whole numbers, so I used `FM999,999,990.00`.
- For G1, one plain SQL query is shorter and easier to maintain than the E2 block. PL/SQL is better when I need step-by-step logic or a formatted report.

## 5. Challenges

- **No admin rights for installing software.** I added my user to the `sudo` group with `su -`.
- **Docker would not install:** a `tini` package returned a 404 error. I switched the apt mirror to `ftp.de.debian.org`, ran `apt update`, and repaired the install.
- **Pasting into the terminal added hidden characters** (`^[[200~`). I turned off bracketed paste with `bind 'set enable-bracketed-paste off'`.
- **SQL Developer was very slow to open** because Chrome was using most of the memory. I closed Chrome and restarted it.
- **The setup script was missing,** so I built my own dataset (see section 1).
- **E3 failed with `ORA-01481: invalid number format model`.** The cause was the format `'FM0.0#'` on the GPA, which Oracle does not accept. I changed it to `'FM0.00'`.
- **C1 printed `104,500.`** with a stray full stop. I changed the format to `'FM999,999,990.00'`, which prints `104,500.00`.
- **Git:** GitHub needs a personal access token instead of a password, and I had to correct my Git email before cloning.

## 6. Which approach for E2 vs G1

**[CONFIRM / edit in your own words]** In practice I would use the plain SQL query (G1): it is one statement, set-based, shorter, and the database can optimise it. I would use PL/SQL (E2) when the task needs branching, loops or a formatted report that SQL alone cannot produce.

## 7. Files in this submission

- `28993_barahira_shimwa_organ_assignment2.sql` – all tasks with headers and comments
- `28993_barahira_shimwa_organ_assignment2.pdf` – every query/block with a screenshot of its output
- `README.md` – this file

**Tools used:** Oracle XE 21c (Docker), SQL Developer 24.3, Git and GitHub. 
