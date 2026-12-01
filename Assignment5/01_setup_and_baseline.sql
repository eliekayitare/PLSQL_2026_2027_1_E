-- Assignment 5: Registrar Module 2.0
-- Phase 0: Setup and SQL baseline
-- Author: Ghislaine Isimbi | ID: 28036

SET SERVEROUTPUT ON

-- 0.1 Create missing registrar log objects

DECLARE
    v_table_count    NUMBER;
    v_sequence_count NUMBER;
    v_next_log_id    NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_table_count
    FROM user_tables
    WHERE table_name = 'REGISTRAR_LOG';

    IF v_table_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE registrar_log (
                log_id     NUMBER PRIMARY KEY,
                action     VARCHAR2(30) NOT NULL,
                student_id NUMBER,
                course_id  NUMBER,
                details    VARCHAR2(400),
                logged_by  VARCHAR2(128) DEFAULT USER,
                logged_at  DATE DEFAULT SYSDATE,
                CONSTRAINT chk_registrar_log_action CHECK (
                    action IN (
                        'ENROLL',
                        'ENROLL_REJECTED',
                        'SCORE',
                        'SCORE_REJECTED',
                        'GPA_UPDATE'
                    )
                )
            )
        ]';

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG already exists.');
    END IF;

    SELECT COUNT(*)
    INTO v_sequence_count
    FROM user_sequences
    WHERE sequence_name = 'REGISTRAR_LOG_SEQ';

    IF v_sequence_count = 0 THEN
        EXECUTE IMMEDIATE
            'SELECT NVL(MAX(log_id), 0) + 1 FROM registrar_log'
            INTO v_next_log_id;

        EXECUTE IMMEDIATE
            'CREATE SEQUENCE registrar_log_seq START WITH ' || v_next_log_id;

        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ created.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('REGISTRAR_LOG_SEQ already exists.');
    END IF;
END;
/

-- 0.2 Baseline 1: Active enrollments, credits and tuition

SELECT s.student_id,
       s.first_name || ' ' || s.last_name AS full_name,
       COUNT(e.enrollment_id) AS active_enrollments,
       NVL(SUM(c.credits), 0) AS total_credits,
       NVL(SUM(c.credits), 0) * 150000 AS tuition_rwf
FROM students s
LEFT JOIN enrollments e
    ON e.student_id = s.student_id
   AND e.status = 'Active'
LEFT JOIN courses c
    ON c.course_id = e.course_id
WHERE s.student_id BETWEEN 1001 AND 1010
GROUP BY s.student_id, s.first_name, s.last_name
ORDER BY s.student_id;

-- 0.2 Baseline 2: Computer Science grade distribution

SELECT c.course_code,
       SUM(CASE WHEN e.score >= 90 THEN 1 ELSE 0 END) AS a_count,
       SUM(CASE WHEN e.score >= 80 AND e.score < 90 THEN 1 ELSE 0 END) AS b_count,
       SUM(CASE WHEN e.score >= 70 AND e.score < 80 THEN 1 ELSE 0 END) AS c_count,
       SUM(CASE WHEN e.score >= 60 AND e.score < 70 THEN 1 ELSE 0 END) AS d_count,
       SUM(CASE WHEN e.score < 60 THEN 1 ELSE 0 END) AS f_count,
       SUM(CASE
               WHEN e.enrollment_id IS NOT NULL AND e.score IS NULL THEN 1
               ELSE 0
           END) AS ungraded_count
FROM courses c
LEFT JOIN enrollments e
    ON e.course_id = c.course_id
WHERE UPPER(TRIM(c.department)) = 'COMPUTER SCIENCE'
GROUP BY c.course_id, c.course_code
ORDER BY c.course_code, c.course_id;

-- 0.2 Baseline 3: Current standalone functions and procedures

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name;