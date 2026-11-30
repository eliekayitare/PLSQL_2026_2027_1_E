# Assignment 6: Guarding the Registrar Data (Triggers)

**Course:** INSY 8311  Database Development with PL/SQL
**Student:** Keza Edwina | **ID:** 28073
**Branch:** `28073_keza_edwina_assignment6`


## 1. What is in this folder

| File | Phase | Content |
| --- | --- | --- |
| `01_setup_and_baseline.sql` | 0 | `ENROLLMENT_AUDIT`, `ENROLLMENT_AUDIT_SEQ`, three baseline queries |
| `02_trg_support_pkg.sql` | 1 | `trg_support_pkg` (error codes, `raise_error`, maintenance mode) and its test block |
| `03_validation_triggers.sql` | 2 | `trg_students_validate`, `trg_enrollments_before_insert`, `trg_enrollments_score`, `trg_courses_protect` |
| `04_audit_cascade_triggers.sql` | 3 | `trg_enrollments_audit`, `trg_students_status_cascade`, `trg_enrollments_capacity`, `trg_enrollments_maintenance` |
| `05_report_pkg_audit.sql` | 4 | `report_pkg` re-created with `audit_report` |
| `06_go_live_test.sql` | 5 | Go-Live test G1–G18 (plain SQL, one transaction, ROLLBACK) |
| `07_trigger_management.sql` | 5 | Listing, disable/enable test, status checks, baseline queries again |
| `28073_keza_edwina_assignment6.pdf` |  | Code, screenshots and the Go-Live results table |

## 2. Phase 0 baseline (rows returned before any trigger existed)

| Query | Rows returned |
| --- | --- |
| 1. Grade mismatches | **13** |
| 2. Capacity check (courses over `max_students`) | **0** (empty result, no course is over capacity) |
| 3. Formatting check (e-mail / names) | **0** |

When I ran the same three queries again in `07_trigger_management.sql` the result was still 13 / 0 / 0. This is expected: the G1 test fixed the grades inside the Go-Live transaction, but that transaction ends with ROLLBACK, so the stored data was never changed. The triggers prevent new wrong grades; they do not correct old rows unless someone updates them (for example with the G1 statement) and commits.

## 3. How the triggers work together

### Order of firing for an INSERT on ENROLLMENTS

1. `trg_enrollments_maintenance`: BEFORE statement. Stops everything if maintenance mode is on (R10).
2. For each row, the BEFORE row triggers:
   1. `trg_enrollments_before_insert`: default date and status, student Active, GPA for 500-level courses (R2, R3, R11).
   2. `trg_enrollments_score`: score range, rounding, grade (R5, R6). I added `FOLLOWS trg_enrollments_before_insert` so this order is fixed and not left to Oracle.
3. The row is inserted and the primary and foreign keys are checked.
4. `trg_enrollments_audit`: AFTER row. Writes the `'I'` audit row (R7).
5. `trg_enrollments_capacity`: AFTER statement. Looks at all courses once and raises -20103 if any has more Active enrollments than `max_students` (R4). The error undoes the whole statement, including the audit row.

### The cascade (UPDATE of a student's status)

`trg_students_validate` (BEFORE row) checks the new status, then `trg_students_status_cascade` (AFTER row, WHEN Active → other) updates the student's Active enrollments to `Dropped`. That update fires the ENROLLMENTS triggers again: maintenance (statement), audit (one `'U'` row per dropped enrollment) and capacity (statement, because status was updated). In G7 this produced the message "1 enrollment(s) set to Dropped" and one extra `'U'` audit row.

## 4. Design decisions

