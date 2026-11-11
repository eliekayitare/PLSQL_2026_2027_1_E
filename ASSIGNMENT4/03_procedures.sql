--Phase 2 – Procedures
--Procedure 2.1: pr_log_action

 Code:
CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN registrar_log.action%TYPE,
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE DEFAULT NULL,
    p_details IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details,
        logged_by,
        logged_at
    )
    VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details,
        USER,
        SYSDATE
    );
END;
/
SET SERVEROUTPUT ON;

BEGIN
    pr_log_action(
        'ENROLL',
        1001,
        101,
        'Testing the log procedure'
    );

    DBMS_OUTPUT.PUT_LINE('Log record inserted successfully');
END;
/
SELECT *
FROM registrar_log
ORDER BY log_id DESC; 
-- This procedure is created to keep records of
-- activities performed in the Registrar Module.
-- It inserts the action, student ID, course ID and
-- additional details into the REGISTRAR_LOG table.
-- It also records the database user and the date
-- when the activity takes place. The sequence is
-- used to generate a unique log ID for each record. 

--Procedure 2.2 – pr_round_score

 Code:
CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE('Rounded score: ' || v_score);
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_score1 NUMBER := 91.2;
    v_score2 NUMBER := 85.7;
BEGIN
    pr_round_score(v_score1);
    pr_round_score(v_score2);

    DBMS_OUTPUT.PUT_LINE('Score 1: ' || v_score1);
    DBMS_OUTPUT.PUT_LINE('Score 2: ' || v_score2);
END;
/
-- These procedures are created to help manage activities
-- in the Registrar Module. The first procedure records
-- activities in the REGISTRAR_LOG table by saving the
-- action, student ID, course ID and additional details.
-- It also records the database user and date, while the
-- sequence generates a unique log ID.
--
-- The second procedure is created to round student scores
-- to the nearest 0.5. It uses an IN OUT parameter so that
-- the original score is replaced with the rounded score.

--Procedure 2.3 – pr_enroll_student

 Code:

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id IN courses.course_id%TYPE,
    p_message OUT VARCHAR2
)
IS
    v_result VARCHAR2(50);
    v_student_name VARCHAR2(100);
    v_course_code courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            status
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            'Active'
        );

        v_student_name := fn_student_name(p_student_id);

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );

        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

    ELSE

        pr_log_action(
            'ENROLL_REJECTED',
            p_student_id,
            p_course_id,
            v_result
        );

        p_message := 'Rejected: ' || v_result;

    END IF;
END;
/
-- This procedure is created to register a student
-- in a course. First, it checks if the student is
-- allowed to enroll by using the fn_can_enroll function.
-- If all conditions are satisfied, it inserts the
-- enrollment into the ENROLLMENTS table and records
-- the activity in REGISTRAR_LOG. If the student cannot
-- enroll, it records the reason for rejection and
-- returns a message explaining the result.

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_enroll_student(1010, 103, v_message);

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_enroll_student(1001, 101, v_message);

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/
-- This procedure is created to register students
-- in courses. It first checks if a student is allowed
-- to enroll by using the fn_can_enroll function.
-- If the student meets all the requirements, the
-- procedure adds the student to the ENROLLMENTS table
-- and records the activity in REGISTRAR_LOG.
-- If the student is not allowed to enroll, it records
-- the reason for rejection and displays a message
-- explaining why the enrollment was unsuccessful.

--Procedure 2.4 – pr_record_score

 Code:
CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_score NUMBER := p_score;
    v_old_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
BEGIN
    IF p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Invalid score: ' || p_score
        );

        p_message := 'Rejected: INVALID SCORE';
        RETURN;
    END IF;

    SELECT score
    INTO v_old_score
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    pr_round_score(v_score);

    v_grade := fn_letter_grade(v_score);

    UPDATE enrollments
    SET score = v_score,
        grade = v_grade
    WHERE enrollment_id = p_enrollment_id;

    pr_log_action(
        'SCORE',
        NULL,
        NULL,
        'Enrollment ' || p_enrollment_id ||
        ': old score ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
        ', new score ' || v_score
    );

    p_message := 'Score saved: ' || v_score || ' (' || v_grade || ')';

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_message := 'Rejected: ENROLLMENT NOT FOUND';

        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Enrollment not found: ' || p_enrollment_id
        );
