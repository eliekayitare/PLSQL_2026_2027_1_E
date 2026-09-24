-- ============================================================================
-- 28321_bonny_sebatware_reset.sql
-- Deletes the view, tables and sequences so the setup file can be run again.
-- WARNING: this permanently deletes all the data.
-- If an object does not exist yet, you will see ORA-00942 / ORA-02289. That is fine.
-- HOW TO RUN: press F5 (Run Script).
-- ============================================================================

DROP VIEW honor_roll;

DROP TABLE enrollments CASCADE CONSTRAINTS;
DROP TABLE students    CASCADE CONSTRAINTS;
DROP TABLE courses     CASCADE CONSTRAINTS;
DROP TABLE departments CASCADE CONSTRAINTS;
DROP TABLE employees   CASCADE CONSTRAINTS;

DROP SEQUENCE student_seq;
DROP SEQUENCE course_seq;
DROP SEQUENCE enrollment_seq;
DROP SEQUENCE employee_seq;
DROP SEQUENCE dept_seq;
