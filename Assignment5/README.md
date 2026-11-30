# Assignment 5: Registrar Module 2.0 (Packages)

**Course:** INSY 8311, Database Development with PL/SQL
**Student:** Obay Eljinaid Benoof Abbas | **ID:** 28801
**Database:** Oracle XE, XEPDB1 (SQL Developer)

## 1. What I did

In Assignment 4 my Registrar Module was many separate functions and procedures. It worked, but it was hard to manage. In this project I put everything into four packages.

Now:
- All fixed values (like 25, 150,000 and the grade limits) are in one place.
- Helper routines that nobody should call directly are hidden.
- Staff can enroll a student by course id or by course code.
- There is a session summary that does not write anything extra to the database.

| Script | What is inside |
|---|---|
| `01_setup_and_baseline.sql` | The log table and sequence, and the three SQL baseline queries |
| `02_reg_constants_pkg.sql` | Constants package (specification only) |
| `03_reg_util_pkg.sql` | Shared functions, with overloading |
| `04_registrar_pkg.sql` | Enrollment, scores, GPA, session counters, initialization |
| `05_report_pkg.sql` | Tuition, transcript and course report |
| `06_integration_test.sql` | Tests P1 to P15 and the ROLLBACK proof |
| `07_package_management.sql` | Status, dependencies, recompile, and removing the old objects |

## 2. How the four packages depend on each other

```
reg_constants_pkg   (uses nothing, only constants)
        ^
        |
reg_util_pkg        (uses the constants and the tables)
        ^
        |
registrar_pkg       (uses the constants, util and REGISTRAR_LOG)
report_pkg          (uses the constants and util)
```

- `reg_constants_pkg` is at the bottom. It does not use any other package.
- `reg_util_pkg` takes the grade limits, the rounding step and the Active status from the constants.
- `registrar_pkg` takes its rules from the constants and calls the functions of `reg_util_pkg`.
- `report_pkg` takes the tuition rate from the constants and calls the functions of `reg_util_pkg`.
- `registrar_pkg` and `report_pkg` do not call each other.

In script 07 I checked USER_DEPENDENCIES. All the links are on the package bodies, because the specifications do not use the other packages.

## 3. What is public and what is private

### Public (in the specifications)

| Package | Public elements | Why |
|---|---|---|
| `reg_constants_pkg` | all the `c_` constants | the other packages and the tests need to read them |
| `reg_util_pkg` | `letter_grade`, `round_score`, `student_name` (2 versions), `seats_left` (2 versions), `format_rwf` | other packages use them, and they work inside a SELECT |
| `registrar_pkg` | `enroll_student` (2 versions), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | this is what the staff and the lecturer's test call |
| `report_pkg` | `tuition_for_student`, `tuition_for_credits`, `student_transcript`, `course_report` | these are the reports the Finance Office needs |

### Private (only inside the body of `registrar_pkg`) and why

| Private element | Why it is private |
|---|---|
| `can_enroll` | It checks the rules R1 to R4. If it were public, someone could use it and skip `enroll_student`, and then the enrollment would not be logged or counted. |
| `log_action` | It writes a row to REGISTRAR_LOG. Only my own procedures should write there. If anyone could call it, they could add false lines to the log. |
| the five counters (`g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`, `g_gpa_updates`) | If they were public, any program could change them and the summary would be wrong. Now they change only through the public procedures and `reset_session`. |
| `g_start_time` | It is set once at start and only read by `print_session_summary`. |
| `g_semester` | It is read once from COURSES at start and used in the enrollment message. No other program needs it. |

## 4. Business rules and where they are used

- **R1 to R4:** checked in `can_enroll`, in this order: STUDENT NOT FOUND, STUDENT NOT ACTIVE, COURSE NOT FOUND, ALREADY ENROLLED, COURSE FULL, GPA TOO LOW.
- **R5 and R6:** use `round_score` and `letter_grade` from `reg_util_pkg`.
- **R7:** in `recalculate_gpa`. It takes the average of the graded scores, divides by the divisor, rounds to 2 decimals, and never goes above the maximum.
- **R8:** `log_action` writes the log, and every procedure that changes or rejects something calls it.
- **R9:** no package has COMMIT or ROLLBACK. The public functions do not change data, so they work inside a SELECT.
- **R10:** `tuition_for_credits` multiplies by the rate from the constants.
- I did not type any fixed value from the rules table inside `reg_util_pkg`, `registrar_pkg` or `report_pkg`.

