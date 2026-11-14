\# PL/SQL Registrar Module — Assignment 4



\*\*Author:\*\* ONDO ABESSOLO Diamant Anthony  

\*\*Student ID:\*\* 26237  

\*\*Course:\*\* PL/SQL Programming (`PLSQL\_2026\_2027\_1\_E`)  

\*\*Database Environment:\*\* Oracle Database (`XEPDB1`)  



\---



\## 1. Module Overview



The \*\*Registrar Module\*\* is a standalone PL/SQL backend system built to automate university student registration, course capacity enforcement, score rounding and grading, GPA recalculation, audit logging, and department-level academic reporting. Every component adheres strictly to business rules \*\*R1 through R9\*\*, ensuring data integrity, modular object reuse, and clean transaction boundaries.



\---



\## 2. Project Organization and Execution Order



All scripts reside inside the `Assignment4/` directory and are numbered sequentially so they compile cleanly on a fresh database without dependency errors:



| Order | Script | Phase | Description |

| :---: | :--- | :---: | :--- |

| 1 | `01\_setup\_and\_baseline.sql` | Phase 0 | Creates `REGISTRAR\_LOG` (with action `CHECK` constraint) and `REGISTRAR\_LOG\_SEQ`, and runs three baseline SQL snapshot queries (capacity overview, GPA discrepancies > 0.5, and ungraded enrollments). |

| 2 | `02\_functions.sql` | Phase 1 | Implements six pure, side-effect-free helper functions: `fn\_round\_score`, `fn\_letter\_grade`, `fn\_seats\_left`, `fn\_student\_name`, `fn\_student\_average`, and `fn\_can\_enroll`. |

| 3 | `03\_procedures.sql` | Phase 2 | Implements core transactional procedures: `pr\_log\_action`, `pr\_round\_score`, `pr\_enroll\_student`, `pr\_record\_score`, and `pr\_recalculate\_gpa`. |

| 4 | `04\_batch\_and\_reports.sql` | Phase 3 | Implements cursor-driven batch processing (`pr\_recalculate\_all\_gpas`) and nested-cursor department reporting (`pr\_course\_report`). |

| 5 | `05\_registration\_day\_test.sql` | Phase 4 | End-to-end Registration Day simulation executing test scenarios \*\*T1–T15\*\* within a single transaction ending in `ROLLBACK` for repeatable verification. |



\---



\## 3. Key Design Decisions



\### Why `fn\_can\_enroll` Returns `VARCHAR2` Instead of `BOOLEAN`

In Oracle Database, `BOOLEAN` is a PL/SQL-only data type and is not supported by the SQL engine (prior to Oracle 23ai native SQL boolean extensions).  

\- \*\*What happens in SQL:\*\* Calling a `BOOLEAN`-returning function inside a `SELECT` statement (e.g., `SELECT fn\_can\_enroll(1010, 103) FROM dual`) fails immediately with `ORA-00902: invalid datatype` / `PLS-00382: expression is of wrong type`.

\- \*\*Why `VARCHAR2` is superior here:\*\* Returning `'OK'` or the exact descriptive rule failure (`'STUDENT NOT FOUND'`, `'STUDENT NOT ACTIVE'`, `'COURSE NOT FOUND'`, `'ALREADY ENROLLED'`, `'COURSE FULL'`, `'GPA TOO LOW'`) allows `fn\_can\_enroll` to be queried directly in SQL for diagnostics while also enabling `pr\_enroll\_student` to pass the exact rejection reason straight into `pr\_log\_action` and the `p\_message` `OUT` parameter without extra conditional mapping.



\### Pure Functions vs. State-Changing Procedures

All functions in `02\_functions.sql` perform zero DML (`INSERT`, `UPDATE`, `DELETE`). Keeping functions strictly read-only guarantees they can be invoked safely inside SQL `SELECT` queries without triggering `ORA-14551: cannot perform a DML operation inside a query`.



\### Strict Object Reuse

