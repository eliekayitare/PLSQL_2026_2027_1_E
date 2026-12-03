SET SERVEROUTPUT ON;
SET DEFINE OFF;

-- ============================================================================
-- Script : 01_setup_and_baseline.sql
-- Phase  : 0 - Setup and SQL Baseline (Assignment 5)
-- Schema : lecturer (XEPDB1)
-- ============================================================================

-- 1. Recreate REGISTRAR_LOG_SEQ and REGISTRAR_LOG safely
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log CASCADE CONSTRAINTS';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE <> -942 THEN
            RAISE;
        END IF;
END;
/

BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE <> -2289 THEN
            RAISE;
        END IF;
END;
/

CREATE SEQUENCE registrar_log_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE;

CREATE TABLE registrar_log (
    log_id      NUMBER        PRIMARY KEY,
    action      VARCHAR2(30)  NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30)  DEFAULT USER,
    logged_at   TIMESTAMP     DEFAULT SYSTIMESTAMP
);

-- 2. Baseline Query 1: GPA Check (using NVL so NULL GPA does not hide mismatches)
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    ROUND(LEAST(AVG(e.score) / 25, 4.00), 2) AS calculated_gpa
FROM students s
JOIN enrollments e
  ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING ABS(NVL(s.gpa, -1) - ROUND(LEAST(AVG(e.score) / 25, 4.00), 2)) > 0.01
ORDER BY s.student_id;

-- 3. Baseline Query 2: Capacity Check (Active enrollments > max_students)
SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
LEFT JOIN enrollments e
  ON c.course_id = e.course_id
 AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_code;

-- 4. Baseline Query 3: Formatting Check (Names and Emails)
SELECT
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email      <> LOWER(email)
   OR first_name <> INITCAP(first_name)
   OR last_name  <> INITCAP(last_name)
ORDER BY student_id;