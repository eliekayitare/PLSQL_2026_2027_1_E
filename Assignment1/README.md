# SQL Mastery_README

## How to run these Queries

### prerequisites
- Oracle Database(XEPDB1) set up with the schema: Students, Courses, Enrollments, Employees, Departments(50 students, 15 courses, 75 enrollments, 40 employees, 6 departments )
- Oracle SQL Developer installed 
- A working database connection to XEPDB1 as the lecturer user

### Steps
1. Open SQL developer and in the connections panel on the left, locate the existing connection to XEPDB1(e.g.lecturer) double click it to connect 
enter password if prompted.
2. Open a new SQL worksheet.
3. Open file 20251SEN078_Niyonkuru_Aime_Theotime_Assignment1.sql 
4. Each query is preceded by a comment (e.g.--A1:..) explaining what it does and which task it answer
5. To run a single query, highlight/select the query's line and press F9 for entire file press F5 or click run script(F5) above worksheet
6. Queries are organized in order:
section A(Filtering, sorting and expressions)
section B(Aggregation and grouping)
section C(joins)
section D(subqueries)
section E(DDL/DML)
section F(Bonus)
7. Note on section E: E1 (Alter Table) and E4 (CREATE VIEW) only need to be run once running again them again will raise an "already exists" error
since the column/view will already be present. E2(update) should also only be run once, since re-running it applies the5% raise again. E3 includes
a select to preview affected rows before the delete, run the select first to review the rows , then run the delete. 	 
 


