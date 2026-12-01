# AUCA Registrar Module 2.0 – Assignment 5 (INSY 8311)

**Names:** SINGIZWA Benitha | **ID:** 27908
**Branch:** `27908_Singizwa_Benitha_Assignment5`
**Database:** Oracle Database XE 21c, pluggable database `XEPDB1`, user `lecturer`

Registrar Module 2.0 is the Assignment 4 module rebuilt as four packages. The business
rules (R1–R10) are unchanged; what changed is the structure: fixed values live in one
place, internal helpers are hidden, enrollment works by course ID or by course code, and
the Registrar can print a per-session summary without anything being written to the database.

## 1. Scripts

| Script | Phase | Content |
|---|---|---|
| `01_setup_and_baseline.sql` | 0 | `REGISTRAR_LOG` + sequence (created only if missing), three baseline queries |
| `02_reg_constants_pkg.sql` | 1 | `reg_constants_pkg` (specification only) |
| `03_reg_util_pkg.sql` | 2 | `reg_util_pkg`: 7 functions, 2 overloaded pairs, SELECT proof |
| `04_registrar_pkg.sql` | 3 | `registrar_pkg`: public procedures, private routines, session state, initialization |
| `05_report_pkg.sql` | 4 | `report_pkg`: tuition, transcript, course report |
| `06_integration_test.sql` | 5.1 | Test P1–P15, ends with `ROLLBACK` |
| `07_package_management.sql` | 5.2 | Status, dependencies, recompile, retire the A4 objects |

## 2. How the four packages depend on each other

- `reg_constants_pkg` is the foundation: the other three packages read it and it reads nobody.
- `reg_util_pkg` uses only `reg_constants_pkg`.
- `registrar_pkg` and `report_pkg` both use `reg_util_pkg` and `reg_constants_pkg`; they do **not**
  use each other, so a change in one never forces a recompile of the other.
- The compile order is the script order: 02 → 03 → 04 → 05. This is also what
  `USER_DEPENDENCIES` shows in `07_package_management.sql`.
- Nothing refers to the old standalone objects, which is why they can be dropped in script 07.

## 3. Public and private elements

| Package | Public (in the specification) | Private (body only) |
|---|---|---|
| `reg_constants_pkg` | all `c_` constants | none (no body) |
| `reg_util_pkg` | `letter_grade`, `round_score`, `student_name` (×2), `seats_left` (×2), `format_rwf` | none |
| `registrar_pkg` | `enroll_student` (×2), `record_score`, `recalculate_gpa`, `print_session_summary`, `reset_session` | `can_enroll`, `log_action`, 5 counters, `g_session_start`, `g_semester` |
| `report_pkg` | `tuition_for_student`, `tuition_for_credits`, `student_transcript`, `course_report` | none |

**Why each private element is private**

- **`can_enroll`**: it is an internal decision step of `enroll_student`. If it were public, a
  program could ask "may this student enroll?" and then insert into `ENROLLMENTS` by hand,
  bypassing the logging and the session counters. Callers get the answer through
  `enroll_student`, which applies the rules *and* logs the result. P14 proves it cannot be
  called from outside (PLS-00302).
- **`log_action`**: if public, any program could write fake rows to `REGISTRAR_LOG` and the
  audit trail (R8) would no longer be trustworthy. Only the module itself writes to the log.
- **The five counters** (`g_enrolled`, `g_rejected`, `g_scores_saved`, `g_scores_rejected`,
  `g_gpa_updates`): if public, any program could assign `registrar_pkg.g_enrolled := 100`
  and falsify the summary. They can only be changed by the procedures that really do the work,
  and the only way to zero them is `reset_session`.
- **`g_session_start`**: set once by the initialization section; there is no reason for anyone
  to change it, and exposing it would allow it to be overwritten.
- **`g_semester`**: an implementation detail read from `COURSES` at initialization and used in the
  enrollment message only; other programs have no need for it.
- `reg_util_pkg` and `report_pkg` have no private elements: all their functions are useful on
  their own (and must be callable from SQL).

## 4. README questions

### Question 1 (Phase 1): why has `reg_constants_pkg` no body, and what must be recompiled if the tuition rate changes?

A package body is only needed when the package contains subprograms (functions, procedures) or
an initialization section, because the body is where their code is written. `reg_constants_pkg`
contains only constants, and a constant's value is written in the specification itself
(`c_tuition_per_credit CONSTANT NUMBER := 150000;`), so there is no code to put in a body and
Oracle does not ask for one.

