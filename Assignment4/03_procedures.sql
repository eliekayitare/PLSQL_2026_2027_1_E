-- 2.1 pr_log_action

CREATE OR REPLACE PROCEDURE pr_log_action (
    p_action IN VARCHAR2,
    p_student_id IN NUMBER,
    p_course_id IN NUMBER DEFAULT NULL,
    p_details IN VARCHAR2 DEFAULT NULL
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

-- 2.2 pr_round_score
-- Purpose: Round a score to the nearest 0.5
-- Parameter: p_score IN OUT NUMBER
-- Rule: R5

CREATE OR REPLACE PROCEDURE pr_round_score (
    p_score IN OUT NUMBER
)
IS
BEGIN
    p_score := ROUND(p_score * 2) / 2;
END;
/

-- 2.3 pr_enroll_student

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN NUMBER,
    p_course_id IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_result VARCHAR2(100);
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

        SELECT fn_student_name(p_student_id), course_code
        INTO v_student_name, v_course_code
        FROM courses
        WHERE course_id = p_course_id;

        pr_log_action(
            'ENROLL',
            p_student_id,
            p_course_id,
            'Enrollment successful'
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


-- 2.4 pr_record_score

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN NUMBER,
    p_score IN NUMBER,
    p_message OUT VARCHAR2
)
IS
    v_student_id NUMBER;
    v_course_id NUMBER;
    v_old_score NUMBER;
    v_new_score NUMBER;
    v_count NUMBER;
BEGIN
    SELECT COUNT(*), MAX(student_id), MAX(course_id), MAX(score)
    INTO v_count, v_student_id, v_course_id, v_old_score
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    IF p_score < 0 OR p_score > 100 THEN
        pr_log_action(
            'SCORE_REJECTED',
            v_student_id,
            v_course_id,
            'Invalid score: ' || p_score
        );

        p_message := 'Rejected: Score must be between 0 and 100';

    ELSIF v_count = 0 THEN
        pr_log_action(
            'SCORE_REJECTED',
            NULL,
            NULL,
            'Enrollment not found: ' || p_enrollment_id
        );

        p_message := 'Rejected: Enrollment not found';

    ELSE
        v_new_score := p_score;

        pr_round_score(v_new_score);

        UPDATE enrollments
        SET score = v_new_score,
            grade = fn_letter_grade(v_new_score)
        WHERE enrollment_id = p_enrollment_id;

        IF SQL%ROWCOUNT = 1 THEN
            pr_log_action(
                'SCORE',
                v_student_id,
                v_course_id,
                'Old score: ' || NVL(TO_CHAR(v_old_score), 'NULL') ||
                ', New score: ' || v_new_score
            );

            p_message := 'Score saved: ' || v_new_score ||
                         ' (' || fn_letter_grade(v_new_score) || ')';
        END IF;
    END IF;
END;
/

-- 2.5  pr_recalculate_gpa.
CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN NUMBER,
    p_old_gpa OUT NUMBER,
    p_new_gpa OUT NUMBER
)
IS
    v_current_gpa NUMBER(3,2);
BEGIN
    SELECT gpa
    INTO v_current_gpa
    FROM students
    WHERE student_id = p_student_id;

    p_old_gpa := v_current_gpa;
   p_new_gpa := LEAST(ROUND(fn_student_average(p_student_id) / 25, 2), 4.00);

    IF p_new_gpa IS NOT NULL AND p_new_gpa <> p_old_gpa THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            'GPA_UPDATE',
            p_student_id,
            NULL,
            'Old GPA: ' || p_old_gpa || ', New GPA: ' || p_new_gpa
        );
    ELSE
        p_new_gpa := p_old_gpa;
    END IF;
END;
/