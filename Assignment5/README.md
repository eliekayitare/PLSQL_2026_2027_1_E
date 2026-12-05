# Assignment 5: Registrar Module 2.0 (Packages)

**Student:** Barahira Shimwa Organ | **ID:** 28993 | **Course:** INSY 8311 Database Development with PL/SQL
**Branch:** `28993_barahira_shimwa_organ_assignment5` | **Database:** Oracle XE 21c (XEPDB1), user `lecturer`, SQL Developer

## 1. What I built

I rebuilt my Assignment 4 Registrar Module as four packages. The scripts run in the order of their numbers.

| Script | Phase | Content |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | keeps or creates `REGISTRAR_LOG` and its sequences; three baseline SQL queries |
| `02_reg_constants_pkg.sql` | 1 | `reg_constants_pkg` (specification only) |
| `03_reg_util_pkg.sql` | 2 | `reg_util_pkg` (read-only functions, overloading) |
| `04_registrar_pkg.sql` | 3 | `registrar_pkg` (enrollment, scores, GPA, session state) |
| `05_report_pkg.sql` | 4 | `report_pkg` (tuition, transcript, course report) |
| `06_integration_test.sql` | 5 | tests P1-P15 in one transaction, then ROLLBACK |
| `07_package_management.sql` | 5 | status, dependencies, recompile, retire the old objects |

**My data.** The official lab script was not available to me, so my tables come from a dataset I built myself. Because of this, two expected results in the test table differ from the brief (P7 and P11, see section 4). To create the test situations (a 500-level course, a student with a low GPA, a full course) I changed a few rows before testing and listed them in my Assignment 4 notes. In `06` I rename course 115 to `ENG101` inside the transaction, so P5 can find it by code; the ROLLBACK undoes it (after the ROLLBACK course 115 is `MT301` again).

## 2. How the packages depend on each other

```
reg_constants_pkg   (no dependencies)
      ^         ^         ^
      |         |         |
reg_util_pkg    |         |      uses the constants
      ^         |         |
      |         |         |
registrar_pkg --+         |      uses reg_util_pkg and the constants
report_pkg ---------------+      uses reg_util_pkg and the constants
```

The only database objects used by the packages are `STUDENTS`, `COURSES`, `ENROLLMENTS`, `REGISTRAR_LOG`, `REGISTRAR_LOG_SEQ` and `ENROLLMENT_SEQ`. I checked this in `07` with `USER_DEPENDENCIES`. `reg_constants_pkg` must be created first, then `reg_util_pkg`, then `registrar_pkg` and `report_pkg`.

## 3. Public and private elements

