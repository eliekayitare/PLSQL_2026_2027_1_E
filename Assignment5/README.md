\# INSY 8311 - Assignment 5: Registrar Module 2.0



\* \*\*Author:\*\* ONDO ABESSOLO Diamant Anthony

\* \*\*Student ID:\*\* 26237

\* \*\*Course:\*\* INSY 8311

\* \*\*Branch:\*\* `26237\_ondo\_abessolo\_diamant\_anthony\_assignment5`

\* \*\*Directory:\*\* `Assignment5/`



\---



\## Project Structure



\* `01\_setup\_and\_baseline.sql` - creates `registrar\_log` and `registrar\_log\_seq` if absent, and captures tuition, grade distribution, and object baselines.

\* `02\_reg\_constants\_pkg.sql` - specification for `reg\_constants\_pkg` holding fixed business rule constants.

\* `03\_reg\_util\_pkg.sql` - specification and body for `reg\_util\_pkg` with read-only utility and overloaded helper functions.

\* `04\_registrar\_pkg.sql` - specification and body for `registrar\_pkg` handling enrollment, scoring, GPA updates, audit logging, and session state.

\* `05\_report\_pkg.sql` - specification and body for `report\_pkg` handling tuition totals, student transcripts, and department course reports.

\* `06\_integration\_test.sql` - single-transaction integration test covering scenarios `P1` through `P15` and `ROLLBACK` recovery.

\* `07\_package\_management.sql` - DBA inspection of package status, line counts, `user\_dependencies`, body recompilation, and cleanup of standalone Assignment 4 objects.



\---



\## Package Architecture and Dependencies



The module uses a layered dependency hierarchy so business constants and read-only helpers sit at the foundation without circular references:



1\. \*\*`reg\_constants\_pkg` (specification only):\*\* Defines grade cutoffs (`c\_grade\_a\_min` through `c\_grade\_d\_min`), pass mark (`c\_pass\_mark`), score bounds and rounding step (`c\_score\_min`, `c\_score\_max`, `c\_score\_step`), GPA parameters (`c\_gpa\_divisor`, `c\_gpa\_max`, `c\_min\_gpa\_500\_level`), tuition rate (`c\_tuition\_per\_credit`), active status (`c\_status\_active`), and audit action names. It depends on nothing else.

2\. \*\*`reg\_util\_pkg` (specification and body):\*\* Depends on `reg\_constants\_pkg`. Provides `letter\_grade`, `round\_score`, overloaded `student\_name`, overloaded `seats\_left`, and `format\_rwf` without performing DML.

3\. \*\*`registrar\_pkg` (specification and body):\*\* Depends on `reg\_constants\_pkg` and `reg\_util\_pkg`. Encapsulates enrollment validation, score recording, GPA recalculation, audit logging to `registrar\_log`, and per-session counters/initialization.

4\. \*\*`report\_pkg` (specification and body):\*\* Depends on `reg\_constants\_pkg` and `reg\_util\_pkg`. Computes credit and student tuition and generates formatted transcripts and course reports using cursors and loops.



\---



\## Public vs. Private Routine Design



\* \*\*Public routines in `reg\_util\_pkg`:\*\* `letter\_grade`, `round\_score`, `student\_name(number)`, `student\_name(varchar2, varchar2)`, `seats\_left(number)`, `seats\_left(varchar2)`, and `format\_rwf` are exposed so any caller or SQL statement can format names, check seat availability, round scores, map letter grades, or format RWF amounts consistently.

\* \*\*Public routines in `registrar\_pkg`:\*\* `enroll\_student(number, number, out)`, `enroll\_student(number, varchar2, out)`, `record\_score`, `recalculate\_gpa`, `print\_session\_summary`, and `reset\_session` form the supported registrar API and session control surface.

\* \*\*Private helpers in `registrar\_pkg` body (`can\_enroll`, `is\_500\_level\_course`, `log\_action`):\*\* Kept private inside the package body so external callers cannot bypass eligibility rule ordering (`can\_enroll`) or insert arbitrary audit rows (`log\_action`) directly outside controlled operations, while allowing internal refactoring without breaking callers.

