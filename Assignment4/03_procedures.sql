/*
Purpose: Record registrar activities in REGISTRAR_LOG.
Parameters:
p_action IN VARCHAR2 - type of action.
p_student_id IN NUMBER - student's ID.
p_course_id IN NUMBER - course ID, optional.
p_details IN VARCHAR2 - action details, optional.
Return: None.
Rules applied: R8, R9.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id IN NUMBER DEFAULT NULL,
    p_details IN VARCHAR2 DEFAULT NULL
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
END;
/





/*
Purpose: Round a score to the nearest 0.5.
Parameter: p_score IN OUT NUMBER.
Return: Updated score through the IN OUT parameter.
Rules applied: R5.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/




/*
Purpose: Enroll a student in a course.
Parameters:
p_student_id IN NUMBER - student's ID.
p_course_id IN NUMBER - course ID.
p_message OUT VARCHAR2 - enrollment result.
Return: Message through p_message.
Rules applied: R1, R2, R3, R4, R8, R9.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE PROCEDURE pr_enroll_student(
    p_student_id IN NUMBER,
    p_course_id IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_result VARCHAR2(50);
    v_student_name VARCHAR2(101);
    v_course_code VARCHAR2(10);
BEGIN
    -- Check enrollment requirements
    v_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_result = 'OK' THEN

        -- Get student name and course code
        v_student_name := fn_student_name(p_student_id);

        SELECT COURSE_CODE
        INTO v_course_code
        FROM COURSES
        WHERE COURSE_ID = p_course_id;

        -- Insert new enrollment
        INSERT INTO ENROLLMENTS (
            ENROLLMENT_ID,
            STUDENT_ID,
            COURSE_ID,
            ENROLLMENT_DATE,
            GRADE,
            SCORE,
            STATUS
        )
        VALUES (
            ENROLLMENT_SEQ.NEXTVAL,
            p_student_id,
            p_course_id,
            SYSDATE,
            NULL,
            NULL,
            'Active'
        );

        -- Record successful enrollment
        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Student enrolled successfully'
        );

        p_message := 'Enrolled: ' || v_student_name ||
                     ' in ' || v_course_code;

    ELSE

        -- Record rejected enrollment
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




/*
Purpose: Record and update a student's score and grade.
Parameters:
p_enrollment_id IN NUMBER - enrollment ID.
p_score IN NUMBER - score received.
p_message OUT VARCHAR2 - result message.
Return: Message through p_message.
Rules applied: R5, R6, R8, R9.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE PROCEDURE pr_record_score(
    p_enrollment_id IN NUMBER,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_score NUMBER;
    v_old_score NUMBER;
    v_student_id NUMBER;
    v_course_id NUMBER;
    v_grade VARCHAR2(2);
BEGIN
    -- Check score range
    IF p_score < 0 OR p_score > 100 THEN
        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Invalid score: ' || p_score
        );

        p_message := 'Rejected: score must be between 0 and 100';
        RETURN;
    END IF;

    -- Get previous score and enrollment details
    BEGIN
        SELECT STUDENT_ID, COURSE_ID, SCORE
        INTO v_student_id, v_course_id, v_old_score
        FROM ENROLLMENTS
        WHERE ENROLLMENT_ID = p_enrollment_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;

    -- Round the new score
    v_score := p_score;
    pr_round_score(v_score);

    -- Get letter grade
    v_grade := fn_letter_grade(v_score);

    -- Update enrollment
    UPDATE ENROLLMENTS
    SET SCORE = v_score,
        GRADE = v_grade
    WHERE ENROLLMENT_ID = p_enrollment_id;

    -- Check whether enrollment exists
    IF SQL%ROWCOUNT = 0 THEN

        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Enrollment not found: ' || p_enrollment_id
        );

        p_message := 'Rejected: enrollment not found';

    ELSE

        pr_log_action(
            'SCORE',
            v_student_id,
            v_course_id,
            'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
            ', New score: ' || TO_CHAR(v_score)
        );

        p_message := 'Score saved: ' || TO_CHAR(v_score) ||
                     ' (' || v_grade || ')';

    END IF;
END;
/





/*
Purpose: Recalculate and update a student's GPA.
Parameters:
p_student_id IN NUMBER - student's ID.
p_old_gpa OUT NUMBER - previous GPA.
p_new_gpa OUT NUMBER - recalculated GPA.
Return: Old and new GPA through OUT parameters.
Rules applied: R7, R8, R9.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa(
    p_student_id IN NUMBER,
    p_old_gpa OUT NUMBER,
    p_new_gpa OUT NUMBER
)
IS
    v_average NUMBER;
BEGIN
    -- Get the current GPA
    SELECT GPA
    INTO p_old_gpa
    FROM STUDENTS
    WHERE STUDENT_ID = p_student_id;

    -- Calculate average of graded courses
    v_average := fn_student_average(p_student_id);

    -- If there are no graded courses, keep current GPA
    IF v_average IS NULL THEN
        p_new_gpa := p_old_gpa;

    ELSE
        -- Calculate new GPA
        p_new_gpa := ROUND(v_average / 25, 2);

        -- Update only if GPA has changed
        IF NVL(p_old_gpa, -1) <> p_new_gpa THEN

            UPDATE STUDENTS
            SET GPA = p_new_gpa
            WHERE STUDENT_ID = p_student_id;

            -- Record GPA change
            pr_log_action(
                'GPA_UPDATE',
                p_student_id,
                NULL,
                'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'NULL') ||
                ', New GPA: ' || TO_CHAR(p_new_gpa)
            );

        END IF;
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        p_old_gpa := NULL;
        p_new_gpa := NULL;
END;
/