**Public** (in the specifications): only what other programs need.
- `reg_constants_pkg`: all `c_` constants.
- `reg_util_pkg`: `letter_grade`, `round_score`, `student_name` (2 versions), `seats_left` (2 versions), `format_rwf`. They are public so other packages and SELECT statements can use them.
- `registrar_pkg`: `enroll_student` (2 versions), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session`.
- `report_pkg`: `tuition_for_student`, `tuition_for_credits`, `student_transcript`, `course_report`.

**Private** (only in the body of `registrar_pkg`):

| Element | Why it is private |
|---|---|
| `can_enroll` | it is the eligibility check; if anyone could call it directly, the rules could be bypassed or the result used without logging. P14 shows that a call from outside fails with PLS-00302. |
| `log_action` | only the package should write to `REGISTRAR_LOG`, so every log row comes from a real action (R8). |
| `student_average` | helper for the GPA formula; it has no use outside the GPA calculation. |
| `g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates` | session counters; they must change only through the public procedures, so nobody can edit them by hand. |
| `g_started`, `g_semester` | set once by the initialization section and only read by the package. |

## 4. Testing

I ran the scripts in order in SQL Developer (F5) and took a screenshot of each output (included in the PDF). The test script `06` makes its changes in one transaction and ends with a ROLLBACK.

| Test | Expected | What I got |
|---|---|---|
| P1 | Enrolled | `Enrolled: Jack Anderson in CS202 (Spring 2026)` |
| P2 | Rejected: ALREADY ENROLLED | `Rejected: ALREADY ENROLLED` |
| P3 | Rejected: GPA TOO LOW | `Rejected: GPA TOO LOW` |
| P4 | Rejected: STUDENT NOT ACTIVE | `Rejected: STUDENT NOT ACTIVE` |
| P5 | Rejected: COURSE FULL | `Rejected: COURSE FULL` |
| P6 | Rejected: COURSE NOT FOUND | `Rejected: COURSE NOT FOUND` |
| P7 | both return 14 | both return **5** (my data: max 10 seats, 4 Active, plus 1 from P1) |
| P8 | Score saved: 87.5 (B) | `Score saved: 87.5 (B)` |
| P9 | rejected, score unchanged | `Rejected: score must be between 0 and 100`; score before 85.5, after 85.5 |
| P10 | 2.80 -> 3.05 | `2.80 -> 3.05` |
| P11 | RWF 2,100,000 and 1,500,000 | `RWF 1,050,000` and `RWF 900,000` (my data: 7 and 6 Active credits) |
| P12 | 1 / 5 / 1 / 1 / 1 | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 |
| P13 | all counters 0 | all counters 0 |
| P14 | PLS-00302 | `PLS-00302: component 'CAN_ENROLL' must be declared` |
| P15 | 75 enrollments, no test log rows | 75 enrollments; `REGISTRAR_LOG` 0 rows |

P7 and P11 differ only because the numbers in my own dataset are different. The rules themselves work as expected. I also checked `report_pkg.tuition_for_student` against my Phase 0 baseline for students 1001 to 1010: all ten rows say MATCH. The Computer Science output of `course_report` matches the grade distribution query from Phase 0.

## 5. README questions

**Question 1: why does `reg_constants_pkg` have no body, and what must be recompiled if the tuition rate changes?**
A body only holds code, and this package has no routines, only constants, so there is nothing to put in a body. If the rate changes, I edit the value in the specification and recompile `reg_constants_pkg`. Every package that uses it (`reg_util_pkg`, `registrar_pkg`, `report_pkg`) becomes INVALID and must be recompiled; Oracle does it automatically the next time they are used, or I can run `ALTER PACKAGE ... COMPILE`. `report_pkg` is the one that actually uses the rate.

**Question 2: when does the initialization section run?**
It runs once per session, the first time anything in the package is used. In my test, the first call printed `registrar_pkg loaded for Spring 2026` and recorded the start time. A second call in the same session printed nothing, because the package was already loaded and kept its values. In a new session the message was printed again and the start time changed (from 07:57:29 to 08:37:26), because each session has its own copy of the package state.

**Question 3: why did the counters not go back after ROLLBACK?**
After the ROLLBACK, `print_session_summary` still showed `Enrolled: 1`, although the enrollment row had been removed from the table. The counters are package variables kept in the session's memory, not table data, so a ROLLBACK does not touch them. ROLLBACK only undoes database changes. To set them back I have to call `reset_session`.

**Question 4: why does a body change not force the callers to recompile, while a specification change can?**
Callers are compiled against the specification (the names, parameters and types), not against the body. If I only change the body, the interface stays the same, so the objects that call the package stay VALID. In `07`, after `ALTER PACKAGE registrar_pkg COMPILE BODY`, the body had a newer compile time than the specification and both were VALID. If I change the specification, for example a parameter or a constant, the callers may no longer match it, so Oracle marks them INVALID and they must be recompiled.

## 6. Lessons learned

- Putting every fixed value in one constants package makes a rule change a one-line edit instead of a search through the code.
- A private routine really is hidden: the PLS-00302 error in P14 showed me that the specification is the only door into a package.
- Session state is useful, but it lives in memory and is not part of the transaction. I would not use it for anything that must survive a ROLLBACK.
- Overloading needs different parameter types or numbers; names alone do not make two versions different.
- Writing every public routine as read-only or as caller-controlled (no COMMIT or ROLLBACK, R9) made the test script simple, because one ROLLBACK cleaned up everything.

## 7. Challenges

- **My own dataset.** The expected values in the brief come from the lecturer's data, so I had to adjust a few rows and explain the P7 and P11 differences.
- **Old objects already removed.** Baseline 3 returned no rows, because my schema no longer had the Assignment 4 functions and procedures (I had dropped them earlier). So in `07` the clean-up step found nothing to drop. The check in 4a (no package uses the old objects) still returns no rows, and the final list in 4d shows only my four packages.
- **Git.** My first push was refused because of the personal access token, so I created a new token and pushed again.
- **Stopped database.** At one point the database was not running, and my script runs failed until I started it.
- **Output saved over scripts.** I once saved the screenshot output over a `.sql` file and had to restore the script.

## 8. Known limitations

- The current semester is read with `SELECT MAX(semester) FROM courses`. It works for my data (`Spring 2026` sorts after `Fall 2025`), but it compares text, so it is not a true "most recent semester" rule.
- The two-decimal rounding for the GPA is written as `2` and `'FM0.00'` inside `registrar_pkg`; it could be moved into a constant.
- `enroll_student` by course code is case-sensitive.
