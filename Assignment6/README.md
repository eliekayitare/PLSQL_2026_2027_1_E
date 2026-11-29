\# INSY 8311: Guarding the Registrar Data (Assignment 6)



\*\*Author:\*\* ONDO ABESSOLO Diamant Anthony (ID: 26237)  

\*\*Course:\*\* INSY 8311 (PL/SQL Database Programming)  

\*\*Branch:\*\* `26237\_ondo\_abessolo\_diamant\_anthony\_assignment6`



\---



\## How the Triggers Fit Together



Instead of relying only on application code to keep registrar records clean, this assignment enforces business rules right inside Oracle using packages and database triggers. A shared support package (`trg\_support\_pkg`) holds the custom error constants (`-20101` through `-20109`), error-raising helper, and maintenance mode state, while `reg\_util\_pkg` handles score rounding and letter grades, and `report\_pkg` formats audit history.



\### Validation Triggers (`03\_validation\_triggers.sql`)



\* `trg\_students\_validate` (`BEFORE` row trigger on `STUDENTS` for `INSERT OR UPDATE`, Rule R1): Cleans up whitespace and casing on names (`INITCAP`) and emails (`LOWER`), sets a default status of `'Active'` when omitted, checks that emails contain `@` and a dot after `@`, verifies allowed student statuses, and raises `-20101` on invalid input.

\* `trg\_enrollments\_before\_insert` (`BEFORE` row trigger on `ENROLLMENTS` for `INSERT`, Rules R2, R3, R11): Defaults missing dates to `SYSDATE` and status to `'Active'`, blocks enrollments for non-active students (`-20102`), and checks that students enrolling in 500-level courses hold a GPA of at least `3.0` (`-20109`).

\* `trg\_enrollments\_score` (`BEFORE` row trigger on `ENROLLMENTS` for `INSERT OR UPDATE OF score, grade`, Rules R5, R6): Stops direct changes to `grade` when `score` is not being updated (`-20105`), rejects scores outside `0` to `100` (`-20104`), and updates `:NEW.score` and `:NEW.grade` using `reg\_util\_pkg`.

\* `trg\_courses\_protect` (`BEFORE` row trigger on `COURSES` for `DELETE OR UPDATE OF max\_students`, Rule R9): Prevents deleting a course that already has enrollment records (`-20106`) and blocks lowering `max\_students` below the current number of active enrollments (`-20107`).



\### Audit, Cascade, and Statement Triggers (`04\_audit\_cascade\_triggers.sql`)



\* `trg\_enrollments\_audit` (`AFTER` row trigger on `ENROLLMENTS` for `INSERT OR UPDATE OR DELETE`, Rule R7): Records every insert (`I`), update (`U`), and delete (`D`) into `ENROLLMENT\_AUDIT` with old and new status, score, and grade values, plus `USER` and `SYSTIMESTAMP`.

\* `trg\_students\_status\_cascade` (`AFTER` row trigger on `STUDENTS` for `UPDATE OF status` with a `WHEN` clause, Rule R8): When an `'Active'` student moves to another status, sets their active enrollments to `'Dropped'` and prints how many rows changed via `SQL%ROWCOUNT`.

\* `trg\_enrollments\_capacity` (`AFTER` statement trigger on `ENROLLMENTS` for `INSERT OR UPDATE OF status`, Rule R4): Uses a single `GROUP BY` and `HAVING` check after DML runs to catch any course whose active enrollment count exceeds `max\_students`, raising `-20103`.

\* `trg\_enrollments\_maintenance` (`BEFORE` statement trigger on `ENROLLMENTS` for `INSERT OR UPDATE OR DELETE`, Rule R10): Checks maintenance mode once before the statement runs and raises `-20108` if DML is blocked.



\### Firing Order for an `INSERT` on `ENROLLMENTS`



1\. `trg\_enrollments\_maintenance` (`BEFORE` statement): Rejects the statement immediately if maintenance mode is turned on.

2\. `trg\_enrollments\_before\_insert` (`BEFORE` row): Sets default date and status values, verifies the student is `'Active'`, and checks the 500-level GPA requirement.

3\. `trg\_enrollments\_score` (`BEFORE` row): Checks score bounds (`0` to `100`), blocks direct grade edits, and calculates rounded score and letter grade.

4\. `trg\_enrollments\_audit` (`AFTER` row): Writes the `'I'` audit row into `ENROLLMENT\_AUDIT`.

5\. `trg\_enrollments\_capacity` (`AFTER` statement): Checks course seat limits across affected courses after row changes are applied.



\---



\## Design Decisions, Challenges, and Lessons Learned



Putting all custom error codes into `trg\_support\_pkg` saved a lot of repetition and kept error numbers consistent across triggers and test scripts. Another key choice was keeping the capacity check at the `AFTER` statement level rather than inside a row-level trigger, which avoids mutating-table errors during multi-row inserts.



Working with the actual database data also taught a practical lesson: the test dataset had `66` graded enrollments and `70` total enrollments rather than `71` and `75`, so updating G1's expected row count to `66` and picking a non-`'A'` grade row for G14 made the test suite match the real data cleanly. Wrapping the test suite in a single transaction and ending with `ROLLBACK` kept the database untouched after verification.



\### Baseline Counts



\* \*\*Grade mismatches (`score IS NOT NULL` vs. expected grade):\*\* `13` rows before and after rollback.

\* \*\*Courses over capacity (`active\_enrollments > max\_students`):\*\* `0` rows before and after rollback.

\* \*\*Student name and email formatting mismatches:\*\* `0` rows before and after rollback.



\---



\## Answers to the Three Assignment Questions



\### 1. What happens when a capacity check is placed inside a row-level trigger during `INSERT ... SELECT`?



If a row-level trigger on `ENROLLMENTS` queries `ENROLLMENTS` while a multi-row `INSERT ... SELECT` on `ENROLLMENTS` is running, Oracle raises `ORA-04091` (mutating table error) because the table is in the middle of being modified and row-level state is not yet settled. Running the capacity check in an `AFTER` statement trigger (`trg\_enrollments\_capacity`) avoids this because statement triggers run after row processing completes and can safely aggregate rows with `GROUP BY` and `HAVING`.



\### 2. Why is `ALTER TRIGGER` not placed inside the go-live test transaction block?



`ALTER TRIGGER` is a DDL statement, and DDL in Oracle causes an implicit commit. Putting `ALTER TRIGGER` inside the go-live test block before `ROLLBACK` would commit test changes early and break transaction rollback. Keeping trigger enable/disable steps in `07\_trigger\_management.sql` keeps the go-live rollback clean.



\### 3. Which checks in `registrar\_pkg` overlap with R3, R4, and R11, and should they be kept or removed?



In Assignment 5, `registrar\_pkg` checked student status, course capacity, and graduate or 500-level eligibility in procedural code before or during operations, which overlaps with rules R3, R4, and R11 now enforced by triggers. Keeping the triggers ensures those rules cannot be bypassed by direct SQL or external tools, while removing duplicate validation logic from `registrar\_pkg` (or keeping only clean error handling around DML calls) prevents rule logic from going out of sync in two places.

