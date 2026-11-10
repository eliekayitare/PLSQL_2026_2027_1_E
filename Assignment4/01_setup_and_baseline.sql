
-- ============================================================
-- AUCA REGISTRAR MODULE
-- INSY 8311 - ASSIGNMENT 4
-- Student: Umwali Keza Kenia
-- Student ID: 29079
--
-- PHASE 0 - QUESTION 0.1
-- Purpose: Create the registrar activity log table
--          and its sequence.
-- ============================================================

-- 0.1.1 Create REGISTRAR_LOG table

CREATE TABLE registrar_log (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,

    CONSTRAINT registrar_log_action_ck
    CHECK (action IN (
        'ENROLL',
        'ENROLL_REJECTED',
        'SCORE',
        'SCORE_REJECTED',
        'GPA_UPDATE'
    ))
);

-- 0.1.2 Create REGISTRAR_LOG_SEQ sequence

CREATE SEQUENCE registrar_log_seq
START WITH 1
INCREMENT BY 1;
