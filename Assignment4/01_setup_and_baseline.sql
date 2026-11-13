
-- INSY 8311
-- ASSIGNMENT 4
-- PHASE 0: SETUP AND BASELINE
-- Author: ISHIMWE Vanessa
-- Student ID: 27968

SET SERVEROUTPUT ON;

-- 1. CREATE REGISTRAR_LOG TABLE

BEGIN
    EXECUTE IMMEDIATE '
        CREATE TABLE registrar_log (
            log_id NUMBER PRIMARY KEY,
            action VARCHAR2(30) NOT NULL
                CHECK (action IN (
                    ''ENROLL'',
                    ''ENROLL_REJECTED'',
                    ''SCORE'',
                    ''SCORE_REJECTED'',
                    ''GPA_UPDATE''
                )),
            student_id NUMBER,
            course_id NUMBER,
            details VARCHAR2(400),
            logged_by VARCHAR2(30) DEFAULT USER,
            logged_at DATE DEFAULT SYSDATE
        )';

    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created successfully.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN
            DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists.');
        ELSE
            RAISE;
        END IF;
END;
/

-- 2. CREATE LOG SEQUENCE

BEGIN
    EXECUTE IMMEDIATE
        'CREATE SEQUENCE registrar_log_seq START WITH 1 INCREMENT BY 1';

    DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created successfully.');

EXCEPTION
    WHEN OTHERS THEN
        IF SQLCODE = -955 THEN
            DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists.');
        ELSE
            RAISE;
        END IF;
END;
/

-- 3. VERIFY CREATED OBJECTS

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name IN ('REGISTRAR_LOG', 'REGISTRAR_LOG_SEQ')
ORDER BY object_type;

-- 4. COURSE CAPACITY OVERVIEW

SELECT
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students,
    COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS active_enrollments,
    c.max_students -
        COUNT(CASE WHEN e.status = 'Active' THEN 1 END) AS seats_left
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
GROUP BY
    c.course_id,
    c.course_code,
    c.course_name,
    c.max_students
ORDER BY c.course_id;

-- 5. STUDENTS WITH GPA DIFFERENCE ABOVE 0.5

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    ROUND(AVG(e.score) / 25, 2) AS calculated_gpa,
    ABS(s.gpa - ROUND(AVG(e.score) / 25, 2)) AS difference
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING ABS(s.gpa - ROUND(AVG(e.score) / 25, 2)) > 0.5
ORDER BY s.student_id;

-- 6. STUDENTS WITH UNGRADED ENROLLMENTS

SELECT
    s.student_id,
    s.first_name,
    s.last_name
FROM students s
WHERE EXISTS (
    SELECT 1
    FROM enrollments e
    WHERE e.student_id = s.student_id
      AND e.score IS NULL
)
ORDER BY s.student_id;

-- 7. VERIFY LOG TABLE

SELECT COUNT(*) AS total_logs
FROM registrar_log;

PROMPT PHASE 0 COMPLETED.
