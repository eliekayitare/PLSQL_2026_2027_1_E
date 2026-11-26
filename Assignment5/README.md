# INSY 8311 – Assignment 5: Registrar Module 2.0 (Packages)

**Student:** Kavumbagu Nicolas | **ID:** 28289
**Branch:** `28289_nicolas_kavumbagu_assignment5` | **Database:** XEPDB1, user `lecturer`

> **DATA NOTE (read first):** my tables contain students **1061–1110**, courses **121–135** and **70** enrollments.
> The brief's test IDs (students 1001–1050, courses 101–115, 75 enrollments) do **not** exist in my data.
> I followed the brief's IDs literally, so every query or test that uses those IDs returns **zero rows**, a blank value or a
> "not found" message. This comes from the data, not from the code. It affects: the Phase 0 tuition baseline, the tuition query
> in Phase 4, the two test UPDATE statements (0 rows updated), and tests P1–P5 and P7–P11.

## Files

| File | Phase |
|---|---|
| `01_setup_and_baseline.sql` | 0 – log table (created only if missing) and three baseline queries |
| `02_reg_constants_pkg.sql` | 1 – `reg_constants_pkg` (specification only) |
| `03_reg_util_pkg.sql` | 2 – `reg_util_pkg` (shared functions, overloading) |
| `04_registrar_pkg.sql` | 3 – `registrar_pkg` (private routines, session state, initialization) |
| `05_report_pkg.sql` | 4 – `report_pkg` (tuition, transcript, course report) |
| `06_integration_test.sql` | 5 – tests P1–P15 in one transaction, then ROLLBACK |
| `07_package_management.sql` | 5 – package status, dependencies, recompile, drop old objects |
| `28289_nicolas_kavumbagu_assignment5.pdf` | report with code, screenshots and the completed test table |

## How the four packages depend on each other

```
reg_constants_pkg   (no dependencies, specification only)
      ^        ^        ^
      |        |        |
reg_util_pkg   |        |      uses the constants (grade limits, step, status values)
      ^        |        |
      |        |        |
registrar_pkg -+        |      uses reg_util_pkg and the constants
report_pkg -------------+      uses reg_util_pkg and the constants
```

`reg_constants_pkg` is the base: nothing depends below it. `reg_util_pkg` uses it. `registrar_pkg` and `report_pkg` use both
and do not depend on each other. Script 07 confirms this from `USER_DEPENDENCIES` (the three bodies depend on
`reg_constants_pkg` and on `reg_util_pkg`).

## Public and private elements