If the rate changes next year, only that line in the specification changes, and the package
is recompiled with `CREATE OR REPLACE PACKAGE`. Every program that references it is then
invalidated and has to be recompiled: here `report_pkg` (its body uses `c_tuition_per_credit`
in `tuition_for_credits`, and `tuition_for_student` and `student_transcript` call it), and in
general any package body that refers to `reg_constants_pkg` (`reg_util_pkg` and
`registrar_pkg` depend on it as well). Oracle recompiles invalid objects automatically at
their next use, or the DBA can do it with `ALTER PACKAGE ... COMPILE BODY`. Nothing else needs
editing: the rate is typed once.

### Question 2 (Phase 3): when does the initialization section run?

The initialization section (the `BEGIN ... END registrar_pkg;` block at the end of the body)
runs **once per session**, the first time something from the package is used in that session
(a procedure call, a function call or a reference to a public variable). It does not run at
compile time and not at every call.

What I observed:
- **First call in the session:** `registrar_pkg loaded for <semester>` was printed before the
  result of the call, and the session start time was recorded.
- **Second call in the same session:** nothing was printed and the counters and start time
  kept their values: the package was already loaded in memory for this session.
- **New session (new connection):** the message was printed again, the start time was new and
  all counters were 0, because every session has its own copy of the package state.

If the package is recompiled (script 07) while a session holds its state, the next call in that
session raises `ORA-04068` once (state discarded); the following call works and the
initialization section runs again.

### Question 3 (Phase 5): why did the counters not go back after the ROLLBACK?

After the `ROLLBACK`, `print_session_summary` still showed *Enrolled 1, Rejected 5, Scores saved 1,
Scores rejected 1, GPA updates 1*. `ROLLBACK` undoes changes to **database tables** (the inserted
enrollment, the updated scores/GPA/status/capacity and the log rows). The counters are **package
variables**: they live in the session's memory, not in a table, and they are not part of the
transaction, so a rollback does not touch them. This is why the data was back to 75 enrollments
and an empty test log while the counters still reported the activity. The counters therefore
mean "what this session did / attempted", not "what is saved in the database". They only go
back to zero with `reset_session` (P13), with a new session, or after the package is recompiled.

### Question 4 (Phase 5): why does changing a body not force the callers to recompile, while changing a specification can?

A program that calls a package is compiled against the package's **specification**, which is its
public contract (names, parameters, modes, types, return types). The body is only the
implementation behind that contract. When I recompile `registrar_pkg`'s body `ALTER PACKAGE
registrar_pkg COMPILE BODY`, the specification is unchanged, so every caller stays `VALID`
and does not need to be recompiled. Dependent objects such as `report_pkg` are linked to the
specification of the packages they use, not to their bodies.

If the specification changes (a parameter is added, a type or a return type changes, an overload
is added or removed, a constant or public variable is changed), the contract is different and the
programs that were compiled against the old one may no longer be correct, so Oracle marks the
dependent objects `INVALID` and they are recompiled automatically on their next use (they fail
to compile only if they really use something that no longer matches). Since Oracle 11g,
dependency tracking is fine-grained: only dependents that use the changed element are
invalidated, but any real change to a signature can still invalidate its callers. That is why a
specification should be kept small and stable, and why putting only what other programs need
into it matters.

## 5. Lessons learned

- Packages give structure: four packages with a clear public interface replace twelve loose
  objects, and the specification is the documentation of the module.
- Keeping an element private is a design tool: `can_enroll`, `log_action` and the counters cannot
  be misused because other programs simply cannot see them.
- Package variables are **session state**: they survive between calls, they are not affected by
  `ROLLBACK`, and each session has its own copy.
- Constants in one package mean a rule change is made once; dependency tracking then shows
  exactly what has to be recompiled.
- A body can change without invalidating its callers.

## 6. Challenges faced

- Writing the specification and the body with exactly the same parameter names, modes and
  datatypes: a small difference makes the body fail to compile.
- Declaring private routines (`can_enroll`, `log_action`) before the public ones that use them in
  the body.
- Deciding how the code version of `enroll_student` reports an unknown course without
  duplicating the enrollment logic.
- Understanding why the counters survive the `ROLLBACK` (variables are not transactional).
- Testing the PLS-00302 error for a private routine without stopping the script: the static call
  is kept commented out for the screenshot, and a dynamic call shows the same error at run time.