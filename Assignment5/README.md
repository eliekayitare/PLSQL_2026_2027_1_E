# Registrar Module 2.0 (Assignment 5)

**Student:** Munyemana Umuhoza Delice Christella | **ID:** 28208
**Branch:** `28208_munyemana_umuhoza_delice_christella_assignment5`

## How the four packages depend on each other

```
reg_constants_pkg        (depends on nothing, only holds constants)
      ^
      |
reg_util_pkg             (uses the constants: grades, rounding step, Active status)
      ^
      |
registrar_pkg            (uses reg_util_pkg and reg_constants_pkg)
report_pkg               (uses reg_util_pkg and reg_constants_pkg)
```

- `registrar_pkg` and `report_pkg` do not depend on each other. Both sit on top of `reg_util_pkg` and `reg_constants_pkg`.
- Inside the packages, the code is reused instead of repeated: the course-code version of `enroll_student` finds the course ID and calls the ID version, `seats_left` by code calls `seats_left` by ID, and `tuition_for_student` calls `tuition_for_credits`.

## Public and private elements, and why

| Package | Public | Private |
|---|---|---|
| `reg_constants_pkg` | All 19 constants (grade bounds, pass mark, score range and step, GPA divisor and maximum, 500-level minimum GPA, tuition per credit, status values, log action names) | None |
| `reg_util_pkg` | `letter_grade`, `round_score`, `student_name` (2 versions), `seats_left` (2 versions), `format_rwf` | None |
| `registrar_pkg` | `enroll_student` (2 versions), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | `can_enroll`, `log_action`, and the session variables (the five counters, the start time and the current semester) |
| `report_pkg` | `tuition_for_credits`, `tuition_for_student`, `student_transcript`, `course_report` | None |

Why I made these choices:

- **Constants and util functions are public** because other packages and plain SQL queries need them. The util functions only read data, so there is no risk in letting anyone call them.
- **`can_enroll` is private** because it is the gatekeeper for the enrollment rules. If anyone could call it directly, or skip it, the rules could be bypassed. Calling it from outside fails with `PLS-00302`, which I tested as P14.
- **`log_action` is private** so nobody can write made-up rows into `REGISTRAR_LOG`. The log can only be filled by the real enroll, score and GPA procedures.
- **The counters are private** so only the package itself changes them. Outsiders can only read them through `print_session_summary` and reset them through `reset_session`.

## README questions

### Question 1 (Phase 1): why does `reg_constants_pkg` have no body, and what would be recompiled if the tuition rate changed next year?

A package body only exists to hold code that runs: procedures, functions or an initialization section. This package only declares constants, and each constant gets its value right in the specification, so there is nothing to put in a body.

If the tuition rate changed next year, I would change `c_tuition_per_credit` in the specification and recompile it. Oracle then marks everything that depends on the package as invalid, and the code that actually uses the rate, `tuition_for_credits` in `report_pkg`, has to be recompiled to pick up the new value. Oracle recompiles invalid packages by itself the next time they are used, but I would recompile them myself in order (constants, util, registrar, report). The nice part is that I only change one line in one place and no calling code needs editing.

### Question 2 (Phase 3): when does the initialization section run, and what happened on the second call and in a new session?

The initialization section runs once per session, the first time anything in `registrar_pkg` is used. That is when it records the start time, reads the current semester and prints `registrar_pkg loaded for [semester]`.

In the same session, the second call did not run it again: the "loaded" message did not appear again, and the counters kept their values. I ran my test block several times in one session and the counters kept growing (7 enrolled, 21 rejected and so on) instead of starting over, and the session start time stayed the same.

I did not run a separate check in a new session. Package state belongs to one session only, so I expect that a new session would run the initialization section again, print the "loaded" message again and start the counters at zero with a new start time.

### Question 3 (Phase 5): after the ROLLBACK, why did the counters not go back?

After the ROLLBACK, `print_session_summary` still showed 1 enrolled, 5 rejected, 1 score saved, 1 score rejected and 1 GPA update, exactly as before. A ROLLBACK only undoes changes to tables. The counters are package variables that live in the session's memory, not in the database, so the transaction knows nothing about them. They only go back to zero when I call `reset_session` or start a new session. The test showed this well: the table changes disappeared (70 rows before and after), but the counters stayed.

### Question 4 (Phase 5): why does changing a package body not force the callers to be recompiled, while changing the specification can?

Code that calls a package is compiled against its specification, which is the public interface (names, parameters, return types, constants). The body is just the implementation behind that interface. If I change only the body, the interface stays the same, so everything that calls the package is still valid and the package recompiles on its own. That is what I saw when I ran `ALTER PACKAGE registrar_pkg COMPILE BODY` and it stayed `VALID`. If I change the specification, for example a parameter or a constant that callers use, what they were compiled against has changed, so Oracle marks the dependent objects as invalid and they must be recompiled, and they may even stop compiling if the change broke the call.

## Lessons I learned

- Packages let me define a value once and use it everywhere. Changing the tuition rate is now a one-line change.
- Overloading works through the parameter list only. Two versions with a single `NUMBER` would be ambiguous, which is why the second version of each function takes a different type.
- Package constants can be used in PL/SQL but not directly inside a plain SQL `SELECT`. I got a `PLS-221` error and had to use the number itself in the query.
- Package variables belong to the session, not to the transaction. A ROLLBACK does not touch them.
- The initialization section runs once per session, on the first use of the package.
- Private routines are a real protection, not just a style choice. Trying to call `can_enroll` from outside fails at compile time.
- Making scripts safe to run twice (checking if a table exists before creating it, skipping drops of objects that are already gone) takes a little more code but saves trouble.

## Challenges I faced

- **Cloning the class repository.** My connection kept resetting during the clone, which left half-downloaded folders and an error about the destination already existing. I also ended up in the wrong folder at one point. I fixed it by working from the right folder, building my files in a local `Assignment5` folder first, and retrying the clone with a lighter download.
- **Constants in a `SELECT`.** My first proof query for Phase 2 failed because I used a package constant in plain SQL. I replaced it with the number and learned the rule above.
- **Missing data.** My enrollments table had 70 rows instead of 75 (enrollments 8, 20, 26, 50 and 70 were missing), so P7, P10, P11 and P15 differed from the expected results. I traced the missing IDs with a `MINUS` query and explained the effect under the test table in the PDF instead of hiding it.
- **Deciding what to drop.** The list of standalone routines also contained routines from other coursework (`PROC_EMPLOYEE_CATEGORY` and `FUNC_GREETINGS`). I kept those and dropped only the Assignment 4 ones, after checking that no package depended on them.
- **Keeping counters meaningful.** Running the same test many times in one session inflated the counters, so I added `reset_session` at the start of the integration test.