END;
/
-- This procedure is created to record and update
-- a student's score. First, it checks if the score
-- is within the allowed range of 0 to 100. If the
-- score is valid, it rounds it to the nearest 0.5
-- and calculates the letter grade using the
-- fn_letter_grade function. It then updates the
-- ENROLLMENTS table and records the activity in
-- REGISTRAR_LOG. If the score is invalid or the
-- enrollment does not exist, it returns a rejection
-- message and records the reason.

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(401, 87.3, v_message);

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(401, 105, v_message);

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(9999, 80, v_message);

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/

-- This procedure is created to record and update
-- a student's score. First, it checks if the score
-- is between 0 and 100. If the score is valid, it
-- rounds it to the nearest 0.5 and calculates the
-- letter grade using the fn_letter_grade function.
-- Then it updates the ENROLLMENTS table with the
-- new score and grade and records the activity in
-- REGISTRAR_LOG. If the score is invalid or the
-- enrollment does not exist, it returns a message
-- explaining the reason for rejection.

--Procedure 2.5 – pr_recalculate_gpa

 Code:
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa OUT students.gpa%TYPE,
    p_new_gpa OUT students.gpa%TYPE
)
IS
    v_average NUMBER;
BEGIN
    SELECT gpa
    INTO p_old_gpa
    FROM students
    WHERE student_id = p_student_id;

    v_average := fn_student_average(p_student_id);

    -- Check if the student has graded courses
    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;
        RETURN;
    END IF;

    p_new_gpa := LEAST(4.00, ROUND(v_average / 25, 2));

    -- Update GPA only when it changes
    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA: ' || p_old_gpa ||
            ', New GPA: ' || p_new_gpa
        );

    END IF;
END;
/
-- This procedure is created to recalculate a student's
-- GPA using the average of their graded courses.
-- It first gets the student's current GPA and calculates
-- the average score. Then it divides the average by 25
-- and rounds the result to two decimal places. If the
-- GPA has changed, it updates the STUDENTS table and
-- records the change in REGISTRAR_LOG. If the student
-- has no graded courses, the current GPA remains the same.

SET SERVEROUTPUT ON;

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(
        1001,
        v_old_gpa,
        v_new_gpa
    );

    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/ 

SELECT
    fn_student_average(1001) AS average_score,
    ROUND(fn_student_average(1001) / 25, 2) AS calculated_gpa
FROM dual;

SELECT *
FROM registrar_log
WHERE action = 'GPA_UPDATE'
ORDER BY log_id DESC;

-- This procedure is created to recalculate a student's
-- GPA using the average score from their graded courses.
-- First, it gets the student's current GPA and calculates
-- the average score. Then it divides the average by 25
-- and rounds the result to two decimal places. If the
-- GPA is different from the old one, it updates the
-- STUDENTS table and records the change in REGISTRAR_LOG.
-- If the student has no graded courses, the current GPA
-- remains unchanged. 



SET SERVEROUTPUT ON;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Students changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Students unchanged: ' || v_unchanged);
END;
/
SET SERVEROUTPUT ON;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Students changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Students unchanged: ' || v_unchanged);
END;
/


            END IF;

           CASE e.grade
    WHEN 'A' THEN v_a := v_a + 1;
    WHEN 'B' THEN v_b := v_b + 1;
    WHEN 'C' THEN v_c := v_c + 1;
    WHEN 'D' THEN v_d := v_d + 1;
    WHEN 'F' THEN v_f := v_f + 1;
    ELSE NULL;
END CASE;
        END LOOP;

        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('-------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || c.course_code);
        DBMS_OUTPUT.PUT_LINE('Name: ' || c.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || c.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' ||
            fn_seats_left(c.course_id));
        DBMS_OUTPUT.PUT_LINE('Graded students: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE('Average score: ' ||
            NVL(TO_CHAR(v_average), 'No grades'));
        DBMS_OUTPUT.PUT_LINE(
            'Grades A/B/C/D/F: ' ||
            v_a || '/' || v_b || '/' || v_c || '/' ||
            v_d || '/' || v_f
        );

        v_department_total := v_department_total + v_graded;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('-------------------------');
    DBMS_OUTPUT.PUT_LINE(
        'Department total graded students: ' ||
        v_department_total
    );

END;
/

-- This procedure is created to display a report
-- about courses in a selected department or all
-- departments. It uses an outer cursor to get course
-- information and an inner cursor to get enrollment
-- scores and grades. It calculates the average score,
-- counts the different grades and displays the
-- available seats using fn_seats_left. At the end,
-- it displays the total number of graded students.
 
SET SERVEROUTPUT ON;

BEGIN
    pr_course_report;
END;
/