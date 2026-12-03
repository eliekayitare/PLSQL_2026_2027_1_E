README.md 



How the triggers work together



* all triggers use trg\_support\_pkg package to raise errors. this ensures that there is no trigger hardcores error numbers and every error message follows the same format.
* when an insert happens on the enrollments table, the triggers fire in this order:



1. trg\_enrollments\_maintenance (BEFORE STATEMENT): Checks if maintenance mode is on. If it is then whole statement gets blocked.
2. trg\_enrollments\_before\_insert (BEFORE ROW): Sets the default enrollment date and status and also checks if the student is 'Active' 
3. trg\_enrollments\_score (BEFORE ROW): Validates the score (0-100), rounds it, and calculates the correct letter grade 
4. trg\_enrollments\_audit (AFTER ROW): Saves a record of the insert into the ENROLLMENT\_AUDIT table
5. trg\_enrollments\_capacity (AFTER STATEMENT): Checks if this insert caused the course to exceed its maximum capacity if it happens then it throws an error and undoes the insert.



Design decision



* Statement-level for maintenance mode : it applies to the entire SQl statement. it fires once before any rows are touched.
* row-level for data validation: rules that depend on specific data being entered must be row-level triggers.



Questions



Phase 0 



* grade mismatch : 13 rows, capacity check : 0 rows, formatting check : 0 rows



Phase 3



* I tested it using the insert...select statement and got the error ORA-04091(enrollments is mutating).
* it happened because a row-level trigger is not allowed to query the table that it is actively being modified.
* I moved the check capacity to an after statement trigger because this trigger fires exactly once after the entire insert statement is finished, the table is  no longr mutating then it counts the active enrollments.



Phase 5



* the alter trigger is a DDL statement in oracle, running a DDL statement automatically commit any uncommitted changes in your session. this is why the trigger management is kept completely out of the go-live test and if an alter trigger command was included in the go-live test, it would permanently commit all the test inserts and updates and the rollback at the end would be useless;
* the check for R3, R4, and R11 in registrar\_pkg are redundant. I choose to keep them because the package provide a more user friendly error message before the insert is even attempted, while triggers act as a final part for anyone bypassing the package with the SQL.



Reasons why some of the actual results don't match the expected results



* G1 : expected 71 row updated qnd I got 66 my data had 66 graded enrollments
* G17 : expected 73 I got 68 (66 from G1, 1update from G7cascade and 1 update from G12)
* G18 : expected 75 enrollments and I got 70 because my database has 70 enrollments due to some enrollments 5 of them deleted from a previous assignment.



Challenges and lessons



* the most challenging part was the mutating table but I learned from it. I learned that row-level triggers can not query their own table without causing ORA-04091.