**Public** (in the specifications): everything other programs need.
- `reg_constants_pkg`: all `c_` constants (grade bounds, score range and step, GPA divisor and maximum, 500-level GPA, tuition rate, status values, log action names).
- `reg_util_pkg`: `letter_grade`, `round_score`, `student_name` (2 versions), `seats_left` (2 versions), `format_rwf`.
- `registrar_pkg`: `enroll_student` (2 versions), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session`.
- `report_pkg`: `tuition_for_credits`, `tuition_for_student`, `student_transcript`, `course_report`.

**Private** (only in the body of `registrar_pkg`), with the reason for each:

| Private element | Why it is private |
|---|---|
| `can_enroll` | It is an internal check that returns the first failing rule. If anyone could call it, they could use it to decide on their own, without logging or counting. Enrollment must always go through `enroll_student`. Test P14 proves it cannot be called from outside (PLS-00302). |
| `log_action` | It writes to `REGISTRAR_LOG`. If it was public, anyone could write false log rows, which would break rule R8 (the log must reflect real actions). |
| `g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates` | The session counters. If they were public, other code could change them directly and the summary would be wrong. They are only changed by the public procedures and `reset_session`. |
| `g_start_time` | Set once by the initialization section; nobody else should change the session start time. |
| `g_semester` | Read once from `COURSES` by the initialization section; it is an internal detail used only in the enrollment message. |

## Answers to the README questions

**Question 1 (Phase 1): why does `reg_constants_pkg` have no body, and what must be recompiled if the tuition rate changes?**

A package body is only needed when the package contains subprograms (functions or procedures) that have code to run. This package
only holds constants, and a constant is fully defined in the specification (name, type and value), so there is nothing to put in
a body. If the tuition rate changed next year, I would change `c_tuition_per_credit` in the specification and recompile it.
Oracle then marks the objects that depend on `reg_constants_pkg` as INVALID, and they have to be recompiled (Oracle does it
automatically the next time they are used, or I can run it myself). The code that really uses the rate is `report_pkg`
(`tuition_for_credits`); `reg_util_pkg` and `registrar_pkg` also depend on this package, as shown in script 07, so they can be
invalidated too. I did not test a rate change, so this is my understanding of how dependencies work.

**Question 2 (Phase 3): when does the initialization section run, and what did I observe?**

The initialization section (the `BEGIN ... END` block at the end of the package body) runs **once per session**, the first time
something in the package is used in that session (a call, or a reference to a package variable). It does not run on later calls
in the same session. What I observed: in my test run, `registrar_pkg loaded for Fall 2024` was printed **once**, before P1
(see the P1–P11 screenshot), and it was not printed again for the other calls (P2–P13) in the same session. A new session has its own
copy of the package variables, so the section runs again there and prints the message again. I did **not** capture a
screenshot of a new session in this report, so that last part is what I expect from how packages work, not something I recorded.

**Question 3 (Phase 5): after the ROLLBACK, why did the counters not go back?**

The counters are package variables, which live in the memory of my session. `ROLLBACK` only undoes changes to database data
(INSERT, UPDATE, DELETE); it does not touch session memory. So after the ROLLBACK the counters keep the values they had before it
(P12: Enrolled 0, Rejected 6, Scores saved 0, Scores rejected 2, GPA updates 0), while the database is back to its earlier state
(P15: 70 enrollments before and after, 0 log rows before and after). Only `reset_session` sets the counters to zero (P13). I did
not take a screenshot of the summary right after the ROLLBACK, so this answer comes from the P12 output and from how session
state works.

**Question 4 (Phase 5): why does changing a package body not force the callers to be recompiled, while changing the specification can?**

Other objects depend on the **specification**, which is the interface (names, parameters, types). A body is only the
implementation behind that interface. If I change the body but not the specification, the interface stays the same, so the callers
do not need to change and they stay VALID. If I change the specification (for example a parameter or a constant), the callers
may no longer match it, so Oracle marks them INVALID and they must be recompiled. In script 07, `ALTER PACKAGE registrar_pkg COMPILE BODY`
left both the specification and the body of `registrar_pkg` VALID.

## What I tested and what the results were

All seven scripts ran in order without errors; the four packages compiled and are VALID (script 07). The full test table is
in the PDF. Because of the Data Note, the results are:
- **As expected:** P6 (COURSE NOT FOUND), P13 (all counters 0), P14 (PLS-00302 for the private `can_enroll`), P15 (the ENROLLMENTS count and the log count are unchanged after the ROLLBACK; 70 and 0 in my database).
- **Different from the brief only because of my data:** P1–P5 return `STUDENT NOT FOUND`; P7 returns blank for course 103 and 16 for `CS202` (the brief expects 14); P8 and P9 return `ENROLLMENT NOT FOUND`; P10 is blank; P11 is `RWF 0` and `RWF 0`; P12 shows Rejected 6 and Scores rejected 2.
- The tests show that the validation order, the not-found messages, the counters and the transaction behaviour work. They do **not** prove the success paths (a real enrollment, a saved score, a GPA change), because my data does not contain the brief's IDs.
- `student_transcript` and `course_report` compiled, but I did not capture a run of them in this report.

## Lessons learned

- Constants in one package mean a rule is changed in one place, and every other package follows.
- A private routine really cannot be called from outside: calling `can_enroll` gives PLS-00302.
- Overloading works by the number and types of the arguments, not by their names.
- Package variables belong to the session and ignore `ROLLBACK`.
- Dropping the old routines is safe only after checking `USER_DEPENDENCIES`; no package used them.

## Challenges

- My data uses different IDs (students 1061–1110, courses 121–135) than the brief, so the brief's tests return "not found" or zero rows. I kept the brief's IDs and documented the reason instead of changing the tests.
- The table file has no column headers, so I had to work out the column names from the data and the brief.
- My first screenshots of the test block did not show the printed test lines, so I had to run the whole script again with `SET SERVEROUTPUT ON` to see them in the Script Output panel.
- Enrollment IDs: `enroll_student` takes the new enrollment ID as the largest existing ID plus one. My database also has an `ENROLLMENT_SEQ` sequence, which the package does not use.
