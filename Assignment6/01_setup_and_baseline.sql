
-- =====================================================
-- ASSIGNMENT 6 - PHASE 0
-- File: 01_setup_and_baseline.sql
-- Purpose: Create audit table, sequence and baseline
-- Author: Muhirwa Cyusa Brillant
-- Student ID: 29609
-- =====================================================

SET SERVEROUTPUT ON;

CREATE TABLE enrollment_audit AS
SELECT
    enrollment_id,
    student_id,
    course_id,
    status AS old_status,
    status AS new_status,
    score AS old_score,
    score AS new_score,
    grade AS old_grade,
    grade AS new_grade
FROM enrollments
WHERE 1 = 0;



ALTER TABLE enrollment_audit ADD (
    audit_id   NUMBER,
    action     CHAR(1),
    changed_by VARCHAR2(30) DEFAULT USER,
    changed_at TIMESTAMP DEFAULT SYSTIMESTAMP
);


ALTER TABLE enrollment_audit
ADD CONSTRAINT pk_enrollment_audit
PRIMARY KEY (audit_id);



ALTER TABLE enrollment_audit
ADD CONSTRAINT chk_enrollment_audit_action
CHECK (action IN ('I', 'U', 'D'));



CREATE SEQUENCE enrollment_audit_seq
START WITH 1
INCREMENT BY 1
NOCACHE;
