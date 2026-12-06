# Students: Niyonkuru Aime Theotime

## How to Run
1. Connect to XEPDB1 as lecturer in SQL Developer.
2. Run SET SERVEROUTPUT ON.
3. Run each block with F9, or the whole file with F5.
4. Blocks that modify data end with ROLLBACK, so they are safe to re-run.

## Approach (one or two sentences each, in your own words)

A1(a) - Department summary:
Approach: Left-joined `departments` with `employees` and used a scalar subquery for course counts while grouping by department name and location. Used `NVL` and `ROUND` so departments with zero staff or courses show `0` instead of `NULL` and clean averages.
Learned: Using LEFT JOIN with NVL and a scalar subquery lets departments with zero employees or courses still appear cleanly with zeros instead of NULLs.
Challenges: Keeping GROUP BY aligned with non-aggregated columns and formatting rounded averages required careful column grouping.

A1(b) - Departments over budget:
Approach: Joined `departments` and `employees` by department name, summed salaries per department, and filtered with `HAVING` where total salary exceeded budget.
Learned: Filtering aggregated group totals requires HAVING rather than WHERE because group sums are evaluated after grouping.
Challenges: Matching joined department names accurately ensured only departments exceeding their budget were returned.

B1 - Variables and DBMS_OUTPUT:
Approach: Declared scalar variables and a `BOOLEAN` flag for credits `>= 3`, fetched course `101` via `SELECT INTO`, and mapped the boolean to readable text for `DBMS_OUTPUT`.
Learned: PL/SQL separates BOOLEAN variables from displayable text, so converting conditions to text makes DBMS_OUTPUT readable.
Challenges: Missing the WHERE keyword before course_id = 101 caused a syntax error until fixed.

B2 - SELECT INTO with %TYPE:
Approach: Anchored local variables to `courses` columns using `%TYPE`, fetched course `110`, printed its details, and checked if `max_students <= 25`.
Learned: Anchoring variable types with %TYPE keeps PL/SQL declarations automatically aligned with table column definitions.
Challenges: Checking seat capacity thresholds required accurate comparison logic against max_students.

B3 - %ROWTYPE and Date Calculation:
Approach: Loaded employee `22` into an `employees%ROWTYPE` record and used `EXTRACT` and `MONTHS_BETWEEN` to compute hire year and completed years of service.
Learned: Using %ROWTYPE loads an entire row into one record variable, and MONTHS_BETWEEN helps calculate service duration from hire_date.
Challenges: Extracting the year and truncating months into years needed proper date functions to avoid decimal age clutter.

C1 - Employee Commission Checker:
Approach: Fetched employee `1` into `%ROWTYPE`, evaluated salary and commission tiers with `IF-ELSIF-ELSE`, and computed total potential earnings using `NVL`.
Learned: Chained IF-ELSIF-ELSE checks handle mutually exclusive salary and commission tiers cleanly, while NVL prevents NULL commission math issues.
Challenges: Ordering conditions carefully prevented overlapping salary and commission cases from firing out of order.

C2 - Course Availability Check:
Approach: Queried course `103` capacity and counted enrollments in `enrollments`, then classified seat availability using percentage thresholds.
Learned: Combining a course capacity lookup with a COUNT(*) enrollment check lets conditional logic classify seat availability accurately.
Challenges: Comparing enrolled counts against percentage thresholds required exact boundary operators (<, <=, and <).

C3 - Student Age Check:
Approach: Loaded student `1020` into `%ROWTYPE`, calculated age from `date_of_birth`, and checked both age brackets and enrollment year.
Learned: Calculating age from date_of_birth and extracting the enrollment year supports clean cohort and eligibility checks.
Challenges: Case-insensitive typos like dBMS_OUTPUT had to be corrected so the block compiled cleanly.

D1 - Score to Grade Conversion:
Approach: Selected `score` and `grade` for `enrollment_id = 5`, converted the score to a grade with a searched `CASE`, and compared it against the stored grade.
Learned: Searched CASE statements evaluate range conditions top-to-bottom and let us compare computed grades against stored grades.
Challenges: Handling NULL scores and missing semicolons/colons during drafting was key to clean execution.

D2 - Department Building Codes:
Approach: Fetched `Computer Science` into `%ROWTYPE`, matched building codes with a simple `CASE`, and evaluated budget status with a searched `CASE` expression.
Learned: Simple CASE matches exact department names to building codes, while searched CASE expressions evaluate numeric budget ranges.
Challenges: Providing an ELSE fallback ensured unexpected departments or budgets still received a valid label.

D3 - Job Title Rank:
Approach: Loaded employee `14` into `%ROWTYPE`, assigned rank and title using `CASE` with `LIKE` patterns, and checked rank and salary for promotion eligibility.
Learned: Searched CASE with LIKE patterns groups varied job titles into ranks before combining rank and salary checks for promotion eligibility.
Challenges: Grouping multiple title keywords with OR inside WHEN conditions required careful parentheses and syntax checks.

E1 - Basic LOOP - Tuition Fee Calculator:
Approach: Looped from `course_id = 101` upward, accumulating credits and tuition at `150,000` RWF per credit until reaching at least `15` credits.
Learned: A basic LOOP with EXIT WHEN can accumulate credits and RWF tuition incrementally across course IDs.
Challenges: Wrapping SELECT INTO in an inner block with WHEN NO_DATA_FOUND THEN NULL prevented missing course IDs from aborting the loop.

E2 - WHILE Loop - Department Salary Report:
Approach: Opened explicit cursor `c_emp` for `Computer Science`, primed the first `FETCH`, looped while `c_emp%FOUND` to track totals, salary bands, and top earner, then closed the cursor.
Learned: An explicit cursor with OPEN, FETCH, WHILE cursor%FOUND, and CLOSE tracks totals, counts, and highest earners row by row.
Challenges: Performing an initial FETCH before the WHILE loop and priming subsequent fetches inside the loop avoided duplicate or missed rows.

E3 - FOR Loop - Academic Performance Table:
Approach: Iterated `v_id` across `1001..1010` with a `FOR` loop, fetched student GPA and enrollment count, and tallied honors and course load categories.
Learned: A numeric FOR loop over student IDs simplifies iterating ranges while tallying GPA honors and course load categories.
Challenges: Handling missing student IDs inside the loop with NO_DATA_FOUND kept the summary counts accurate across IDs 1001..1010.

F1 - Combined Challenge - Employee Profile Report:
Approach: Loaded employee `5` into `%ROWTYPE`, computed service status, pay grade, and raise eligibility, and looped over department colleagues via cursor `c_dept_emp` for comparison stats.
Learned: Combining %ROWTYPE, conditional grading, raise rules, and a cursor loop over department colleagues builds a complete staff summary.
Challenges: Fixing stray syntax/missing semicolons and sizing TO_CHAR format masks prevented formatting overflow or compilation errors.

G1 - Plain SQL Department Salary Report:
Approach: Used CTEs with `MAX(salary) OVER ()` and `LISTAGG` on `Computer Science` employees to compute headcount, salary totals, averages, salary tiers, and top earners in one query.
Learned: CTEs with window functions (MAX() OVER ()) and LISTAGG aggregate department metrics and tied top earners without row-by-row loops.
Challenges: Avoiding ORA-00937 from unaggregated columns in outer/subquery SELECT lists required proper CTEs and outer aggregates[cite: 2, 3, 4, 5, 6, 7, 8].