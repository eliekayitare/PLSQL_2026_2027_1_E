## 1. OVERVIEW
This repository contains the SQL scripts, testing documentation, and verification results (screenshots demonstrating successful query execution) for Assignment 1. The assignment involved setting up an Oracle Database environment, configuring the sample relational schema (comprising Students, Courses, Enrollments, Employees, and Departments), and executing relational queries across filtering, aggregation, table joins, subqueries, and DDL/DML operations.

## 2. ENVIRONMENT SETUP
* **Schema Initialization:** Executed the provided setup/configuration script to initialize tables and populate sample records for:
  * STUDENTS
  * COURSES
  * ENROLLMENTS
  * EMPLOYEES
  * DEPARTMENTS

## 3. QUERY EXECUTION WORKFLOW
The following steps were performed to execute the SQL scripts and verify all relational queries within Oracle SQL Developer:

1. **Established Database Connection**
   * Configured and verified a local database connection in **Oracle SQL Developer** using standard connection parameters (Hostname: ;'localhost', Port: 1521, configured SID/Service Name).

2. **Initialized Schema & Seeded Data**
   * Executed the script to perform batch creation of tables and populate initial records.
   * Verified table creation across all five core entities ('STUDENTS', 'COURSES', 'ENROLLMENTS', 'EMPLOYEES', 'DEPARTMENTS') within the Connections navigator pane.

3. **Executed Relational Queries**
   * Executed individual query blocks to review outputs in the **Query Result** panel.
   * Ran multi-statement sections to output formatted results to the **Script Output** console.

4. **Executed & Validated DDL / DML Operations**
   * Performed structural modifications ('ALTER TABLE') and data manipulation tasks ('UPDATE', 'DELETE'), confirming execution status via DBMS response messages (e.g., *Table altered*, *1 row inserted*).
   * Issued explicit 'COMMIT;' commands after DML queries to persist state changes across sessions.

5. **Captured Verification Artifacts**
   * Captured screenshots of successful query results and execution logs to serve as proof of completion and correctness.(there also included in the assignment document)

## 4. CHALLENGES FACED
Setting up and configuring the local Oracle Database environment presented a few initial hurdles. Establishing a reliable connection between Oracle SQL Developer and the local database instance was challenging due to persistent connection failures and `ORA-12541: TNS:no listener` errors during initial startup. Additionally, managing the execution scope of the database setup scripts required careful attention, as running multi-statement initialization scripts repeatedly often resulted in duplicate object errors when schema tables or constraints already existed.

### Challenge 1: Foreign Key Schema Mismatches (`ORA-00904: invalid identifier`)
In Section B Question 1 (calculating average employee salary per department), attempting an explicit join between 'EMPLOYEES' and 'DEPARTMENTS' using 'ON e.department_id = d.department_id' caused an invalid identifier error.

Reviewing the schema structure revealed that 'EMPLOYEES' does not use a surrogate integer key for departments; instead, it references departments directly by name ($EMPLOYEES.DEPARTMENT \rightarrow DEPARTMENTS.DEPARTMENT\_NAME$). The join condition was updated to match on the string attribute:
```sql
ON e.department = d.department_name
```

### Challenge 2: DDL Inline Foreign Key Syntax
In Section E Question 1 (adding the 'advisor_id' column to 'STUDENTS'), running:
```sql
ALTER TABLE students ADD advisor_id NUMBER CONSTRAINT fk_advisor FOREIGN KEY (advisor_id) REFERENCES employees(employee_id);
```
threw a syntax error. In Oracle SQL's 'ALTER TABLE ADD' clause, inline column-level definitions do not accept the redundant 'FOREIGN KEY' keywords. The statement was revised to use standard inline reference syntax:
sql
ALTER TABLE students ADD advisor_id NUMBER CONSTRAINT fk_students_advisor REFERENCES employees(employee_id);
```

### Challenge 3: DDL Transaction Persistence (`ORA-01430`)
Re-executing corrected DDL scripts after a partial constraint failure triggered `ORA-01430: column being added already exists in table`.

Unlike DML statements, DDL commands in Oracle trigger an implicit `COMMIT`. Because the column addition succeeded before the constraint validation failed, the column remained in the schema. A cleanup statement was executed prior to re-testing the final combined DDL command:
```sql
ALTER TABLE students DROP COLUMN advisor_id;
```
#### 5. CONCLUSION

Through completing this assignment, a fully functioning Oracle Database environment was established, populated, and successfully queried. Addressing technical hurdles such as connection setup errors, schema-driven join mismatches, and specific DDL syntax requirements deepened practical understanding of Oracle SQL semantics and transaction behavior. All relational queries across filtering, aggregations, joins, subqueries, and DDL/DML modifications were executed, verified, and documented with output artifacts.