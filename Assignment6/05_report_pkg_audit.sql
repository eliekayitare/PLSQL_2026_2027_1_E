-- ============================================================================
-- SCRIPT  : 05_report_pkg_audit.sql
-- PURPOSE : Phase 4 - Extend report_pkg with audit_report Procedure
-- AUTHOR  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ============================================================================

SET SERVEROUTPUT ON

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition calculation, academic reports, and enrollment audit report
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report, audit_report
-- Author  : Dufitimana Arsene Johnkelly | ID: 20251SEN009
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg;

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- ===========================================
    -- FUNCTION: tuition_for_credits
    -- Purpose : calculates tuition amount for a given credit count
    -- Params  : p_credits IN NUMBER
    -- Returns : NUMBER
    -- Rules   : Assignment 5 R10
    -- ===========================================
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ===========================================
    -- FUNCTION: tuition_for_student
    -- Purpose : sums Active enrollment credits for a student and delegates to tuition_for_credits
    -- Params  : p_student_id IN NUMBER
    -- Returns : NUMBER
    -- Rules   : Assignment 5 R10
    -- ===========================================
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- ===========================================
    -- PROCEDURE: student_transcript
    -- Purpose  : prints course-by-course transcript, GPA, credits, and tuition
    -- Params   : p_student_id IN NUMBER
    -- Rules    : Assignment 5 R6, R7, R10
    -- ===========================================
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        CURSOR cur_student_enr(cp_student_id NUMBER) IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.status
            FROM   enrollments e
            JOIN   courses c ON c.course_id = e.course_id
            WHERE  e.student_id = cp_student_id
            ORDER BY c.course_code;

        v_gpa            students.gpa%TYPE;
        v_active_credits NUMBER := 0;
        v_grade          VARCHAR2(2);
    BEGIN
        SELECT gpa
        INTO   v_gpa
        FROM   students
        WHERE  student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('==============================================================================');
        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT: ' || reg_util_pkg.student_name(p_student_id) ||
                             ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('==============================================================================');
        DBMS_OUTPUT.PUT_LINE(
            RPAD('CODE', 8) || ' | ' ||
            RPAD('COURSE NAME', 32) || ' | ' ||
            LPAD('CR', 2) || ' | ' ||
            RPAD('SCORE', 10) || ' | ' ||
            'GRADE'
        );
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));

        FOR r_enr IN cur_student_enr(p_student_id) LOOP
            v_grade := reg_util_pkg.letter_grade(r_enr.score);

            IF r_enr.status = reg_constants_pkg.c_enrollment_active THEN
                v_active_credits := v_active_credits + r_enr.credits;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(r_enr.course_code, 8) || ' | ' ||
                RPAD(r_enr.course_name, 32) || ' | ' ||
                LPAD(r_enr.credits, 2) || ' | ' ||
                RPAD(NVL(TO_CHAR(r_enr.score, 'FM990.0'), 'Not graded'), 10) || ' | ' ||
                NVL(v_grade, '-')
            );
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa, 'FM990.00'), 'N/A') ||
            ' | Active Credits: ' || v_active_credits ||
            ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
    END student_transcript;

    -- ===========================================
    -- PROCEDURE: course_report
    -- Purpose  : prints seats left and grade distribution per course using nested cursors
    -- Params   : p_department IN VARCHAR2 DEFAULT NULL
    -- Rules    : Assignment 5 R3, R6
    -- ===========================================
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR cur_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department
            FROM   courses
            WHERE  p_department IS NULL
            OR     UPPER(department) = UPPER(TRIM(p_department))
            ORDER BY department, course_code;

        CURSOR cur_enrollments(cp_course_id NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = cp_course_id;

        v_course   cur_courses%ROWTYPE;
        v_grade    VARCHAR2(2);
        v_a        PLS_INTEGER;
        v_b        PLS_INTEGER;
        v_c        PLS_INTEGER;
        v_d        PLS_INTEGER;
        v_f        PLS_INTEGER;
        v_ungraded PLS_INTEGER;
        v_found    BOOLEAN := FALSE;
    BEGIN
        OPEN cur_courses;
        LOOP
            FETCH cur_courses INTO v_course;
            EXIT WHEN cur_courses%NOTFOUND;

            v_found := TRUE;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0; v_ungraded := 0;

            FOR r_enr IN cur_enrollments(v_course.course_id) LOOP
                v_grade := reg_util_pkg.letter_grade(r_enr.score);

                IF v_grade IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSIF v_grade = reg_constants_pkg.c_grade_a THEN
                    v_a := v_a + 1;
                ELSIF v_grade = reg_constants_pkg.c_grade_b THEN
                    v_b := v_b + 1;
                ELSIF v_grade = reg_constants_pkg.c_grade_c THEN
                    v_c := v_c + 1;
                ELSIF v_grade = reg_constants_pkg.c_grade_d THEN
                    v_d := v_d + 1;
                ELSE
                    v_f := v_f + 1;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course.course_code, 8) || ' | ' ||
                RPAD(v_course.course_name, 30) || ' | Seats left: ' ||
                LPAD(reg_util_pkg.seats_left(v_course.course_id), 2) ||
                ' | A=' || v_a || ' B=' || v_b || ' C=' || v_c ||
                ' D=' || v_d || ' F=' || v_f || ' Ungraded=' || v_ungraded
            );
        END LOOP;
        CLOSE cur_courses;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || NVL(p_department, 'ALL'));
        END IF;
    END course_report;

    -- ===========================================
    -- PROCEDURE: audit_report
    -- Purpose  : prints enrollment audit history since p_since grouped by enrollment
    -- Params   : p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    -- Rules    : R7
    -- ===========================================
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        v_since TIMESTAMP := NVL(p_since, TRUNC(SYSTIMESTAMP));

        CURSOR cur_audited_enrollments IS
            SELECT ea.enrollment_id,
                   reg_util_pkg.student_name(MIN(ea.student_id))          AS student_name,
                   NVL(MAX(c.course_code), 'COURSE_' || MIN(ea.course_id)) AS course_code
            FROM   enrollment_audit ea
            LEFT JOIN courses c ON c.course_id = ea.course_id
            WHERE  ea.changed_at >= v_since
            GROUP BY ea.enrollment_id
            ORDER BY ea.enrollment_id;

        CURSOR cur_audit_rows(cp_enrollment_id NUMBER) IS
            SELECT action,
                   old_status,
                   new_status,
                   old_score,
                   new_score,
                   old_grade,
                   new_grade,
                   changed_by,
                   changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = cp_enrollment_id
            AND    changed_at >= v_since
            ORDER BY changed_at, audit_id;

        v_enr     cur_audited_enrollments%ROWTYPE;
        v_inserts PLS_INTEGER := 0;
        v_updates PLS_INTEGER := 0;
        v_deletes PLS_INTEGER := 0;
        v_found   BOOLEAN     := FALSE;
        v_line    VARCHAR2(400);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('==============================================================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT (since ' ||
                             TO_CHAR(v_since, 'YYYY-MM-DD HH24:MI:SS') || ')');
        DBMS_OUTPUT.PUT_LINE('==============================================================================');

        OPEN cur_audited_enrollments;
        LOOP
            FETCH cur_audited_enrollments INTO v_enr;
            EXIT WHEN cur_audited_enrollments%NOTFOUND;

            v_found := TRUE;
            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enr.enrollment_id || ' | ' ||
                v_enr.student_name || ' | ' || v_enr.course_code
            );

            FOR r_aud IN cur_audit_rows(v_enr.enrollment_id) LOOP
                CASE r_aud.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                END CASE;

                v_line := '  ' || r_aud.action;

                IF NVL(r_aud.old_status, '-') <> NVL(r_aud.new_status, '-') THEN
                    v_line := v_line || ' | status ' || NVL(r_aud.old_status, 'NULL') ||
                              ' -> ' || NVL(r_aud.new_status, 'NULL');
                END IF;

                IF r_aud.old_score IS NOT NULL OR r_aud.new_score IS NOT NULL THEN
                    v_line := v_line || ' | score ' ||
                              NVL(RTRIM(TO_CHAR(r_aud.old_score, 'FM990.09'), '.'), 'NULL') ||
                              ' -> ' ||
                              NVL(RTRIM(TO_CHAR(r_aud.new_score, 'FM990.09'), '.'), 'NULL');
                END IF;

                IF r_aud.old_grade IS NOT NULL OR r_aud.new_grade IS NOT NULL THEN
                    v_line := v_line || ' | grade ' ||
                              NVL(r_aud.old_grade, 'NULL') || ' -> ' ||
                              NVL(r_aud.new_grade, 'NULL');
                END IF;

                v_line := v_line || ' | by ' || r_aud.changed_by ||
                          ' at ' || TO_CHAR(r_aud.changed_at, 'HH24:MI:SS');

                DBMS_OUTPUT.PUT_LINE(v_line);
            END LOOP;
        END LOOP;
        CLOSE cur_audited_enrollments;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No audit rows recorded since ' ||
                                 TO_CHAR(v_since, 'YYYY-MM-DD HH24:MI:SS') || '.');
        END IF;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 78, '-'));
        DBMS_OUTPUT.PUT_LINE(
            'Audit Summary: Inserts = ' || v_inserts ||
            ', Updates = ' || v_updates ||
            ', Deletes = ' || v_deletes
        );
    END audit_report;

END report_pkg;
/

SHOW ERRORS PACKAGE BODY report_pkg;

-- Verification: Confirm report_pkg spec and body are VALID and audit_report runs
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER BY object_type;

BEGIN
    report_pkg.audit_report;
END;
/