## 5. Answers to the questions

### Question 1 (Phase 1)

**Why does `reg_constants_pkg` have no body?**
It has only constants, and a constant is fully defined in the specification. A body is needed only when the package has functions, procedures or an initialization section. Here there is nothing to put in a body.

**What must be recompiled if the tuition rate changes next year?**
The rate is `c_tuition_per_credit`. If I change it, I change the specification of `reg_constants_pkg`. Then everything that depends on it becomes INVALID and must be recompiled: `reg_util_pkg`, `registrar_pkg` and `report_pkg`. Only `report_pkg` really uses the rate, but all three depend on the specification.

### Question 2 (Phase 3)

**When does the initialization section run, and what did I see when I called the package a second time in the same session and in a new session?**
It runs one time per session, the first time something from `registrar_pkg` is used in that session. It saves the start time, reads the semester from COURSES, and prints `registrar_pkg loaded for Fall 2024`.

- First call in my session: the message was printed.
- Second call in the same session: no message. The package was already loaded in memory.
- New session: the message was printed again, because each session has its own copy of the package.

### Question 3 (Phase 5)

**After the ROLLBACK, why did the counters not go back to their earlier values?**
I ran `print_session_summary` after the ROLLBACK and it showed the same numbers as before (Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1). ROLLBACK only undoes changes in the database: the new enrollment, the saved score, the GPA update and the log rows. The counters are package variables. They live in the memory of my session, not in a table, so ROLLBACK cannot touch them. They stay the same until I call `reset_session` or close the session. After that check, I called `reset_session` (test P13) and all the counters became 0.

### Question 4 (Phase 5)

**Why does changing a package body not force the callers to be recompiled, but changing the specification can?**
The specification is what other objects are compiled against: names, parameters, data types and constants. The body is only the work done behind it. If I change only the body, the part the callers depend on stays the same, so they stay VALID and only the body is recompiled. I tested this in script 07: after `ALTER PACKAGE registrar_pkg COMPILE BODY`, all packages were still VALID. If I change the specification, the interface is different, so everything that depends on it becomes INVALID and must be recompiled.

## 6. Overloading

`student_name` and `seats_left` each have two versions. Oracle chooses the version when the code is compiled, by looking at how many arguments there are and their type. So `seats_left(103)` (a number) uses the course id version, and `seats_left('CS202')` (text) uses the course code version. Two versions that both take one NUMBER would not work, because the two calls would look the same to Oracle. I also wrote this as a comment in `03_reg_util_pkg.sql`.

## 7. What I learned

- A constants package makes changes safe: I change a value in one place only.
- A specification is like a contract. What is not in it is private, and that protects the logic and the counters.
- Package variables belong to the session. COMMIT and ROLLBACK do not change them.
- I can read a package constant in PL/SQL, but not in a plain SELECT. I learned this when my first test failed with PLS-221.
- Overloading lets one name work with different inputs, but the parameters must be different in number or type.
- I can change and recompile a package body without breaking the code that calls it.

## 8. Problems I had

- **My data was different.** My ENROLLMENTS table had 70 rows, not 75 like the assignment expects. Because of that, `seats_left(103)` gave 16 instead of 15, and student 1010 had no enrollments. I compared my table with the lecturer's data script (`AUCA_PL_SQL_Full_Data.sql`), found the 5 missing rows, and added only those. After that, the results matched.
- **Running a test two times.** Once I ran a test block twice. The data and the counters changed, and P1 and P10 gave wrong results. I did ROLLBACK, started again from the first block, and ran each block one time in the same session.
- **Enrollment ids.** I used the existing `enrollment_seq` for new enrollments instead of `MAX + 1`.
- **Autocommit.** I checked that Autocommit is off. If it is on, the ROLLBACK in Phase 5 cannot undo my test changes.
- **Running the scripts again.** In script 07, the step that removes the old objects drops only the ones that still exist. So the script runs without errors even on a fresh database.

## 9. Test results (Phase 5)

The completed "Actual result" table and the screenshots of all the tests are in the PDF report.
