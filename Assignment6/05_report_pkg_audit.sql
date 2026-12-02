-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : Calculate tuition and print student and course reports
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report
-- Author  : Ghislaine Isimbi | ID: 28036
-- ===========================================

SET SERVEROUTPUT ON

CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
    
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );
END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- Calculates tuition for p_credits at the shared rate (R10).
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- Calculates tuition for Active enrollments of p_student_id (R10).
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
        v_active_status enrollments.status%TYPE :=
            reg_constants_pkg.c_enrollment_active;
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON c.course_id = e.course_id
        WHERE e.student_id = p_student_id
          AND e.status = v_active_status;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    -- Prints courses, GPA, total transcript credits and tuition for p_student_id (R10).
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        CURSOR cur_transcript IS
            SELECT c.course_code, c.course_name, c.credits,
                   e.score, e.grade
            FROM enrollments e
            JOIN courses c ON c.course_id = e.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code, e.enrollment_id;

        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
    BEGIN
        BEGIN
            SELECT gpa
            INTO v_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE(
            'Transcript for ' || reg_util_pkg.student_name(p_student_id)
        );

        FOR course_row IN cur_transcript LOOP
            DBMS_OUTPUT.PUT_LINE(
                course_row.course_code || ' | '
                || course_row.course_name || ' | '
                || course_row.credits || ' credits | '
                || NVL(TO_CHAR(course_row.score), 'Not graded') || ' | '
                || NVL(course_row.grade, '-')
            );

            v_total_credits := v_total_credits + NVL(course_row.credits, 0);
        END LOOP;

        DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa, 'FM0D00'), '-'));
        DBMS_OUTPUT.PUT_LINE('Total transcript credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE(
            'Tuition: ' || reg_util_pkg.format_rwf(
                tuition_for_student(p_student_id)
            )
        );
    END student_transcript;

    -- Prints available seats and score-based grades for p_department (R3, R6).
    -- A NULL department includes all courses.
    PROCEDURE course_report(p_department IN VARCHAR2) IS
        CURSOR cur_courses IS
            SELECT course_id, course_code, course_name
            FROM courses
            WHERE p_department IS NULL
               OR UPPER(TRIM(department)) = UPPER(TRIM(p_department))
            ORDER BY course_code, course_id;

        CURSOR cur_enrollments(p_report_course_id IN NUMBER) IS
            SELECT score
            FROM enrollments
            WHERE course_id = p_report_course_id;

        v_course   cur_courses%ROWTYPE;
        v_a        PLS_INTEGER;
        v_b        PLS_INTEGER;
        v_c        PLS_INTEGER;
        v_d        PLS_INTEGER;
        v_f        PLS_INTEGER;
        v_ungraded PLS_INTEGER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            'Course report: ' || NVL(p_department, 'All departments')
        );

        OPEN cur_courses;
        LOOP
            FETCH cur_courses INTO v_course;
            EXIT WHEN cur_courses%NOTFOUND;

            v_a := 0;
            v_b := 0;
            v_c := 0;
            v_d := 0;
            v_f := 0;
            v_ungraded := 0;

            FOR enrollment_row IN cur_enrollments(v_course.course_id) LOOP
                CASE reg_util_pkg.letter_grade(enrollment_row.score)
                    WHEN reg_constants_pkg.c_grade_a THEN v_a := v_a + 1;
                    WHEN reg_constants_pkg.c_grade_b THEN v_b := v_b + 1;
                    WHEN reg_constants_pkg.c_grade_c THEN v_c := v_c + 1;
                    WHEN reg_constants_pkg.c_grade_d THEN v_d := v_d + 1;
                    WHEN reg_constants_pkg.c_grade_f THEN v_f := v_f + 1;
                    ELSE v_ungraded := v_ungraded + 1;
                END CASE;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' | ' || v_course.course_name
                || ' | Seats left=' || reg_util_pkg.seats_left(v_course.course_id)
                || ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c
                || ' D=' || v_d || ' F=' || v_f || ' Ungraded=' || v_ungraded
            );
        END LOOP;
        CLOSE cur_courses;
    END course_report;
    
        PROCEDURE audit_report(p_since IN TIMESTAMP) IS
        CURSOR cur_enrollments IS
            SELECT DISTINCT enrollment_id
            FROM enrollment_audit
            WHERE changed_at >= p_since
            ORDER BY enrollment_id;

        CURSOR cur_changes(p_enrollment_id IN NUMBER) IS
            SELECT a.action, a.old_score, a.new_score,
                   a.old_grade, a.new_grade, a.changed_by, a.changed_at,
                   CASE
                       WHEN s.student_id IS NOT NULL
                       THEN s.first_name || ' ' || s.last_name
                   END AS student_name,
                   c.course_code
            FROM enrollment_audit a
            LEFT JOIN students s ON s.student_id = a.student_id
            LEFT JOIN courses c ON c.course_id = a.course_id
            WHERE a.enrollment_id = p_enrollment_id
              AND a.changed_at >= p_since
            ORDER BY a.changed_at, a.audit_id;

        v_enrollment   cur_enrollments%ROWTYPE;
        v_inserts      PLS_INTEGER := 0;
        v_updates      PLS_INTEGER := 0;
        v_deletes      PLS_INTEGER := 0;
        v_first_change BOOLEAN;
    BEGIN
        OPEN cur_enrollments;
        LOOP
            FETCH cur_enrollments INTO v_enrollment;
            EXIT WHEN cur_enrollments%NOTFOUND;

            v_first_change := TRUE;

            FOR change_row IN cur_changes(v_enrollment.enrollment_id) LOOP
                IF v_first_change THEN
                    DBMS_OUTPUT.PUT_LINE(
                        'Enrollment ' || v_enrollment.enrollment_id
                        || ' | ' || NVL(change_row.student_name, '(student unavailable)')
                        || ' | ' || NVL(change_row.course_code, '(course unavailable)')
                    );
                    v_first_change := FALSE;
                END IF;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || change_row.action
                    || ' | score ' || NVL(TO_CHAR(change_row.old_score), 'NULL')
                    || ' -> ' || NVL(TO_CHAR(change_row.new_score), 'NULL')
                    || ' | grade ' || NVL(change_row.old_grade, 'NULL')
                    || ' -> ' || NVL(change_row.new_grade, 'NULL')
                    || ' | by ' || change_row.changed_by
                    || ' at ' || TO_CHAR(change_row.changed_at, 'HH24:MI:SS')
                );

                CASE change_row.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                END CASE;
            END LOOP;
        END LOOP;
        CLOSE cur_enrollments;

        DBMS_OUTPUT.PUT_LINE(
            'Total inserts: ' || v_inserts
            || ' | updates: ' || v_updates
            || ' | deletes: ' || v_deletes
        );
    END audit_report;

END report_pkg;

/

SHOW ERRORS PACKAGE BODY report_pkg



