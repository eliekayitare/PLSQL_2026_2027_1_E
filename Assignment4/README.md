Author  : Hirwa Imanzi Kelly | ID: 29567
PL/SQL Assignment4 

Why fn_can_enroll Returns VARCHAR2

PHASE0
1.Granular Error Handling: fn_can_enroll must return specific failure messages (e.g., 'STUDENT NOT FOUND', 'COURSE FULL') or 'OK', whereas a BOOLEAN data type is limited to TRUE, FALSE, or NULL

2.SQL Compatibility: BOOLEAN is strictly a PL/SQL-only type. Attempting to use a BOOLEAN function inside a standard SQL SELECT statement causes a compilation error, violating the Phase 1 requirement that helper functions must be callable directly from SQL
PHASE1
Invalid Procedure: When a script fails to compile because a table or sequence is missing, Oracle doesn't throw it away—it saves a broken placeholder and marks it as INVALID.
USER_ERRORS: The compiler log tells you why it broke (e.g., pointing out that the table or view doesn't exist yet).
Why %TYPE Fails: PL/SQL validates column types against actual tables at compile time. Since your assignment instructions require using %TYPE anchors, the underlying database tables have to be there first, otherwise the compiler can't check the data type and aborts.

PHASE2
A.The data has a few stored grades that don’t follow R6 (for example, student 1008’s 78.5 in course 101 is stored as ‘B’, while R6 gives ‘C’). The report counts grades from the score through fn_letter_grade, so its distribution can differ from the stored grade column. The reason is 1.Legacy Manual Entry Errors: Before the new module was built, the Registrar's Office managed grades by hand using direct INSERT and UPDATE statements, which led to human errors and inconsistencies where stored letter grades violated Rule R6 (such as saving a 78.5 score as a 'B' instead of a 'C').
2.Dynamic Calculation on the Fly: The new report calculates grade distributions programmatically using fn_letter_grade based directly on the numeric scores. This ensures strict, automated compliance with Rule R6, bypassing the flawed or outdated manual values stored in the database's grade column.

B.Because p_min_graded has a default but the OUT parameters come after it, you can only skip it by naming the later parameters. That’s a good example of positional versus named notation.

PHASE3
Phase 0 check: differ_over_0_5 is 1. Your Phase 0.2(b) query should say 1 row selected, so look at its output to confirm. I expect that row to be student 1050, whose stored GPA is 3.0 while the R7 value from the 90.5 score is 3.62.
Batch: changed=50, unchanged=0, which matches differ_at_all = 50 and identical = 0.