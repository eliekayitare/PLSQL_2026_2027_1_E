-- ===========================================
-- Assignment 5: Registrar Module 2.0
-- Phase 0: Setup and SQL Baseline
-- Author: Joshua Hirwa
-- Student ID: 28324
-- ===========================================

SET SERVEROUTPUT ON;

-- Assignment 5: Registrar Module 2.0
-- Author: Joshua Hirwa
-- Student ID: 28324
-- Phase 0: Setup and SQL Baseline

SET SERVEROUTPUT ON;

SELECT COUNT(*) AS total_students FROM students;

SELECT COUNT(*) AS total_courses FROM courses;

SELECT COUNT(*) AS total_enrollments FROM enrollments;

SELECT COUNT(*) AS total_logs FROM registrar_log;

SELECT sequence_name
FROM user_sequences
WHERE sequence_name LIKE '%REGISTRAR%'
   OR sequence_name LIKE '%ENROLL%';

SELECT DISTINCT semester
FROM courses;