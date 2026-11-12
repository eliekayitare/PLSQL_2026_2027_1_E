-- ===========================================
-- PHASE 0: SETUP AND SQL BASELINE
-- TASK 0.1: CREATE REGISTRAR_LOG TABLE
-- Purpose: Stores all important Registrar Module
-- actions, including enrollments, scores and GPA changes.
-- Author: Mugisha Francois | ID: 20251SEN149
-- ===========================================

CREATE TABLE registrar_log (
    log_id NUMBER PRIMARY KEY,
    action VARCHAR2(30) NOT NULL,
    student_id NUMBER,
    course_id NUMBER,
    details VARCHAR2(400),
    logged_by VARCHAR2(30) DEFAULT USER,
    logged_at DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action
    CHECK (action IN (
        'ENROLL',
        'ENROLL_REJECTED',
        'SCORE',
        'SCORE_REJECTED',
        'GPA_UPDATE'
    ))
);

-- Create sequence for generating unique log IDs
CREATE SEQUENCE registrar_log_seq
START WITH 1
INCREMENT BY 1;

-- Baseline Query 1: Course Capacity Overview

select
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(e.enrollment_id) as active_enrollments,
    c.max_students - COUNT(e.enrollment_id) as seats_left,
    ROUND(
        COUNT(e.enrollment_id) / NULLIF(c.max_students, 0) * 100,
        1
    ) as fill_rate
from courses c
left join enrollments e
    on c.course_id = e.course_id
    and e.status = 'Active'
group by
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
order by fill_rate desc;

-- baseline query 2: gpa discrepancy

with calculated_gpa as (
    select
        student_id,
        least(4.00, round(avg(score) / 25, 2)) as new_gpa
    from enrollments
    where score is not null
    group by student_id
)
select
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa as stored_gpa,
    cg.new_gpa as calculated_gpa,
    abs(s.gpa - cg.new_gpa) as gpa_difference
from students s
join calculated_gpa cg
    on s.student_id = cg.student_id
where abs(s.gpa - cg.new_gpa) > 0.5
order by gpa_difference desc;

-- BASELINE QUERY 3: STUDENTS WAITING FOR GRADES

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
)
ORDER BY ungraded_courses DESC;