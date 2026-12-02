# Assignment 5 – Registrar Module 2.0 (Packages)

**Course:** INSY 8311 – Database Development with PL/SQL
**Student:** Keza Uluat Kendra | ID: 29083
**Branch:** 29083_keza_kendra_assignment5

## How to run

Run the scripts in order as the `lecturer` user on XEPDB1 (F5 in SQL Developer):

| Script | Phase | What it does |
|---|---|---|
| 01_setup_and_baseline.sql | 0 | Creates REGISTRAR_LOG / REGISTRAR_LOG_SEQ only if missing, then 3 baseline queries |
| 02_reg_constants_pkg.sql | 1 | reg_constants_pkg (specification only) |
| 03_reg_util_pkg.sql | 2 | reg_util_pkg + one SELECT that calls every function |
| 04_registrar_pkg.sql | 3 | registrar_pkg (private routines, session state, initialization) |
| 05_report_pkg.sql | 4 | report_pkg + tuition comparison, transcripts, course reports |
| 06_integration_test.sql | 5 | Tests P1–P15 in one transaction, then ROLLBACK |
| 07_package_management.sql | 5 | Status, source lines, dependencies, recompile, drop old Assignment 4 routines |

## How the packages depend on each other

```
reg_constants_pkg   (spec only, depends on nothing)
        ▲
        │
reg_util_pkg        (uses the constants)
        ▲
        │
registrar_pkg       report_pkg
(uses constants + util)   (uses constants + util)
```

- `reg_constants_pkg` is at the bottom. Every other package reads its values.
- `reg_util_pkg` uses the constants (grade limits, score step, Active status, currency).
- `registrar_pkg` and `report_pkg` both use `reg_constants_pkg` and `reg_util_pkg`. They do not depend on each other.
- USER_DEPENDENCIES in script 07 confirmed this: only the **package bodies** of reg_util_pkg, registrar_pkg and report_pkg reference the two lower packages. No specification depends on another package.

## Public and private elements

| Package | Public | Private | Why private |
|---|---|---|---|
| reg_constants_pkg | all 22 `c_` constants | – | Constants must be readable by every package, so they are all public. |
| reg_util_pkg | letter_grade, round_score, student_name (x2), seats_left (x2), format_rwf | – | All of them are needed by other packages and by SQL queries. |
| registrar_pkg | enroll_student (x2), record_score, recalculate_gpa, print_session_summary, reset_session | `can_enroll`, `log_action`, 5 counter variables, `g_session_start`, `g_semester` | `can_enroll` only makes sense inside an enrollment; calling it alone could give a wrong picture. `log_action` must not be called directly, otherwise anyone could write fake rows into REGISTRAR_LOG. The counters are private so they can only change through the public procedures (and reset_session), never be set to a random value from outside. `g_semester` and `g_session_start` are filled once by the initialization section. |
| report_pkg | tuition_for_credits, tuition_for_student, student_transcript, course_report | `active_credits` | It is a helper used by tuition_for_student and student_transcript so the "Active credits" query is written once. Other programs only need the tuition, not this helper. |

Test P14 proved the private part works: calling `registrar_pkg.can_enroll(1010, 103)` from outside gave **PLS-00302: component 'CAN_ENROLL' must be declared**.

## README question 1 – Why reg_constants_pkg has no body

The package only declares constants. A body is needed only for code (procedures, functions) or an initialization section, and constants get their value directly in the specification, so there is nothing to put in a body.

If the tuition rate changes next year, I change `c_tuition_per_credit` in the specification and recompile it. Because the specification changed, every object that depends on it becomes INVALID and must be recompiled: the bodies of `reg_util_pkg`, `registrar_pkg` and `report_pkg`. Oracle recompiles them automatically the next time they are called, or I can run `ALTER PACKAGE ... COMPILE BODY` myself. Nothing else in the code needs to be edited.

## README question 2 – When the initialization section runs

The initialization section runs **once per session**, the first time anything in `registrar_pkg` is used. In my test, `registrar_pkg loaded for Fall 2024` was printed just before P1, the first call.

- **Second call in the same session:** the message was not printed again, and the session start time stayed the same (`2026-12-02 08:46:51`) in every summary. The package was already in memory.
- **New session** (disconnect and reconnect, or a new connection): the message is printed again and the start time is new, because each session gets its own copy of the package state.

