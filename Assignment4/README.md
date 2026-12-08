\# INSY 8311 – Assignment 4: The AUCA Registrar Module



\*\*Student Name:\*\* Bintou Adam Abakar  

\*\*Student ID:\*\* 28878  

\*\*Branch:\*\* `28878\_bintou\_adam\_abakar\_assignment4`  

\*\*Database:\*\* Oracle 21c XE (`XEPDB1`)  



\---



\## 1. Module Organization



All scripts are stored inside the `Assignment4/` folder and execute sequentially on a clean database schema (`STUDENTS`, `COURSES`, `ENROLLMENTS`, `EMPLOYEES`, `DEPARTMENTS`):



1\. \*\*`01\_setup\_and\_baseline.sql` (Phase 0):\*\* Creates `REGISTRAR\_LOG\_SEQ` and the `REGISTRAR\_LOG` audit table with a `CHECK` constraint on `action`, then runs three baseline SQL queries (course capacity overview, GPA discrepancy check > 0.5, and students waiting for grades).

2\. \*\*`02\_functions.sql` (Phase 1):\*\* Creates five standalone read-only functions (`fn\_letter\_grade`, `fn\_student\_name`, `fn\_seats\_left`, `fn\_student\_average`, and `fn\_can\_enroll`) and verifies them inside a `SELECT` query.

3\. \*\*`03\_procedures.sql` (Phase 2):\*\* Creates five standalone core procedures (`pr\_log\_action`, `pr\_round\_score`, `pr\_enroll\_student`, `pr\_record\_score`, and `pr\_recalculate\_gpa`) enforcing rules R1–R9 without internal `COMMIT` or `ROLLBACK`.

4\. \*\*`04\_batch\_and\_reports.sql` (Phase 3):\*\* Creates batch processing and reporting procedures (`pr\_recalculate\_all\_gpas` using a cursor `FOR` loop, and `pr\_course\_report` using an explicit outer cursor and parameterized inner cursor).

5\. \*\*`05\_registration\_day\_test.sql` (Phase 4):\*\* Runs an end-to-end integration test (`T1`–`T15`) inside a single transaction and ends with `ROLLBACK` to restore the original database state (75 enrollments and 0 test log rows).



\---



\## 2. Design Decisions



\### Why `fn\_can\_enroll` returns `VARCHAR2` instead of `BOOLEAN`

\* \*\*Diagnostic clarity:\*\* A `BOOLEAN` value (`TRUE`/`FALSE`) only indicates whether an enrollment is permitted, whereas `VARCHAR2` returns `'OK'` or the exact first failing business rule (`'STUDENT NOT FOUND'`, `'STUDENT NOT ACTIVE'`, `'COURSE NOT FOUND'`, `'ALREADY ENROLLED'`, `'COURSE FULL'`, `'GPA TOO LOW'`). This allows `pr\_enroll\_student` to directly log and report the specific rejection reason without duplicating validation checks.

\* \*\*SQL compatibility:\*\* Standard Oracle SQL (`SELECT` statements) does not support the PL/SQL `BOOLEAN` data type. Calling a `BOOLEAN`-returning function inside a `SELECT` query raises an Oracle compilation/runtime error (`ORA-00902: invalid datatype` / `ORA-06552: PL/SQL: Statement ignored`), preventing the function from being tested or queried directly in SQL.



\### Transaction Control \& Reusability

\* \*\*Rule R9 compliance:\*\* None of the functions or procedures issue `COMMIT` or `ROLLBACK`, leaving transaction control entirely to the caller (as demonstrated in `05\_registration\_day\_test.sql`).

\* \*\*Object reuse:\*\* `fn\_can\_enroll` calls `fn\_seats\_left`; `pr\_enroll\_student` calls `fn\_can\_enroll`, `fn\_student\_name`, and `pr\_log\_action`; `pr\_record\_score` calls `pr\_round\_score`, `fn\_letter\_grade`, and `pr\_log\_action`; and `pr\_recalculate\_gpa` calls `fn\_student\_average` and `pr\_log\_action`.



\---



\## 3. Baseline vs. Batch GPA Comparison



\* \*\*Phase 0 Baseline:\*\*

&#x20; \* Capacity overview returned `\[X]` courses ordered by fill rate.

&#x20; \* GPA check (> 0.5 difference between stored GPA and R7 GPA) identified `\[X]` students.

&#x20; \* Waiting for grades (`EXISTS` subquery) identified `\[X]` students with ungraded enrollments.

\* \*\*Phase 3 `pr\_recalculate\_all\_gpas` Comparison:\*\*

&#x20; \* With default (`p\_min\_graded = 1`): `\[X]` GPAs changed and `\[X]` remained unchanged.

&#x20; \* With named notation (`p\_min\_graded => 3`): `\[X]` GPAs changed and `\[X]` remained unchanged (fewer students qualify because only those with at least 3 graded courses are evaluated).

&#x20; \* The changed count matches/explains the Phase 0 GPA discrepancy query once small rounding differences ($\\le 0.5$) are also updated by `pr\_recalculate\_gpa`.



\---



\## 4. Challenges \& Lessons Learned



\* \*\*Challenges:\*\* Keeping strict validation order in `fn\_can\_enroll` so non-existent students/courses are caught before capacity or GPA checks, and handling `NO\_DATA\_FOUND` cleanly in `pr\_record\_score` before validating score bounds while logging both the `STUDENT\_ID` and `COURSE\_ID` when an enrollment exists.

\* \*\*Lessons Learned:\*\* Separating read-only validation functions from state-changing procedures makes the module testable directly from SQL, and wrapping integration tests in a single transaction ending with `ROLLBACK` ensures repeatable verification without corrupting baseline tables.

