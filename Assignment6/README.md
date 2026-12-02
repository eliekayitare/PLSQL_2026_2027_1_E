# Assignment 6: 

**Student:** Muhirwa Cyusa Brillant  
**Student ID:** 29609  
**Course:** PL/SQL  

## Phase 0 – SQL Baseline Results

Phase 0 established the baseline results used to verify the registrar packages later in the assignment. Three plain SQL queries were executed before implementing the packages.

Query 1: Grade mismatches	13 rows
Query 2: Courses exceeding capacity	0 rows
Query 3: Student formatting problems	0 rows




## Phase 3 – Mutating-Table Error and Statement-Level Trigger

### Initial attempt

The first attempt placed the course-capacity check for rule R4 inside the row-level trigger `trg_enrollments_before_insert`. The trigger attempted to query the `ENROLLMENTS` table to count active enrollments while an `INSERT ... SELECT` statement was inserting multiple rows into that same table.

### Error encountered

Oracle can raise the error:

`ORA-04091: table ENROLLMENTS is mutating, trigger/function may not see it`
The following screenshot shows the ORA-04091 errorobtained when testing the capacity check inside a row-level trigger.
![Mutating Table Error](screenshots/question1_mutating_error.png)
### Explanation of the error

A mutating-table error occurs when a row-level trigger attempts to query or modify a table that is currently being changed by the triggering SQL statement. During a multi-row `INSERT ... SELECT`, Oracle processes multiple rows as part of one statement. While the row-level trigger is executing, the `ENROLLMENTS` table is considered to be mutating, so Oracle prevents the trigger from querying it in a way that could produce inconsistent results.

The problem is not that `INSERT ... SELECT` is invalid. The problem is that the row-level trigger tries to inspect the same table while the statement is still changing it.

### Why the statement-level trigger solves the problem

A statement-level trigger executes once for the entire SQL statement rather than once for every affected row. An appropriate statement-level trigger can perform the capacity check after the insert statement has finished processing its rows. At that point, it can query the resulting enrollment counts without encountering the same row-level mutating-table restriction.

This approach also allows the trigger to evaluate the combined effect of a multi-row insert instead of checking each row independently. It can then reject the statement if the number of active enrollments exceeds the course capacity.

Therefore, moving the capacity check to an appropriate statement-level trigger solves the mutating-table problem while preserving the capacity rule.

## Phase 5 – Redundant Checks in `registrar_pkg`

Now that database triggers enforce rules R3, R4, and R11, some checks inside `registrar_pkg` may duplicate validation already performed by the database.

### Which checks are redundant?

The package checks corresponding to rules R3, R4, and R11 overlap with the trigger-enforced rules. The exact checks should be identified by matching those rule numbers to the validation logic in the package and the trigger definitions.

For example, if R4 is the course-capacity rule in this assignment, the package's separate query that counts active enrollments and compares the count with `MAX_STUDENTS` duplicates the trigger's capacity validation.

### Would I remove or keep the checks?

I would generally **keep the package-level checks while retaining the triggers as the final database-level protection**, provided both layers are implemented consistently.

The package checks can reject an invalid request before attempting the insert and return a meaningful message to the application or registrar. They can also preserve the expected order of business-rule checks and support session summaries or logging. The triggers protect the database even when someone executes direct SQL instead of calling the package.

However, duplicated validation must be maintained carefully. If the package checks a rule and the database triggers enforce the same rule, their definitions and error behavior should remain consistent. The trigger must not be treated as unnecessary simply because the package already performs a check.

Keeping both layers therefore provides user-friendly validation in the package and a final safeguard at the database level.

## Why Trigger Management Is Kept Out of the Go-Live Test Script

`ALTER TRIGGER` is a Data Definition Language (DDL) statement. DDL statements change database objects or their definitions, rather than simply modifying table rows.

In Oracle, DDL statements generally cause an implicit commit before execution and, when successful, another implicit commit afterward. Consequently, executing `ALTER TRIGGER ... DISABLE` can commit pending, unrelated DML changes in the session. A later `ROLLBACK` cannot undo those committed changes.

For this reason, trigger management is kept in a separate administrative script rather than the Go-Live test script. The Go-Live test should focus on testing business rules within a controlled transaction and rolling back its test data. The separate trigger-management script can disable a trigger for a specific diagnostic test, verify the result, roll back the DML, and re-enable the trigger.

Separating these responsibilities reduces the risk of accidentally committing test data, leaving a trigger disabled, or interfering with other tests. The administrator should also verify that the trigger is enabled again after the diagnostic test.