## README question 3 – Counters after ROLLBACK

After the ROLLBACK I ran `print_session_summary` before `reset_session`. It still showed **Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1**.

The counters did **not** go back to zero. ROLLBACK only undoes changes to table data (the INSERT into ENROLLMENTS, the UPDATEs, the REGISTRAR_LOG rows). Package variables live in the session's memory (the UGA), not in tables, so a transaction cannot undo them. Only `reset_session` (or a new session) sets them back to 0, which P13 showed.

## README question 4 – Body change vs specification change

Other programs only see a package's **specification**: the names, parameters and return types. When I change only the **body**, the specification stays the same, so the callers are still correct and stay VALID. In script 07, `ALTER PACKAGE registrar_pkg COMPILE BODY` left everything VALID.

When the **specification** changes, a routine the callers use may have been removed or its parameters may have changed. Oracle marks every dependent object INVALID so it is recompiled and checked against the new specification. That is why the specification should be kept stable and the code should live in the body.

## Test results (Phase 5)

| Test | Expected | Actual |
|---|---|---|
| P1 | Enrolled | Enrolled: Jack Anderson in CS202 (Fall 2024) |
| P2 | Rejected: ALREADY ENROLLED | Rejected: ALREADY ENROLLED |
| P3 | Rejected: GPA TOO LOW | Rejected: GPA TOO LOW |
| P4 | Rejected: STUDENT NOT ACTIVE | Rejected: STUDENT NOT ACTIVE |
| P5 | Rejected: COURSE FULL | Rejected: COURSE FULL |
| P6 | Rejected: COURSE NOT FOUND | Rejected: COURSE NOT FOUND |
| P7 | Both return 14 | Both return 15 * |
| P8 | Score saved: 87.5 (B) | Score saved: 87.5 (B) (on the enrollment created in P1) |
| P9 | Rejected, score unchanged | Rejected: score 105 must be between 0 and 100, score unchanged (80 before and after) |
| P10 | 2.80 -> 3.05 | 2.80 -> 3.50 * |
| P11 | RWF 2,100,000 and RWF 1,500,000 | RWF 2,100,000 and RWF 450,000 * |
| P12 | Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1 | Same |
| P13 | All counters 0 | All counters 0 |
| P14 | PLS-00302 | PLS-00302: component 'CAN_ENROLL' must be declared |
| P15 | 75 enrollments, no test rows in REGISTRAR_LOG | 70 enrollments (same as before the test), 0 test rows in REGISTRAR_LOG * |

\* **Why P7, P10, P11 and P15 differ:** my ENROLLMENTS table had **70 rows instead of 75** before this assignment started. Enrollment IDs 8, 20, 26, 50 and 70 had been deleted while I was testing Assignment 4, and I could not recover them (there was no setup script and a flashback query returned no rows). Student 1010 had no enrollments left, and CS202 had one Active enrollment fewer. So:
- P7: CS202 had one free seat more (15 instead of 14).
- P10: the only graded course for 1010 is the new 87.5, so GPA = 87.5 / 25 = 3.50.
- P11: 1010 only has the new CS202 enrollment, so 3 credits x 150,000 = RWF 450,000.
- P15: ENROLLMENTS went back to exactly the 70 rows it had before the test, and REGISTRAR_LOG had 0 rows before and after, which proves the ROLLBACK undid everything.

The packages calculate correctly on the data that exists; the difference comes from the data, not the code.

## Lessons learned

- Putting fixed values in one constants package means a change (like the tuition rate) is made in one place only.
- Overloading made the module easier to use: staff can call `enroll_student` with an ID or with a course code, and the code version just finds the ID and calls the ID version, so the enrollment logic exists only once.
- Private routines really are hidden: the compiler refuses to let outside code call them (PLS-00302).
- Package variables keep their value for the whole session and are not affected by COMMIT or ROLLBACK.
- USER_DEPENDENCIES shows exactly what will break before dropping or changing an object.

## Challenges

- **Missing data:** my ENROLLMENTS table had 70 rows instead of 75 (see above), which changed four test results. I documented it instead of inventing data.
- **Compile order:** reg_util_pkg first failed with PLS-00201 because I had not run 02 yet, so reg_constants_pkg did not exist. Running the scripts in number order fixed it.