- **Error messages.** `raise_error` builds `standard text: detail` and passes it to `RAISE_APPLICATION_ERROR`. I do not write "ORA-20103:" into the text because Oracle already puts it in front, and writing it myself would show it twice. Triggers only use the constants of `trg_support_pkg`; no error number is typed in a trigger.
- **Maintenance mode** is a private variable in the package body, set to FALSE, changed only by `set_maintenance_mode`. The variable lives for one session, which is enough for the Go-Live test.
- **Capacity (R4) is a statement-level trigger** because it needs to count other rows of ENROLLMENTS (see question 1). It checks all courses in one query with GROUP BY and HAVING.
- **Maintenance (R10) is a statement-level trigger** because it is one yes/no decision for the whole statement and does not depend on any row.
- **Grade rule (R6)** uses the `UPDATING('GRADE')` and `UPDATING('SCORE')` predicates: a statement that names the grade but not the score is rejected. Because of this, even `SET grade = grade` is rejected.
- **Unknown student or course in `trg_enrollments_before_insert`:** if the lookup finds nothing, the trigger just returns and lets the foreign keys give the error, as the assignment asks.
- **Test IDs.** In `06_go_live_test.sql` new student and enrollment IDs are found with `MAX(...) + 1`, the G5 enrollment ID is kept in a variable, and the expected number of updates in G17 is calculated from the data instead of typed.
- **GPA limit.** `trg_enrollments_before_insert` has its own constant `c_min_gpa_500 := 3.0`. Looking back, it would be better to reuse `reg_constants_pkg.c_min_gpa_500` from Assignment 5 so the value exists in one place only.

## 5. Go-Live test results (actual run)

| Test | Expected | Actual | Result |
| --- | --- | --- | --- |
| G1 | 71 rows updated, mismatch query returns 0 | 71 rows updated; grade mismatches now 0 | PASS |
| G2 | Jane / Doe / jane.doe@email.com / Active | Stored as Jane/Doe/jane.doe@email.com/Active | PASS |
| G3 | -20101 | ORA-20101: Invalid student data: Invalid e-mail: jane.doe-at-email | PASS |
| G4 | -20101 | ORA-20101: Invalid student data: Invalid status: Expelled | PASS |
| G5 | Today's date, status Active | Enrollment 123 inserted with date 2026-11-29 and status Active | PASS |
| G6 | -20109 | ORA-20109: GPA too low for this course: Student 1016 has GPA 2.7, CS501 needs 3 | PASS |
| G7 | 1 enrollment Dropped | 1 Active enrollment set to Dropped; Active left: 0 | PASS |
| G8 | -20102 | ORA-20102: Student is not active: Student 1049 is Suspended | PASS |
| G9 | Allowed (3 Active) | Allowed; course 115 has 3 Active enrollments | PASS |
| G10 | -20103, insert undone | ORA-20103: Course is full: ENG101 has 4 of 3 seats taken; insert undone (76 enrollments) | PASS |
| G11 | -20107 | ORA-20107: Capacity too low: ENG101 has 3 Active enrollments, new maximum is 2 | PASS |
| G12 | 87.5, grade B | Stored as 87.5, grade B | PASS |
| G13 | -20104 | No error raised | **FAIL** |
| G14 | -20105 | No error raised | **FAIL** |
| G15 | -20106 | ORA-20106: Course is in use: CS101 still has 10 enrollment(s) | PASS |
| G16 | -20108 | ORA-20108: Maintenance mode is on: ENROLLMENTS cannot be changed right now | PASS |
| G17 | I = 1, U = 73, D = 0 | I = 1, U = 73, D = 0 | PASS |
| G18 | 75 enrollments, 50 students, 35 seats, 0 audit rows | 75 / 50 / 35 / 0 | PASS |

**Explanation of the differences**

- **G13 and G14 failed because of the test data, not because of a trigger error.** The assignment uses enrollment 5, but in my database the enrollment IDs start at 48 (the first enrollment in the audit report is 48, and the row created in G5 got ID 123 = MAX + 1, so the existing IDs run from 48 to 122). `UPDATE ... WHERE enrollment_id = 5` therefore changed 0 rows, no row trigger could fire and no error was raised. This means that this run does **not** prove rules R5 (score range) and R6 (grade change). In G12 the score and grade logic of `trg_enrollments_score` did work (87.3 became 87.5, grade B).
- Course 115 is ENG101 in my data, so the G10 and G11 messages show ENG101.
- The G6 message shows "needs 3" instead of "needs 3.0" because Oracle prints the number 3.0 as 3.
- In `07_trigger_management.sql` the update of enrollment 1 reported "0 rows updated" for the same reason (no enrollment with ID 1), so "no audit row written" is true but does not yet prove that the disabled trigger made the difference.

