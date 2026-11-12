/*==============================================================
  AUCA REGISTRAR MODULE
  PHASE 2: CORE PROCEDURES

  Course: INSY 8311 - Database Development with PL/SQL
  Student: Umwali Keza Kenia
  Student ID: 29079

  Procedures:
  1. PR_LOG_ACTION
  2. PR_ROUND_SCORE
  3. PR_ENROLL_STUDENT
  4. PR_RECORD_SCORE
  5. PR_RECALCULATE_GPA

  All procedures are standalone procedures.
  No COMMIT or ROLLBACK statements are used.
==============================================================*/


/*==============================================================
  2.1 PR_LOG_ACTION

  Purpose:
  Inserts one activity record into REGISTRAR_LOG.

  Parameters:
  P_ACTION      IN - Action being recorded.
  P_STUDENT_ID  IN - Student associated with the action.
  P_COURSE_ID   IN - Course associated with the action.
                     Defaults to NULL.
  P_DETAILS     IN - Additional information.
                     Defaults to NULL.

  Rule:
  R8 - All module activities must be logged.

  Author: Umwali Keza Kenia
==============================================================*/

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action      IN registrar_log.action%TYPE,
    p_student_id  IN registrar_log.student_id%TYPE,
    p_course_id   IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details     IN registrar_log.details%TYPE DEFAULT NULL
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


/*==============================================================
  2.2 PR_ROUND_SCORE

  Purpose:
  Rounds a score to the nearest 0.5.

  Parameter:
  P_SCORE IN OUT - Score received and returned after rounding.

  Rule:
  R5 - Scores must be rounded to the nearest 0.5.

  Author: Umwali Keza Kenia
==============================================================*/

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/


/*==============================================================
  2.3 PR_ENROLL_STUDENT

  Purpose:
  Enrolls a student in a course after checking eligibility.

  Parameters:
  P_STUDENT_ID IN - Student ID.
  P_COURSE_ID  IN - Course ID.
  P_MESSAGE    OUT - Enrollment result message.

  Rules:
  R1 - Only Active students may enroll.
  R2 - Duplicate enrollment is not allowed.
  R3 - Course capacity must not be exceeded.
  R4 - 500-level courses require GPA of at least 3.00.
  R8 - Successful and rejected enrollment attempts are logged.

  Author: Umwali Keza Kenia
==============================================================*/

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE,
    p_message    OUT VARCHAR2
)
IS
    v_result       VARCHAR2(30);
    v_student_name VARCHAR2(101);
    v_course_code  courses.course_code%TYPE;
BEGIN
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        SELECT first_name || ' ' || last_name
        INTO v_student_name
        FROM students
        WHERE student_id = p_student_id;

        SELECT course_code
        INTO v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        INSERT INTO enrollments (
            enrollment_id,
            student_id,
            course_id,
            enrollment_date,
            grade,
            score,
            status
        )
        VALUES (
            enrollment_seq.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            'Active'
        );

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student successfully enrolled'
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


/*==============================================================
  2.4 PR_RECORD_SCORE
  Purpose:
  Validates, rounds, and records a student's score and grade.

  Parameters:
  P_ENROLLMENT_ID IN - Enrollment record ID.
  P_SCORE         IN - Score to be recorded.
  P_MESSAGE       OUT - Result message.

  Rules:
  R5 - Scores must be between 0 and 100 and rounded
       to the nearest 0.5.
  R6 - Letter grade is determined using FN_LETTER_GRADE.
  R8 - Successful and rejected score attempts are logged.

  Author: Umwali Keza Kenia
==============================================================*/

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN NUMBER,
    p_message       OUT VARCHAR2
)
IS
    v_student_id enrollments.student_id%TYPE;
    v_course_id  enrollments.course_id%TYPE;
    v_old_score  enrollments.score%TYPE;
    v_score      NUMBER;
    v_grade      enrollments.grade%TYPE;
BEGIN

    SELECT
        MAX(student_id),
        MAX(course_id),
        MAX(score)
    INTO
        v_student_id,
        v_course_id,
        v_old_score
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;


    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN

        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' ||
            NVL(TO_CHAR(p_score), 'NULL') ||
            ' for enrollment ' || p_enrollment_id
        );

        p_message := 'Rejected: Score must be between 0 and 100';

    ELSE

        v_score := p_score;

        pr_round_score(v_score);

        v_grade := fn_letter_grade(v_score);

        UPDATE enrollments
        SET score = v_score,
            grade = v_grade
        WHERE enrollment_id = p_enrollment_id;


        IF SQL%ROWCOUNT = 1 THEN

            pr_log_action(
                'SCORE',
                v_student_id,
                v_course_id,
                'Old score: ' ||
                NVL(TO_CHAR(v_old_score), 'NULL') ||
                '; New score: ' || TO_CHAR(v_score)
            );

            p_message := 'Score saved: ' ||
                         TO_CHAR(v_score) ||
                         ' (' || v_grade || ')';

        ELSE

            pr_log_action(
                'SCORE_REJECTED',
                NULL,
                NULL,
                'Enrollment not found: ' || p_enrollment_id
            );

            p_message := 'Rejected: Enrollment not found';

        END IF;

    END IF;

END;
/


/*==============================================================
  2.5 PR_RECALCULATE_GPA
  Purpose:
  Recalculates a student's GPA using the average of graded
  course scores.
  Parameters:
  P_STUDENT_ID IN - Student ID.
  P_OLD_GPA    OUT - GPA before recalculation.
  P_NEW_GPA    OUT - GPA after recalculation.

  Rules:
  R7 - GPA is calculated using average score divided by 25,
       rounded to two decimal places, with a maximum of 4.00.
       If there are no graded courses, the current GPA remains.
  R8 - GPA changes are logged.

  Author: Umwali Keza Kenia
==============================================================*/

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
)
IS
    v_current_gpa  students.gpa%TYPE;
    v_average_score NUMBER;
BEGIN

    SELECT gpa
    INTO v_current_gpa
    FROM students
    WHERE student_id = p_student_id;

    p_old_gpa := v_current_gpa;

    v_average_score := fn_student_average(p_student_id);


    IF v_average_score IS NULL THEN

        p_new_gpa := v_current_gpa;

        RETURN;

    END IF;


    p_new_gpa := LEAST(
        ROUND(v_average_score / 25, 2),
        4.00
    );


    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN

        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'GPA changed from ' ||
            NVL(TO_CHAR(p_old_gpa), 'NULL') ||
            ' to ' ||
            NVL(TO_CHAR(p_new_gpa), 'NULL')
        );

    END IF;

END;
/


/*==============================================================
  PHASE 2 - TEST PR_ROUND_SCORE
==============================================================*/

SET SERVEROUTPUT ON;

DECLARE
    v_score NUMBER := 87.3;
BEGIN
    pr_round_score(v_score);

    DBMS_OUTPUT.PUT_LINE(
        'Rounded score: ' || v_score
    );
END;
/