
-- =====================================================
-- ASSIGNMENT 5: REGISTRAR MODULE 2.0
-- PHASE 3: REGISTRAR PACKAGE
-- Package: REGISTRAR_PKG
-- Purpose: Handle enrollment, scores, GPA and session state
-- Public:
--   enroll_student (2 versions)
--   record_score
--   recalculate_gpa
--   print_session_summary
--   reset_session
-- Author: [UMUTONIWASE Sonia]
-- Student ID: [20251IMA013]
-- =====================================================
 PHASE 3: REGISTRAR PACKAGE
CODE:

CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- Enroll a student using course ID
    PROCEDURE enroll_student (
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    );

    -- Enroll a student using course code
    PROCEDURE enroll_student (
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    );

    -- Record a student's score
    PROCEDURE record_score (
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    );

    -- Recalculate a student's GPA
    PROCEDURE recalculate_gpa (
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    );

    -- Display the current session summary
    PROCEDURE print_session_summary;

    -- Reset session counters
    PROCEDURE reset_session;

END registrar_pkg;
/

-- This package specification declares six public procedures.
-- It allows enrollment using either course ID or course code.
-- It also records scores and recalculates student GPA.
-- The last two procedures display and reset session counters.
-- The actual processing logic will be written in the package body.

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG'; 

CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- Private session variables
    v_students_enrolled  NUMBER := 0;
    v_enrollments_rejected NUMBER := 0;
    v_scores_saved      NUMBER := 0;
    v_scores_rejected   NUMBER := 0;
    v_gpas_updated      NUMBER := 0;

    v_session_start TIMESTAMP;
    v_current_semester COURSES.SEMESTER%TYPE;


    -- =========================================
    -- PRIVATE FUNCTION: can_enroll
    -- Purpose: Check whether a student can enroll.
    -- =========================================

    FUNCTION can_enroll (
        p_student_id IN NUMBER,
        p_course_id IN NUMBER
    ) RETURN VARCHAR2
    IS
        v_status STUDENTS.STATUS%TYPE;
        v_gpa STUDENTS.GPA%TYPE;
        v_course_code COURSES.COURSE_CODE%TYPE;
    BEGIN

        -- Check whether the student exists
        BEGIN
            SELECT STATUS, GPA
            INTO v_status, v_gpa
            FROM STUDENTS
            WHERE STUDENT_ID = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- Check whether the student is Active
        IF v_status <> reg_constants_pkg.c_student_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- Check whether the course exists
        BEGIN
            SELECT COURSE_CODE
            INTO v_course_code
            FROM COURSES
            WHERE COURSE_ID = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- Check for duplicate enrollment
        DECLARE
            v_count NUMBER;
        BEGIN
            SELECT COUNT(*)
            INTO v_count
            FROM ENROLLMENTS
            WHERE STUDENT_ID = p_student_id
              AND COURSE_ID = p_course_id;

            IF v_count > 0 THEN
                RETURN 'ALREADY ENROLLED';
            END IF;
        END;

        -- Check whether the course is full
        IF reg_util_pkg.seats_left(p_course_id) <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- Check GPA requirement for 500-level courses
        IF SUBSTR(v_course_code, 3, 1) = '5'
           AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
            RETURN 'GPA TOO LOW';
        END IF;

        RETURN 'OK';

    END can_enroll;


    -- =========================================
    -- PRIVATE PROCEDURE: log_action
    -- Purpose: Record an action in REGISTRAR_LOG.
    -- =========================================

    PROCEDURE log_action (
        p_action IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_details IN VARCHAR2
    )
    IS
    BEGIN
        INSERT INTO REGISTRAR_LOG (
            LOG_ID,
            ACTION,
            STUDENT_ID,
            COURSE_ID,
            DETAILS,
            LOGGED_BY,
            LOGGED_AT
        )
        VALUES (
            REGISTRAR_LOG_SEQ.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            p_details,
            USER,
            SYSDATE
        );
    END log_action; 
    
        -- =========================================
    -- PUBLIC PROCEDURE: enroll_student by ID
    -- =========================================

    PROCEDURE enroll_student (
        p_student_id IN NUMBER,
        p_course_id IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_reason VARCHAR2(30);
        v_student_name VARCHAR2(100);
        v_course_code COURSES.COURSE_CODE%TYPE;
    BEGIN
        v_reason := can_enroll(p_student_id, p_course_id);

        IF v_reason = 'OK' THEN

            INSERT INTO ENROLLMENTS (
                ENROLLMENT_ID,
                STUDENT_ID,
                COURSE_ID,
                ENROLLMENT_DATE,
                STATUS
            )
            VALUES (
                ENROLLMENT_SEQ.NEXTVAL,
                p_student_id,
                p_course_id,
                SYSDATE,
                reg_constants_pkg.c_enrollment_active
            );

            SELECT COURSE_CODE
            INTO v_course_code
            FROM COURSES
            WHERE COURSE_ID = p_course_id;

            v_student_name := reg_util_pkg.student_name(p_student_id);

            p_message := 'Enrolled: ' || v_student_name ||
                         ' in ' || v_course_code ||
                         ' (' || v_current_semester || ')';

            v_students_enrolled := v_students_enrolled + 1;

            log_action(
                reg_constants_pkg.c_log_enroll,
                p_student_id,
                p_course_id,
                p_message
            );

        ELSE
            p_message := 'Rejected: ' || v_reason;

            v_enrollments_rejected := v_enrollments_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_enroll_rejected,
                p_student_id,
                p_course_id,
                p_message
            );
        END IF;
    END enroll_student; 
    
       -- =========================================
    -- PUBLIC PROCEDURE: enroll_student by code
    -- =========================================

    PROCEDURE enroll_student (
        p_student_id IN NUMBER,
        p_course_code IN VARCHAR2,
        p_message OUT VARCHAR2
    )
    IS
        v_course_id COURSES.COURSE_ID%TYPE;
    BEGIN
        BEGIN
            SELECT COURSE_ID
            INTO v_course_id
            FROM COURSES
            WHERE UPPER(COURSE_CODE) = UPPER(TRIM(p_course_code));

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: COURSE NOT FOUND';
                v_enrollments_rejected := v_enrollments_rejected + 1;

                log_action(
                    reg_constants_pkg.c_log_enroll_rejected,
                    p_student_id,
                    NULL,
                    p_message
                );
                RETURN;
        END;

        enroll_student(p_student_id, v_course_id, p_message);

    END enroll_student;
     -- =========================================
    -- PUBLIC PROCEDURE: record_score
    -- =========================================

    PROCEDURE record_score (
        p_enrollment_id IN NUMBER,
        p_score IN NUMBER,
        p_message OUT VARCHAR2
    )
    IS
        v_student_id ENROLLMENTS.STUDENT_ID%TYPE;
        v_course_id ENROLLMENTS.COURSE_ID%TYPE;
        v_rounded_score NUMBER;
        v_grade VARCHAR2(2);
    BEGIN
        -- Find the enrollment
        BEGIN
            SELECT STUDENT_ID, COURSE_ID
            INTO v_student_id, v_course_id
            FROM ENROLLMENTS
            WHERE ENROLLMENT_ID = p_enrollment_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                v_scores_rejected := v_scores_rejected + 1;
                RETURN;
        END;

        -- Check whether the score is valid
        IF p_score IS NULL
           OR p_score < reg_constants_pkg.c_score_min
           OR p_score > reg_constants_pkg.c_score_max THEN

            p_message := 'Rejected: INVALID SCORE';
            v_scores_rejected := v_scores_rejected + 1;

            log_action(
                reg_constants_pkg.c_log_score_rejected,
                v_student_id,
                v_course_id,
                p_message
            );

            RETURN;
        END IF;

        -- Round the score and calculate the grade
        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_grade := reg_util_pkg.letter_grade(v_rounded_score);

        -- Save the score and grade
        UPDATE ENROLLMENTS
        SET SCORE = v_rounded_score,
            GRADE = v_grade
        WHERE ENROLLMENT_ID = p_enrollment_id;

        p_message := 'Score saved: ' || v_rounded_score ||
                     ' (' || v_grade || ')';

        v_scores_saved := v_scores_saved + 1;

        log_action(
            reg_constants_pkg.c_log_score,
            v_student_id,
            v_course_id,
            p_message
        );

    END record_score;
   
       -- =========================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- =========================================

    PROCEDURE recalculate_gpa (
        p_student_id IN NUMBER,
        p_old_gpa OUT NUMBER,
        p_new_gpa OUT NUMBER
    )
    IS
        v_average_score NUMBER;
        v_count NUMBER;
    BEGIN
        -- Get the student's current GPA
        SELECT GPA
        INTO p_old_gpa
        FROM STUDENTS
        WHERE STUDENT_ID = p_student_id;

        p_new_gpa := p_old_gpa;

        -- Calculate the average of graded courses
        SELECT COUNT(*), AVG(SCORE)
        INTO v_count, v_average_score
        FROM ENROLLMENTS
        WHERE STUDENT_ID = p_student_id
          AND SCORE IS NOT NULL
          AND GRADE IS NOT NULL;

        -- Update GPA only when graded courses exist
        IF v_count > 0 THEN

            p_new_gpa := ROUND(
                LEAST(
                    v_average_score / reg_constants_pkg.c_gpa_divisor,
                    reg_constants_pkg.c_gpa_max
                ),
                2
            );

            IF NVL(p_old_gpa, 0) <> p_new_gpa THEN

                UPDATE STUDENTS
                SET GPA = p_new_gpa
                WHERE STUDENT_ID = p_student_id;

                v_gpas_updated := v_gpas_updated + 1;

                log_action(
                    reg_constants_pkg.c_log_gpa_update,
                    p_student_id,
                    NULL,
                    'GPA changed from ' || p_old_gpa ||
                    ' to ' || p_new_gpa
                );

            END IF;
        END IF;

    END recalculate_gpa; 
   
       -- =========================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- =========================================

    PROCEDURE print_session_summary
    IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================');
        DBMS_OUTPUT.PUT_LINE(' REGISTRAR SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('================================');

        DBMS_OUTPUT.PUT_LINE('Session started: ' || 
                             TO_CHAR(v_session_start, 'DD-MON-YYYY HH24:MI:SS'));

        DBMS_OUTPUT.PUT_LINE('Students enrolled: ' || v_students_enrolled);
        DBMS_OUTPUT.PUT_LINE('Enrollments rejected: ' || v_enrollments_rejected);
        DBMS_OUTPUT.PUT_LINE('Scores saved: ' || v_scores_saved);
        DBMS_OUTPUT.PUT_LINE('Scores rejected: ' || v_scores_rejected);
        DBMS_OUTPUT.PUT_LINE('GPAs updated: ' || v_gpas_updated);

        DBMS_OUTPUT.PUT_LINE('================================');
    END print_session_summary;


    -- =========================================
    -- PUBLIC PROCEDURE: reset_session
    -- =========================================

    PROCEDURE reset_session
    IS
    BEGIN
        v_students_enrolled := 0;
        v_enrollments_rejected := 0;
        v_scores_saved := 0;
        v_scores_rejected := 0;
        v_gpas_updated := 0;

        DBMS_OUTPUT.PUT_LINE('Session counters reset.');
    END reset_session; 
   
       -- =========================================
    -- PACKAGE INITIALIZATION
    -- =========================================

BEGIN
    -- Record when the package is first loaded
    v_session_start := SYSTIMESTAMP;

    -- Read the current semester from COURSES
    SELECT MAX(SEMESTER)
    INTO v_current_semester
    FROM COURSES;

    DBMS_OUTPUT.PUT_LINE(
        'registrar_pkg loaded for ' || v_current_semester
    );

END registrar_pkg;
/ 

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG'; 

SHOW ERRORS PACKAGE BODY REGISTRAR_PKG; 

--Test 1A — 

SELECT STUDENT_ID, FIRST_NAME, LAST_NAME, STATUS, GPA
FROM STUDENTS
WHERE STUDENT_ID BETWEEN 1001 AND 1010
ORDER BY STUDENT_ID;

SELECT COURSE_ID, COURSE_CODE, COURSE_NAME, SEMESTER, MAX_STUDENTS
FROM COURSES
ORDER BY COURSE_ID;  

SELECT
    C.COURSE_ID,
    C.COURSE_CODE,
    C.COURSE_NAME,
    reg_util_pkg.seats_left(C.COURSE_ID) AS SEATS_LEFT
FROM COURSES C
WHERE NOT EXISTS (
    SELECT 1
    FROM ENROLLMENTS E
    WHERE E.STUDENT_ID = 1001
      AND E.COURSE_ID = C.COURSE_ID
)
AND reg_util_pkg.seats_left(C.COURSE_ID) > 0
ORDER BY C.COURSE_ID;

--Test 1B 

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1001,
        p_course_id  => 104,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/ 

SELECT ENROLLMENT_ID, STUDENT_ID, COURSE_ID,
       ENROLLMENT_DATE, STATUS
FROM ENROLLMENTS
WHERE STUDENT_ID = 1001
  AND COURSE_ID = 104;
  
SELECT ACTION, STUDENT_ID, COURSE_ID, DETAILS
FROM REGISTRAR_LOG
WHERE STUDENT_ID = 1001
  AND COURSE_ID = 104
ORDER BY LOGGED_AT DESC;

--Test 2 — Enroll a student using Course Code
SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1002,
        p_course_code => 'MATH201',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
--Test 3 — Successful enrollment using Course Code
SELECT C.COURSE_ID, C.COURSE_CODE,
       reg_util_pkg.seats_left(C.COURSE_ID) AS SEATS_LEFT
FROM COURSES C
WHERE NOT EXISTS (
    SELECT 1
    FROM ENROLLMENTS E
    WHERE E.STUDENT_ID = 1002
      AND E.COURSE_ID = C.COURSE_ID
)
AND reg_util_pkg.seats_left(C.COURSE_ID) > 0
ORDER BY C.COURSE_ID;

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1002,
        p_course_code => 'ENG101',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
SELECT ENROLLMENT_ID, STUDENT_ID, COURSE_ID, SCORE, GRADE
FROM ENROLLMENTS
WHERE STUDENT_ID = 1001
  AND COURSE_ID = 104;
  
  -- TEST 4: Record a student's score

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 421,
        p_score         => 87.3,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- TEST 5: Reject an invalid score

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 421,
        p_score         => 105,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- TEST 6: Recalculate student's GPA

SET SERVEROUTPUT ON;

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    registrar_pkg.recalculate_gpa(
        p_student_id => 1001,
        p_old_gpa    => v_old_gpa,
        p_new_gpa    => v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/

-- TEST 7: Print registrar session summary

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.print_session_summary;
END;
/

-- TEST 8: Reset registrar session

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.reset_session;
END;
/

-- TEST 9: Verify counters after reset

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.print_session_summary;
END;
/

SELECT STUDENT_ID, FIRST_NAME, LAST_NAME, STATUS, GPA
FROM STUDENTS
WHERE STATUS <> 'Active'
   OR STATUS IS NULL;
   
   -- TEST 10: Reject a student who does not exist

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 99999,
        p_course_id  => 104,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- TEST 11: Reject a course that does not exist

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1001,
        p_course_id  => 99999,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

SELECT S.STUDENT_ID,
       S.FIRST_NAME,
       S.LAST_NAME,
       S.GPA,
       S.STATUS
FROM STUDENTS S
WHERE S.STATUS = 'Active'
  AND S.GPA < 3.0
  AND NOT EXISTS (
      SELECT 1
      FROM ENROLLMENTS E
      WHERE E.STUDENT_ID = S.STUDENT_ID
        AND E.COURSE_ID = 110
  );
  
  -- TEST 12: Reject low GPA for a 500-level course

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id => 1016,
        p_course_id  => 110,
        p_message    => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- TEST 13: Find courses with no available seats

SELECT
    COURSE_ID,
    COURSE_CODE,
    MAX_STUDENTS,
    MAX_STUDENTS - (
        SELECT COUNT(*)
        FROM ENROLLMENTS E
        WHERE E.COURSE_ID = C.COURSE_ID
          AND E.STATUS = 'Active'
    ) AS SEATS_LEFT
FROM COURSES C
ORDER BY SEATS_LEFT;

-- TEST 14: Reject an invalid course code

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.enroll_student(
        p_student_id  => 1001,
        p_course_code => 'INVALID999',
        p_message     => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- TEST 15: Reject a score for a nonexistent enrollment

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    registrar_pkg.record_score(
        p_enrollment_id => 99999,
        p_score         => 85,
        p_message       => v_message
    );

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/


-- TEST 16: Display final session summary

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.print_session_summary;
END;
/


-- TEST 17: Check package initialization in the same session

BEGIN
    registrar_pkg.print_session_summary;
END;
/
-- TEST 18: Reset and verify session counters

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.reset_session;

    DBMS_OUTPUT.PUT_LINE('Checking counters after reset...');

    registrar_pkg.print_session_summary;
END;
/

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.print_session_summary;
END;
/

SELECT
    SYS_CONTEXT('USERENV', 'SID') AS SESSION_ID,
    SYSTIMESTAMP AS CURRENT_TIME
FROM DUAL;

SELECT SYS_CONTEXT('USERENV', 'SID') AS SESSION_ID
FROM DUAL;

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.print_session_summary;
END;
/


SELECT SYS_CONTEXT('USERENV', 'SID') AS SESSION_ID,
       SYSTIMESTAMP AS CURRENT_TIME
FROM DUAL; 

SELECT SYS_CONTEXT('USERENV', 'SID') AS SESSION_ID
FROM DUAL; 

SET SERVEROUTPUT ON;

BEGIN
    registrar_pkg.print_session_summary;
END;
/

SELECT PROCEDURE_NAME
FROM USER_PROCEDURES
WHERE OBJECT_NAME = 'REGISTRAR_PKG'
ORDER BY PROCEDURE_NAME;

SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME = 'REGISTRAR_PKG'
ORDER BY OBJECT_TYPE;


SELECT PROCEDURE_NAME
FROM USER_PROCEDURES
WHERE OBJECT_NAME = 'REGISTRAR_PKG'
  AND PROCEDURE_NAME IN ('CAN_ENROLL', 'LOG_ACTION');
 