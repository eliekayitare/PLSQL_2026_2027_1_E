Author  : Hirwa Imanzi Kelly | ID: 29567
PL/SQL Assignment4 

Why fn_can_enroll Returns VARCHAR2


1.Granular Error Handling: fn_can_enroll must return specific failure messages (e.g., 'STUDENT NOT FOUND', 'COURSE FULL') or 'OK', whereas a BOOLEAN data type is limited to TRUE, FALSE, or NULL

2.SQL Compatibility: BOOLEAN is strictly a PL/SQL-only type. Attempting to use a BOOLEAN function inside a standard SQL SELECT statement causes a compilation error, violating the Phase 1 requirement that helper functions must be callable directly from SQL

Invalid Procedure: When a script fails to compile because a table or sequence is missing, Oracle doesn't throw it away—it saves a broken placeholder and marks it as INVALID.
USER_ERRORS: The compiler log tells you why it broke (e.g., pointing out that the table or view doesn't exist yet).
Why %TYPE Fails: PL/SQL validates column types against actual tables at compile time. Since your assignment instructions require using %TYPE anchors, the underlying database tables have to be there first, otherwise the compiler can't check the data type and aborts.