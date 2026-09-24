Assignment 1: SQL Mastery — How to Run

Names: Pacifique Iradukunda
Student_ID 29752
Database Oracle XEPDB1 (lecturer schema)

Prerequisites
-Oracle Database XE installed with the XEPDB1 pluggable database.
-SQL Developer installed.
-The assignment schema already created.
-Tables STUDENTS, COURSES, ENROLLMENTS, EMPLOYEES, and DEPARTMENTS available.

Steps to Run
1.Open Oracle SQL Developer.
2.Connect as the lecturer user using the credentials from the install/config guide
   (school connection).
3.Open the Assignment1 folder from the cloned repository.
4.Open the SQL file:
      29752_pacifique_iradukunda_assignment1.sql
5.Confirm the school connection is selected before running any query.
6.Run the whole script from Section A to Section F In order.
7.Section E (DML) includes SELECT checks before the UPDATE and DELETE
   statements so you can see which rows are affected before the change runs.

Notes
-E1 (ALTER TABLE): if you re-run the script, drop the column first:
      ALTER TABLE students DROP COLUMN advisor_id;
-E4 (CREATE VIEW): if you re-run the script, drop the view first:
      DROP VIEW honor_roll;
- To verify the view created in E4:
      SELECT * FROM honor_roll;