\* \*\*Public routines in `report\_pkg`:\*\* `tuition\_for\_credits`, `tuition\_for\_student`, `student\_transcript`, and `course\_report` expose read-only reporting operations for callers and SQL queries.



\---



\## Integration Test Results (`06\_integration\_test.sql`)



| Test | Scenario | Expected result | Actual result |

| :--- | :--- | :--- | :--- |

| \*\*P1\*\* | Enroll student `1010` in course `103` (`CS202`) | Enrolled message for Jack Anderson in `CS202` (`Fall 2024`); row inserted in `enrollments`; `ENROLL` logged | `P1: Enrolled: Jack Anderson in CS202 (Fall 2024)` |

| \*\*P2\*\* | Duplicate enrollment for student `1001` in `'CS101'` | `Rejected: ALREADY ENROLLED`; `ENROLL\_REJECTED` logged | `P2: Rejected: ALREADY ENROLLED` |

| \*\*P3\*\* | Low GPA student `1016` in 500-level `'CS501'` | `Rejected: GPA TOO LOW`; `ENROLL\_REJECTED` logged | `P3: Rejected: GPA TOO LOW` |

| \*\*P4\*\* | Inactive/suspended student `1049` in course `104` | `Rejected: STUDENT NOT ACTIVE`; `ENROLL\_REJECTED` logged | `P4: Rejected: STUDENT NOT ACTIVE` |

| \*\*P5\*\* | Full course `'ENG101'` for student `1020` | `Rejected: COURSE FULL`; `ENROLL\_REJECTED` logged | `P5: Rejected: COURSE FULL` |

| \*\*P6\*\* | Nonexistent course code `'XX999'` for student `1030` | `Rejected: COURSE NOT FOUND`; `ENROLL\_REJECTED` logged | `P6: Rejected: COURSE NOT FOUND` |

| \*\*P7\*\* | `seats\_left` by course ID (`103`) and code (`'CS202'`) | Matching seat count for `CS202` (`15` after `P1` enrollment) | `P7: seats\_left(103)=15, seats\_left(CS202)=15` |

| \*\*P8\*\* | `record\_score` with `87.3` on `P1` enrollment | Rounded to `87.5`, grade `B`, `'Score saved: 87.5 (B)'`, `SCORE` logged | `P8: Score saved: 87.5 (B)` |

| \*\*P9\*\* | `record\_score` with out-of-range score `105` on enrollment `5` | Rejected (`Rejected: INVALID SCORE` or `ENROLLMENT NOT FOUND` if enrollment `5` absent); `SCORE\_REJECTED` logged | `P9: Rejected: ENROLLMENT NOT FOUND` |

| \*\*P10\*\* | `recalculate\_gpa` for student `1010` | GPA updated from graded enrollments; `old\_gpa` and `new\_gpa` returned; `GPA\_UPDATE` logged | `P10: GPA updated: 2.80 -> 3.50 (old=2.80, new=3.50)` |

| \*\*P11\*\* | `tuition\_for\_student` for `1001` and `1010` | Active credit tuition in RWF (`RWF 2,100,000` for `1001`; `RWF 450,000` for `1010` with `CS202` enrolled) | `P11: 1001=RWF 2,100,000, 1010=RWF 450,000` |

| \*\*P12\*\* | `print\_session\_summary` before reset | Shows session start, semester, and counters (`Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1`) | `Enrolled 1, Rejected 5, Scores saved 1, Scores rejected 1, GPA updates 1` |

| \*\*P13\*\* | `reset\_session` then `print\_session\_summary` | All five session counters reset to `0` | `Enrolled 0, Rejected 0, Scores saved 0, Scores rejected 0, GPA updates 0` |

