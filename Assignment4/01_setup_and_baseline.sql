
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



-- ============================================================
-- PHASE 0 - QUESTION 0.2.1
-- Purpose: Display course capacity, active enrollments,
--          available seats, and percentage of capacity used.
-- ============================================================

SELECT
    c.course_id,
    c.course_name,
    c.max_students,
    COUNT(
        CASE
            WHEN e.status = 'Active' THEN e.enrollment_id
        END
    ) AS active_enrollments,
    GREATEST(
        c.max_students - COUNT(
            CASE
                WHEN e.status = 'Active' THEN e.enrollment_id
            END
        ),
        0
    ) AS seats_left,
    ROUND(
        COUNT(
            CASE
                WHEN e.status = 'Active' THEN e.enrollment_id
            END
        ) / NULLIF(c.max_students, 0) * 100,
        1
    ) AS capacity_used_percent
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY
    c.course_id,
    c.course_name,
    c.max_students
ORDER BY c.course_id;