## 6. README questions

### Question : capacity check in a row-level trigger

> **[TO COMPLETE BEFORE SUBMITTING: put the capacity check of R4 temporarily inside `trg_enrollments_before_insert`, run an `INSERT ... SELECT` that adds several enrollments to one course, and paste the screenshot of the error here. Then restore the trigger from `03_validation_triggers.sql`.]**

When a row-level trigger on ENROLLMENTS queries ENROLLMENTS while an `INSERT ... SELECT` is running, Oracle raises **ORA-04091: table is mutating, trigger/function may not see it**. It means the table is in the middle of being changed by the statement that fired the trigger, so a query on it would see a half-finished state (some of the new rows in, others not) and the answer would depend on the row order. Oracle blocks this instead of returning an unreliable number.

The statement-level trigger solves this because it runs once, AFTER the whole statement has finished. At that moment the table is no longer changing, so one query with GROUP BY and HAVING can count the Active enrollments of every course correctly. It also catches a statement that adds several rows to the same course, which a row trigger would count wrongly. If it raises -20103, the whole statement is undone.

### Question 2: ALTER TRIGGER is DDL

DDL statements in Oracle commit the current transaction before and after they run. If I ran `ALTER TRIGGER ... DISABLE` in the middle of the Go-Live test, every change made so far (the updated scores, the new student and enrollment) would be committed and the final ROLLBACK could not bring the data back to its original state (G18 would fail). That is why trigger management is in its own script, `07_trigger_management.sql`, which starts after the Go-Live ROLLBACK. In that script the order is: DISABLE (commits nothing important because nothing is pending), UPDATE, check, ROLLBACK, ENABLE.

### Question 3: checks in `registrar_pkg` that are now redundant

The `can_enroll` function of my Assignment 5 `registrar_pkg` checks that the student is Active (R3), that the course has a seat left (R4) and that a 500-level course has a GPA of at least 3.0 (R11). The triggers now enforce the same three rules, so these checks are technically redundant: no enrollment can get into the table without passing the triggers. `record_score` also checks the score range, which `trg_enrollments_score` now covers too.

I would **keep** them. The package checks return a clear result ("STUDENT NOT ACTIVE", "GPA TOO LOW") that the procedure can log in `registrar_log` and report without raising an exception, while the triggers can only stop the statement with an error. The package also checks things the triggers do not, such as an existing enrollment for the same course. The triggers are the safety net for people who bypass the module, and the package checks are the friendly first line. The price is that the same rule exists in two places, so if a rule changes it must be changed in both (for example the GPA limit).

## 7. Lessons learned

- Rules that look at other rows of the same table do not belong in row-level triggers; the statement-level trigger is the correct tool.
- Triggers fire other triggers: the student status cascade produced audit rows and a capacity check on ENROLLMENTS, so I had to think about the whole chain and not each trigger alone.
- A test that expects an error must also prove that the statement really touched a row; G13 and G14 passed silently as "no error" because the enrollment did not exist. Taking IDs from the data with SQL, as the assignment says, is safer than typing them.
- Keeping all messages in one `raise_error` procedure makes the error format the same everywhere and makes the tests simple (compare `SQLCODE` with a constant).

## 8. Challenges

- Understanding why Oracle already adds the `ORA-2010x:` prefix, so that my own text did not repeat it.
- Making sure the row triggers never read their own table (ORA-04091), especially for R4 and R9.
- Writing the audit trigger so that it works for INSERT, UPDATE and DELETE with one INSERT statement, using `:OLD` and `:NEW` and a variable for the action.
- The trigger listing in script 07 uses `TRG_%`, so it also shows four older triggers from earlier exercises (`TRG_UPDATE_EMPLOYEE`, `TRG_UPDATE_SALARY`, `TRG_UPDSALARY`, `TRG_DELETE_SALARY`). In the status check `TRG_UPDATE_EMPLOYEE` appears as INVALID; it is not one of the eight triggers of this project.
