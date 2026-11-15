-- Drop the old REGISTRAR_LOG table if it exists.
-- Error -942 (table does not exist) is ignored, so the script also runs on a fresh database.
BEGIN
    EXECUTE IMMEDIATE 'DROP TABLE registrar_log PURGE';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -942 THEN RAISE; END IF;
END;
/

-- Drop the old sequence if it exists.
-- Error -2289 (sequence does not exist) is ignored.
BEGIN
    EXECUTE IMMEDIATE 'DROP SEQUENCE registrar_log_seq';
EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE != -2289 THEN RAISE; END IF;
END;
/

-- Create the audit table of the Registrar Module (R8)
CREATE TABLE registrar_log (
    log_id      NUMBER        PRIMARY KEY,           -- unique ID of each log row
    action      VARCHAR2(30)  NOT NULL,              -- what happened (required)
    student_id  NUMBER,                              -- student concerned
    course_id   NUMBER,                              -- course concerned
    details     VARCHAR2(400),                       -- reason, or old and new values
    logged_by   VARCHAR2(30)  DEFAULT USER,          -- database user, filled automatically
    logged_at   DATE          DEFAULT SYSDATE,       -- date and time, filled automatically
    CONSTRAINT ck_registrar_log_action CHECK (       -- only these 5 actions are allowed
        action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')
    )
);

-- Sequence that gives the log_id values, starting at 1
CREATE SEQUENCE registrar_log_seq START WITH 1;

-- Verification (screenshots for the report)
DESC registrar_log                                    -- the 7 columns and their types

SELECT constraint_name, constraint_type, search_condition   -- primary key (P) and CHECK (C)
FROM   user_constraints
WHERE  table_name = 'REGISTRAR_LOG';

SELECT sequence_name, min_value, last_number                -- the sequence exists, starts at 1
FROM   user_sequences
WHERE  sequence_name = 'REGISTRAR_LOG_SEQ';



-- Q0.2Query 1: Capacity overview
-- Every course with its capacity, Active enrollments, seats left and fill rate
SELECT c.course_code,
       c.course_name,
       c.max_students,
       COUNT(e.enrollment_id)                                              AS active_enrollments,  -- number of Active enrollments
       c.max_students - COUNT(e.enrollment_id)                             AS seats_left,          -- free seats
       ROUND(COUNT(e.enrollment_id) / NULLIF(c.max_students, 0) * 100, 1)  AS fill_rate_pct       -- fill rate in %, 1 decimal (NULLIF avoids division by zero)
FROM   courses c
LEFT JOIN enrollments e                  -- LEFT JOIN so courses with no enrollments still appear
       ON e.course_id = c.course_id
      AND e.status    = 'Active'         -- Active condition is in ON, not WHERE, to keep those courses
GROUP  BY c.course_id, c.course_code, c.course_name, c.max_students
ORDER  BY fill_rate_pct DESC;            -- highest fill rate first

-- Query 2: GPA check
-- Students whose stored GPA differs by more than 0.5 from the GPA given by rule R7
SELECT s.student_id,
       s.first_name || ' ' || s.last_name            AS student_name,
       s.gpa                                         AS stored_gpa,   -- GPA stored in STUDENTS
       LEAST(ROUND(AVG(e.score) / 25, 2), 4)         AS r7_gpa        -- R7: average score / 25, 2 decimals, max 4.00
FROM   students s
JOIN   enrollments e
       ON e.student_id = s.student_id
      AND e.score IS NOT NULL                -- only graded enrollments count
GROUP  BY s.student_id, s.first_name, s.last_name, s.gpa
HAVING ABS(s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4)) > 0.5   -- keep only differences above 0.5
ORDER  BY s.student_id;

-- Query 3: Waiting for grades
-- Students with at least one enrollment without a score, and how many
SELECT s.student_id,
       s.first_name,
       s.last_name,
       (SELECT COUNT(*)                      -- subquery: number of ungraded enrollments of this student
        FROM   enrollments e
        WHERE  e.student_id = s.student_id
        AND    e.score IS NULL) AS ungraded_courses
FROM   students s
WHERE  EXISTS (SELECT 1                      -- EXISTS (no join): the student has at least one ungraded enrollment
               FROM   enrollments e
               WHERE  e.student_id = s.student_id
               AND    e.score IS NULL)
ORDER  BY ungraded_courses DESC, s.student_id;