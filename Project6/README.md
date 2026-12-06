# Project 6 – Guarding the Registrar Data with Triggers

Student: Barahira Shimwa Organ \| ID: 28993 \| Course: INSY 8311 Branch: 28993\_barahira\_shimwa\_organ\_Project6

## 1\. How to run

Run the scripts in order as user LECTURER in XEPDB1 (SQL Developer, F5): 01 to 07\. Script 01 creates ENROLLMENT\_AUDIT and its sequence only if they are missing. Script 06 ends with a ROLLBACK, so the data is unchanged afterwards. Script 07 uses ALTER TRIGGER (DDL), so it is separate from the test.

## 2\. How the pieces work together

- trg\_support\_pkg is the shared toolbox: nine error constants (-20101 to \-20109), raise\_error (one standard way to raise every rule error), and the maintenance-mode switch. The switch is a private variable, so only set\_maintenance\_mode can change it.  
- The Project 5 packages are reused inside the triggers: reg\_constants\_pkg (status, score limits, GPA limit), and reg\_util\_pkg (round\_score, letter\_grade). report\_pkg gained audit\_report.  
- Eight triggers enforce the rules:

| Trigger | Table | Timing / level | Rules |
| :---- | :---- | :---- | :---- |
| trg\_students\_validate | STUDENTS | BEFORE ROW | R1 |
| trg\_enrollments\_before\_insert | ENROLLMENTS | BEFORE ROW | R2, R3, R11 |
| trg\_enrollments\_score | ENROLLMENTS | BEFORE ROW | R5, R6 |
| trg\_courses\_protect | COURSES | BEFORE ROW | R9 |
| trg\_enrollments\_audit | ENROLLMENTS | AFTER ROW | R7 |
| trg\_students\_status\_cascade | STUDENTS | AFTER ROW (WHEN) | R8 |
| trg\_enrollments\_capacity | ENROLLMENTS | AFTER STATEMENT | R4 |
| trg\_enrollments\_maintenance | ENROLLMENTS | BEFORE STATEMENT | R10 |

## 3\. Order in which the triggers fire for an INSERT on ENROLLMENTS

1. BEFORE STATEMENT: trg\_enrollments\_maintenance runs once and rejects the whole statement if maintenance mode is on.  
2. BEFORE ROW, for each row: trg\_enrollments\_before\_insert (default date/status, student must be Active, GPA rule for 500-level courses) and trg\_enrollments\_score (score range, rounding, grade). Oracle does not guarantee the order between these two, because I did not use FOLLOWS. They do not depend on each other.  
3. The row is written.  
4. AFTER ROW: trg\_enrollments\_audit writes the audit row (action I).  
5. AFTER STATEMENT: trg\_enrollments\_capacity runs once and checks that no course has more Active enrollments than max\_students. If it fails, the whole statement is undone.

## 4\. Design decisions

- R4 is statement level. It has to count rows in ENROLLMENTS, and a row trigger may not read its own table (ORA-04091). After the statement has finished, the table is no longer mutating.  
- trg\_courses\_protect counts ENROLLMENTS directly and does not call seats\_left, because seats\_left reads COURSES, the table that trigger is firing on.  
- 'Active' is typed literally in the WHEN clause of trg\_students\_status\_cascade. A WHEN clause is plain SQL and cannot use package constants. Everywhere else the constant is used.  
- R10 is statement level. Maintenance mode concerns the whole statement. Checking once is cheaper than per row, and it also blocks statements that touch zero rows.  
- One raise\_error procedure keeps all error codes and messages in one place.  
- Grade is always derived from the score in trg\_enrollments\_score, and changing the grade alone is rejected (R6).

## 5\. Questions

Q1 – Mutating table (Phase 3). I temporarily put the R4 count of ENROLLMENTS inside trg\_enrollments\_before\_insert and ran INSERT ... SELECT ... FROM dual. Oracle raised ORA-04091: table LECTURER.ENROLLMENTS is mutating at line 16 of the trigger (the count query). A row trigger fires while the statement is still changing the table, so reading that table would give an unreliable, half-changed picture. The AFTER STATEMENT trigger runs once, after all rows are written, so it can safely read ENROLLMENTS. I restored the real trigger afterwards by re-running 03\_validation\_triggers.sql.

Q2 – ALTER TRIGGER and COMMIT (Phase 5). ALTER TRIGGER ... DISABLE/ENABLE is DDL, and DDL commits the current transaction implicitly. If it were inside the Go-Live test, it would commit the test changes and the final ROLLBACK could not undo them. That is why it is in script 07\. In script 07 the test UPDATE is rolled back *before* the trigger is enabled again, so nothing is left pending. With the audit trigger DISABLED, the update changed 1 row and the audit table stayed at 0 rows.

Q3 – Procedure checks vs triggers (Phase 5). In Project 5, can\_enroll checks: student exists and is Active (now also R3 in a trigger), course exists, already enrolled, course full (now also R4), and GPA for 500-level courses (now also R11). Only the *already enrolled* check and the course-exists check have no trigger. I would keep the checks in the procedure as a friendly first line, because they return a clear message and log the rejection without raising an error. The triggers are the safety net for anyone who bypasses the procedure. The cost is that the rules now exist in two places, so a change must be made in both.

## 6\. Test results and dataset differences

Baselines before any trigger: grade mismatches 0, over-capacity courses 0, formatting problems 0\. My dataset was already clean, so G1 repaired nothing visible, but it still proved the grade trigger runs on every row. After the triggers, the same baselines (script 07, part 4\) still return no rows.

All of G1–G16 passed. My data differs from the expected values in four places:

- G1: 63 rows updated (expected 71), because my data has 63 graded enrollments.  
- G7: 0 enrollments dropped (expected 1), because student 1049 has no Active enrollments in my data. The cascade still ran and printed 0\.  
- G17: I \= 1, U \= 64 (expected U \= 73): 63 from G1 plus 1 from G12. The rejected tests left no audit rows because each failed statement was undone.  
- G18: course 115 is back to 10 seats (expected 35), because it started at 10\. Enrollments 75, students 50, and audit rows 0 match.

Times in the audit report are in UTC, because the database container runs on UTC.

## 7\. Lessons learned

- A trigger sees the data row by row, so reading its own table is forbidden. Statement-level triggers solve that.  
- Raising every error through one package keeps messages and codes consistent, and the tests can check SQLCODE instead of text.  
- A test that ends with ROLLBACK is only trustworthy if the before and after counts are shown (75 / 50 / 10 / 0).  
- Experimental code must be restored and verified. Otherwise it silently changes later test results.

## 8\. Challenges

- The first run of 03\_validation\_triggers.sql compiled three triggers, but trg\_courses\_protect failed with an end-of-file error because part of the text had not been pasted. While repairing it, the first three triggers were deleted from the file, so I put them back and checked that the file contained all four.  
- After the Question 1 experiment, the temporary version of trg\_enrollments\_before\_insert was still installed. G6 and G8 failed ("no error raised") and G17 showed I \= 3\. Re-running script 03 restored the real trigger, and the second run passed G1–G16.  
- Mistakes with where / goes and with saving output over scripts cost time, and I restored the files from Git history.