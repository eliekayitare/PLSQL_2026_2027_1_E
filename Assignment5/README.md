# Registrar Module 2.0 - Packages

**Author:** Marwan Essameldin | **ID:** 28860 | **Branch:** 28860_marwan_essameldin_assignment5
**Course:** INSY 8311 - Database Development with PL/SQL | **Assignment 5 (Project)**

## 1. Package dependencies

```
reg_constants_pkg   (no dependencies: constants only)
      ^
reg_util_pkg        (uses reg_constants_pkg + tables STUDENTS, COURSES, ENROLLMENTS)
      ^
registrar_pkg       (uses reg_util_pkg + reg_constants_pkg + REGISTRAR_LOG)
report_pkg          (uses reg_util_pkg + reg_constants_pkg)
```

Compile order: `reg_constants_pkg` -> `reg_util_pkg` -> `registrar_pkg` -> `report_pkg`.
Scripts run in the order of their numbers (01 to 07).

## 2. Public vs private elements

| Element | Where | Why |
|---|---|---|
| `reg_constants_pkg` (all constants) | public | specification only; every fixed value is defined once and shared |
| All functions of `reg_util_pkg` | public | other packages and plain SQL queries need them |
| `tuition_for_credits`, `tuition_for_student`, `student_transcript`, `course_report` | public | the reporting interface for the Finance Office |
| `registrar_pkg`: 2x `enroll_student`, `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | public | the interface that staff and tests call |
| `can_enroll` | private | internal eligibility check (R1-R4). Callers must go through `enroll_student`, so the rules cannot be bypassed. Calling it from outside gives PLS-00302 (test P14). |
| `log_action` | private | only the package may write to REGISTRAR_LOG, so the log stays reliable (R8) |
| `g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates` | private | session counters; only the public procedures change them, nobody can falsify them |
| `g_start`, `g_semester` | private | set once by the initialization section; implementation details |

## 3. README questions

**Q1 (Phase 1).** `reg_constants_pkg` has no body because it contains only constants, and a package body is needed only for code (subprograms or an initialization section). If the tuition rate changes next year, only the specification is edited and recompiled. Every object that references it becomes INVALID and must be recompiled: `report_pkg` uses the tuition constant directly, and the other packages that reference `reg_constants_pkg` are invalidated too (automatically recompiled on next use, or manually with `ALTER PACKAGE ... COMPILE`).

**Q2 (Phase 3).** The initialization section of `registrar_pkg` runs only once per session, the first time any element of the package is referenced. The first call printed `registrar_pkg loaded for Fall 2024`. When the package was called again in the same session, nothing was printed again and the counters kept their values, because the package was already instantiated in session memory. In a new session the package was instantiated again, the message was printed again, the start time was reset and the counters started from 0.

**Q3 (Phase 5).** After the ROLLBACK, the session counters did not go back to their earlier values. ROLLBACK undoes only database changes (INSERT/UPDATE). Package variables live in the session memory (PGA) and are not transactional, so they keep their values until `reset_session` is called or the session ends. This is also why the summary still showed Enrolled 1 even though the enrollment itself was rolled back.

**Q4 (Phase 5).** Callers depend only on the package specification (the interface). Changing a package body does not change the interface, so the objects that call the package stay VALID and are not recompiled. Changing the specification (adding or changing a routine, a parameter or a constant) changes what the callers were compiled against, so Oracle marks the dependent objects INVALID and they must be recompiled.

## 4. Test results and data note

All 15 tests of `06_integration_test.sql` were run in one transaction and then rolled back (see the PDF report for the screenshots and the "Actual result" column). P1, P2, P12, P14 and P15 gave the expected results.

Note about P11 and the row count: the lab database in my schema contains **70 rows** in ENROLLMENTS instead of the 75 stated in the assignment, so some credits are missing. Because of this, `report_pkg.tuition_for_student` returned RWF 1,500,000 for student 1001 and RWF 450,000 for student 1010, instead of the expected RWF 2,100,000 and RWF 1,500,000. The same cause can affect P10 (GPA). The package calculation itself is correct: it matches my Phase 0 SQL baseline for the data that exists. The ROLLBACK check (P15) confirmed the table had 70 rows before and after the test, and REGISTRAR_LOG had 0 test rows.

## 5. Lessons learned

- A package separates the **interface** (specification) from the **implementation** (body). Putting only what other programs need in the specification keeps the module safe: helper routines such as `can_enroll` and `log_action` are hidden and cannot be called directly.
- Defining every fixed value once in `reg_constants_pkg` removes repeated numbers like 25 and 150,000 and makes a future change a one-place edit.
- Overloading lets staff enroll by course ID or by course code with the same procedure name. Oracle chooses the version by the number and data types of the parameters, and the code version calls the ID version so the logic exists only once.
- Package variables keep their state for the whole session and are not affected by COMMIT or ROLLBACK. The initialization section runs only once per session.
- Public functions that only read data can be used inside SELECT statements, which makes reports and checks easier.
- Rule R9 (no COMMIT/ROLLBACK inside packages) lets the caller decide, which made the single-transaction integration test with a final ROLLBACK possible.

## 6. Challenges faced

- **Column names.** My first version assumed some column names that do not exist. `COURSES` has a text column `DEPARTMENT` instead of `department_id` (ORA-00904). I fixed this by checking the real structure with `DESC` and adapting the queries and `course_report`.
- **Primary key generation.** `ENROLLMENTS.ENROLLMENT_ID` is not an identity column, so `enroll_student` uses the existing `ENROLLMENT_SEQ` sequence.
- **Dropping the old objects.** The script that retires the old Assignment 4 routines first dropped every standalone function and procedure in the schema, including objects from earlier assignments. I limited the DROP to the Assignment 4 objects (`FN_%` and `PR_%`) and recreated the other objects from my earlier assignment scripts.
- **Missing data.** The lab database had 70 enrollment rows instead of 75, which changed the expected values of some tests (see section 4).
- **Reading the output.** Long script output in SQL Developer did not fit on one screen, so I reduced it with `SET FEEDBACK OFF` and `SET VERIFY OFF` and captured the screenshots in several parts.
