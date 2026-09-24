Assignment1: SQL Mastery

Names:IRADUKUNDA Pacifique
Student_id: 29752
Database:Oracle XEPDB1

Prerequisites

-Oracle Database XE installed with XEPDB1 pluggable database.
-SQL Developer Installed.
-The assignment database schema already created.
-The table STUDENTS,COURSES,ENROLLMENTS,EMPLOYEES, and DEPARTMENTS available.

Steps to Run

1.open Oracle SQL Developer.
2.Connect as the lecturer user(password:AUCA2025) using school connection.
3.In sql developer open assignment1 folder
4.open SQL file:
        29752_pacifique_iradukunda_assignment1.sql
5.Confirm the school connection is selected befoRe running any queries.
6.Run the entire script from section A to Section F.
7.For Section E(DML), the script includes the select checks before the DELETE so you can see which rows are affected.


Notes 

-E1(ALTER TABLE) and E4(Create View) can re-run only if you drop the column/view first before re-running.
-Dropping column : ALTER TABLE students DROP COLUMN advisor_id;
-Dropping view :  DROP VIEW honor_roll;
-To verify if the view was created :  DROP VIEW honor_roll;
