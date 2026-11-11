--PHASE 0 – Setup and SQL Baseline
--Task 0.1 – Create REGISTRAR_LOG table
 
Code:

CREATE TABLE registrar_log (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,

    CONSTRAINT chk_log_action CHECK (
        action IN (
            'ENROLL',
            'ENROLL_REJECTED',
            'SCORE',
            'SCORE_REJECTED',
            'GPA_UPDATE'
        )
    )
);
-- This table is created to keep records of all activities
-- performed in the Registrar Module. It stores the action,
-- student ID, course ID, additional details, database user
-- and the date when each activity takes place.
-- The CHECK constraint allows only the five specified actions.

CREATE SEQUENCE registrar_log_seq
START WITH 1
INCREMENT BY 1;

-- This sequence is created to generate unique numbers
-- automatically for the log_id column. It starts from 1
-- and increases by 1 whenever a new number is generated.

--– Task 0.2: SQL Baseline
--Query 1: Capacity Overview

code:
SELECT
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left,
    ROUND(
        COUNT(e.enrollment_id) * 100.0 /
        NULLIF(c.max_students, 0), 1
    ) AS fill_rate
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
    AND e.status = 'Active'
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY fill_rate DESC NULLS LAST;
-- This query shows the capacity of each course,
-- including active enrollments, available seats
-- and the percentage of seats already occupied.

--Query 2: GPA Check

code:
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(4.00, ROUND(AVG(e.score) / 25, 2))
        AS calculated_gpa
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING ABS(
    s.gpa - LEAST(4.00, ROUND(AVG(e.score) / 25, 2))
) > 0.5;
-- This query compares the stored GPA with the
-- calculated GPA and displays students whose
-- GPA difference is greater than 0.5.

--Query 3 – Waiting for Grades

code:
SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    (
        SELECT COUNT(*)
        FROM enrollments e
        WHERE e.student_id = s.student_id
        AND e.score IS NULL
    ) AS ungraded_courses
FROM students s
WHERE EXISTS (
    SELECT 1
    FROM enrollments e
    WHERE e.student_id = s.student_id
    AND e.score IS NULL
);
-- This query shows students who have at least
-- one course without a score and counts their
-- ungraded courses.