| \*\*P14\*\* | Call private `registrar\_pkg.can\_enroll(1010, 103)` outside package | Compile-time error `PLS-00302: component 'CAN\_ENROLL' must be declared` | `PLS-00302` component `CAN\_ENROLL` must be declared |

| \*\*P15\*\* | `ROLLBACK` and post-rollback verification | `enrollments` restored to `70` rows; `registrar\_log` has `0` test rows | `ENROLLMENTS\_AFTER\_ROLLBACK = 70`, `REGISTRAR\_LOG\_ROWS\_AFTER\_ROLLBACK = 0` |



\---



\## Answers to README Questions



1\. \*\*Why must `reg\_constants\_pkg` be created before `reg\_util\_pkg`, `registrar\_pkg`, and `report\_pkg`?\*\*

&#x20;  `reg\_constants\_pkg` defines the shared constants (`c\_status\_active`, `c\_score\_step`, `c\_grade\_a\_min`–`c\_grade\_d\_min`, `c\_min\_gpa\_500\_level`, `c\_gpa\_divisor`, `c\_gpa\_max`, `c\_tuition\_per\_credit`, and log action names) referenced during compilation of the other packages. Creating `reg\_constants\_pkg` first avoids missing-identifier or invalid-object compilation errors.



2\. \*\*Why did `SELECT reg\_util\_pkg.format\_rwf(nvl(c.credits, 0) \* reg\_constants\_pkg.c\_tuition\_per\_credit)` fail with `PLS-00221` / `ORA-06553` in SQL, and how was it resolved?\*\*

&#x20;  In Oracle SQL, SQL expressions cannot directly reference PL/SQL package constants (`reg\_constants\_pkg.c\_tuition\_per\_credit`), causing `PLS-00221` / `ORA-06553` when evaluated inside a `SELECT` statement. Inside PL/SQL code (such as `report\_pkg.tuition\_for\_credits`), `reg\_constants\_pkg.c\_tuition\_per\_credit` is used directly, while standalone `SELECT` proof queries pass `nvl(c.credits, 0) \* 150000` into `reg\_util\_pkg.format\_rwf(...)`.



3\. \*\*What happens to session variables in `registrar\_pkg` when a transaction issues `ROLLBACK`?\*\*

&#x20;  `ROLLBACK` undoes SQL DML changes (`INSERT`, `UPDATE`, `DELETE`) on tables and sequences, restoring `enrollments` and `registrar\_log`, but it does \*\*not\*\* roll back PL/SQL package state variables in session memory (`g\_enrolled\_cnt`, `g\_enroll\_rejected\_cnt`, `g\_scores\_saved\_cnt`, `g\_scores\_rejected\_cnt`, `g\_gpa\_updated\_cnt`, `g\_session\_start`, `g\_current\_semester`). Package variables persist for the session until explicitly reset with `registrar\_pkg.reset\_session` or the session ends.



4\. \*\*Why should `COMMIT` and `ROLLBACK` be avoided inside reusable package procedures like `enroll\_student` and `record\_score`?\*\*

&#x20;  Putting `COMMIT` or `ROLLBACK` inside reusable package routines forces premature transaction boundaries and prevents callers from grouping multiple operations into a single atomic transaction or rolling back a test/batch run cleanly. Keeping transaction control in the caller (`06\_integration\_test.sql` or application layer) lets callers compose operations safely and roll back cleanly when needed.



\---



\## Lessons Learned and Challenges



\* \*\*Overloading resolution:\*\* Overloads must differ in parameter count or data types (`student\_name(number)` vs. `student\_name(varchar2, varchar2)`; `seats\_left(number)` vs. `seats\_left(varchar2)`) so calls are unambiguous at compile time.

\* \*\*SQL vs. PL/SQL constant visibility:\*\* Package constants work directly in PL/SQL bodies, whereas `SELECT` queries require numeric literals or PL/SQL wrapper functions.

\* \*\*Safe standalone object retirement:\*\* Checking `user\_dependencies` before dropping old Assignment 4 standalone functions and procedures prevented accidental breakage while leaving all four packages `VALID`.