Rather than duplicating business rules across multiple blocks, every procedure delegates to existing objects:

\- `fn\_letter\_grade` calls `fn\_round\_score` before evaluating grade thresholds (`R5` and `R6`).

\- `fn\_can\_enroll` calls `fn\_seats\_left` to enforce course capacity (`R3`).

\- `pr\_enroll\_student` calls `fn\_can\_enroll`, `fn\_student\_name`, and `pr\_log\_action`.

\- `pr\_record\_score` delegates rounding to `pr\_round\_score`, grade lookup to `fn\_letter\_grade`, and auditing to `pr\_log\_action`.

\- `pr\_recalculate\_all\_gpas` iterates over Active students and delegates individual updates and logging to `pr\_recalculate\_gpa`.



\### Transaction Control (`Rule R9`)

No `COMMIT` or `ROLLBACK` statements exist inside any function or procedure. Transaction boundaries are controlled exclusively by the calling test harness (`05\_registration\_day\_test.sql`), which executes the entire Registration Day simulation atomically and issues a final `ROLLBACK` so baseline tables (`ENROLLMENTS` at 70 rows and `REGISTRAR\_LOG` at 0 test rows) remain completely untouched between runs.



\---



\## 4. Phase 0 vs. Phase 3 Batch GPA Comparison



In Phase 0, the SQL baseline GPA check identified students whose stored GPA differed from their calculated GPA (`ROUND(LEAST(AVG(score) / 25, 4.00), 2)`) by \*\*more than 0.5\*\*. In Phase 3, `pr\_recalculate\_all\_gpas` was executed twice:

1\. \*\*Default call (`p\_min\_graded => 1`):\*\* Recalculated GPAs for all Active students with at least 1 graded course.

2\. \*\*Named notation call (`p\_min\_graded => 3`):\*\* Restricted recalculation to Active students with at least 3 graded courses.



\*\*Why the numbers differ:\*\* The Phase 0 query only surfaced major discrepancies (`> 0.5` difference) across all students regardless of status or minimum graded course count, whereas `pr\_recalculate\_all\_gpas` filters strictly to `Active` students meeting the `p\_min\_graded` threshold and updates \*any\* non-zero discrepancy (`NVL(old\_gpa, -1) <> new\_gpa`), resulting in a higher count of updated records when `p\_min\_graded = 1` and a smaller subset when `p\_min\_graded = 3`. \*(Include your exact `p\_changed` and `p\_unchanged` counts from your SQL\\\*Plus output in the PDF report).\*



\---



\## 5. Challenges Faced and Lessons Learned



1\. \*\*Compilation Dependency Order (`PLS-00201`):\*\*  

&#x20;  Compiling `03\_procedures.sql` before `02\_functions.sql` initially raised `PLS-00201: identifier 'FN\_CAN\_ENROLL' must be declared`. Organizing the repository with strict numeric prefixes (`01\_` through `05\_`) enforced top-down compilation order so all helper functions exist in the data dictionary before procedures reference them.

2\. \*\*Primary Key Generation on `ENROLLMENTS` (`ORA-01400`):\*\*  

&#x20;  During early enrollment testing, inserting into `ENROLLMENTS` without specifying `enrollment\_id` triggered `ORA-01400: cannot insert NULL into ("ENROLLMENTS"."ENROLLMENT\_ID")` because no auto-increment trigger or sequence was attached to the baseline table. Generating the next ID dynamically via `(SELECT NVL(MAX(enrollment\_id), 0) + 1 FROM enrollments)` resolved the constraint cleanly without hardcoding IDs.

3\. \*\*Exact Interface and Signature Compliance:\*\*  

&#x20;  Ensuring that procedure names (`pr\_record\_score`, `pr\_recalculate\_gpa`, `pr\_course\_report`), parameter modes (`IN`, `OUT`, `IN OUT`), and `%TYPE` anchors matched the specification identically guaranteed seamless interoperability with the Phase 4 integration test harness.

