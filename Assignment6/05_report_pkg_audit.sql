-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10), student transcript, course report and
--           the ENROLLMENT_AUDIT report (Assignment 6, R7)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report, audit_report
-- Author  : Abijuru Annabelle Marie Pierre | ID: 28929
-- ===========================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 250
SET PAGESIZE 100

CREATE OR REPLACE PACKAGE report_pkg IS

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/
SHOW ERRORS PACKAGE report_pkg

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- -------------------------------------------
    -- tuition_for_credits
    -- Purpose : tuition for a number of credits
    -- Params  : p_credits IN (NULL counts as 0)
    -- Rules   : R10 (rate from reg_constants_pkg)
    -- -------------------------------------------
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- -------------------------------------------
    -- tuition_for_student
    -- Purpose : tuition of one student over his Active enrollments
    -- Params  : p_student_id IN
    -- Returns : the amount (0 with no enrollments, NULL if no such student)
    -- Rules   : R10 ; calls tuition_for_credits
    -- -------------------------------------------
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_exists  PLS_INTEGER;
        v_credits NUMBER;
    BEGIN
        SELECT COUNT(*)
        INTO   v_exists
        FROM   students
        WHERE  student_id = p_student_id;

        IF v_exists = 0 THEN
            RETURN NULL;
        END IF;

        SELECT NVL(SUM(c.credits), 0)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- -------------------------------------------
    -- student_transcript
    -- Purpose : print one line per course, then GPA, credits, tuition
    -- Params  : p_student_id IN
    -- Rules   : R6 (grade), R10 (tuition) ; cursor FOR loop
    -- -------------------------------------------
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        CURSOR c_courses (cp_student_id NUMBER) IS
            SELECT c.course_code, c.course_name, c.credits, e.score, e.status
            FROM   enrollments e
            JOIN   courses c ON c.course_id = e.course_id
            WHERE  e.student_id = cp_student_id
            ORDER BY c.course_code;

        v_gpa            students.gpa%TYPE;
        v_total_credits  NUMBER := 0;
        v_lines          PLS_INTEGER := 0;
        v_score_text     VARCHAR2(20);
    BEGIN
        BEGIN
            SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('===== Transcript: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (' || p_student_id || ') =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 32) || LPAD('Credits', 8)
                             || LPAD('Score', 12) || LPAD('Grade', 7));

        FOR r IN c_courses(p_student_id) LOOP
            v_lines := v_lines + 1;

            IF r.status = reg_constants_pkg.c_enrollment_active THEN
                v_total_credits := v_total_credits + NVL(r.credits, 0);
            END IF;

            IF r.score IS NULL THEN
                v_score_text := 'Not graded';
            ELSE
                v_score_text := TO_CHAR(r.score);
            END IF;

            DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9)
                                 || RPAD(SUBSTR(r.course_name, 1, 31), 32)
                                 || LPAD(TO_CHAR(r.credits), 8)
                                 || LPAD(v_score_text, 12)
                                 || LPAD(NVL(reg_util_pkg.letter_grade(r.score), '-'), 7));
        END LOOP;

        IF v_lines = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('GPA            : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'Not set'));
        DBMS_OUTPUT.PUT_LINE('Total credits  : ' || v_total_credits || ' (Active enrollments)');
        DBMS_OUTPUT.PUT_LINE('Tuition        : '
                             || reg_util_pkg.format_rwf(tuition_for_credits(v_total_credits)));
    END student_transcript;

    -- -------------------------------------------
    -- course_report
    -- Purpose : for each course of a department, print seats left and
    --           the grade distribution
    -- Params  : p_department IN (NULL = all departments)
    -- Rules   : R3 (seats_left), R6 (letter_grade) ;
    --           explicit outer cursor + inner cursor with a parameter
    -- -------------------------------------------
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_course_list IS
            SELECT course_id, course_code, course_name, department, max_students
            FROM   courses
            WHERE  p_department IS NULL
            OR     UPPER(department) = UPPER(TRIM(p_department))
            ORDER BY department, course_code;

        CURSOR c_scores (cp_course_id NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = cp_course_id;

        r_course    c_course_list%ROWTYPE;
        v_a         PLS_INTEGER;
        v_b         PLS_INTEGER;
        v_c         PLS_INTEGER;
        v_d         PLS_INTEGER;
        v_f         PLS_INTEGER;
        v_ungraded  PLS_INTEGER;
        v_courses   PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== Course report: ' || NVL(p_department, 'All departments') || ' =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 30) || LPAD('Max', 5)
                             || LPAD('Left', 6) || LPAD('A', 4) || LPAD('B', 4) || LPAD('C', 4)
                             || LPAD('D', 4) || LPAD('F', 4) || LPAD('Ungraded', 10));

        OPEN c_course_list;
        LOOP
            FETCH c_course_list INTO r_course;
            EXIT WHEN c_course_list%NOTFOUND;

            v_courses  := v_courses + 1;
            v_a        := 0;
            v_b        := 0;
            v_c        := 0;
            v_d        := 0;
            v_f        := 0;
            v_ungraded := 0;

            FOR r_score IN c_scores(r_course.course_id) LOOP
                CASE reg_util_pkg.letter_grade(r_score.score)
                    WHEN reg_constants_pkg.c_letter_a THEN v_a := v_a + 1;
                    WHEN reg_constants_pkg.c_letter_b THEN v_b := v_b + 1;
                    WHEN reg_constants_pkg.c_letter_c THEN v_c := v_c + 1;
                    WHEN reg_constants_pkg.c_letter_d THEN v_d := v_d + 1;
                    WHEN reg_constants_pkg.c_letter_f THEN v_f := v_f + 1;
                    ELSE v_ungraded := v_ungraded + 1;
                END CASE;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(RPAD(r_course.course_code, 9)
                                 || RPAD(SUBSTR(r_course.course_name, 1, 29), 30)
                                 || LPAD(TO_CHAR(r_course.max_students), 5)
                                 || LPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(r_course.course_id)), '-'), 6)
                                 || LPAD(v_a, 4) || LPAD(v_b, 4) || LPAD(v_c, 4)
                                 || LPAD(v_d, 4) || LPAD(v_f, 4) || LPAD(v_ungraded, 10));
        END LOOP;
        CLOSE c_course_list;

        IF v_courses = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found.');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            IF c_course_list%ISOPEN THEN
                CLOSE c_course_list;
            END IF;
            RAISE;
    END course_report;

    -- -------------------------------------------
    -- audit_report
    -- Purpose : print every change recorded in ENROLLMENT_AUDIT since
    --           p_since, grouped by enrollment, then the totals
    -- Params  : p_since IN (default: start of today)
    -- Rules   : R7 ; explicit outer cursor + inner cursor with a
    --           parameter in a cursor FOR loop, CASE counters
    -- -------------------------------------------
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        CURSOR c_enrollments IS
            SELECT a.enrollment_id,
                   MAX(a.student_id) AS student_id,
                   MAX(c.course_code) AS course_code
            FROM   enrollment_audit a
            LEFT JOIN courses c ON c.course_id = a.course_id
            WHERE  a.changed_at >= p_since
            GROUP BY a.enrollment_id
            ORDER BY a.enrollment_id;

        CURSOR c_changes (p_enrollment_id NUMBER) IS
            SELECT action, old_status, new_status, old_score, new_score,
                   old_grade, new_grade, changed_by, changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = p_enrollment_id
            AND    changed_at   >= p_since
            ORDER BY changed_at, audit_id;

        r_enr       c_enrollments%ROWTYPE;
        v_inserts   PLS_INTEGER := 0;
        v_updates   PLS_INTEGER := 0;
        v_deletes   PLS_INTEGER := 0;
        v_found     PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== Audit report since ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ' =====');

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO r_enr;
            EXIT WHEN c_enrollments%NOTFOUND;

            v_found := v_found + 1;
            DBMS_OUTPUT.PUT_LINE('Enrollment ' || r_enr.enrollment_id
                                 || ' | ' || reg_util_pkg.student_name(r_enr.student_id)
                                 || ' | ' || NVL(r_enr.course_code, '?'));

            FOR r IN c_changes(r_enr.enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE('   ' || r.action
                                     || ' | status ' || NVL(r.old_status, '-') || ' -> ' || NVL(r.new_status, '-')
                                     || ' | score '  || NVL(TO_CHAR(r.old_score), '-') || ' -> ' || NVL(TO_CHAR(r.new_score), '-')
                                     || ' | grade '  || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-')
                                     || ' | by ' || r.changed_by
                                     || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

                v_inserts := v_inserts + CASE r.action WHEN trg_support_pkg.c_action_insert THEN 1 ELSE 0 END;
                v_updates := v_updates + CASE r.action WHEN trg_support_pkg.c_action_update THEN 1 ELSE 0 END;
                v_deletes := v_deletes + CASE r.action WHEN trg_support_pkg.c_action_delete THEN 1 ELSE 0 END;
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        IF v_found = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No changes recorded.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('Totals: ' || v_inserts || ' insert(s), '
                             || v_updates || ' update(s), ' || v_deletes || ' delete(s)');
    EXCEPTION
        WHEN OTHERS THEN
            IF c_enrollments%ISOPEN THEN
                CLOSE c_enrollments;
            END IF;
            RAISE;
    END audit_report;

END report_pkg;
/
SHOW ERRORS PACKAGE BODY report_pkg

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER BY object_type;

PROMPT ===== Test: audit_report with an UPDATE, an INSERT and a DELETE, then ROLLBACK =====

DECLARE
    v_start TIMESTAMP := SYSTIMESTAMP;
    v_id    enrollments.enrollment_id%TYPE;
BEGIN
    UPDATE enrollments
    SET    score = score
    WHERE  enrollment_id = (SELECT MIN(enrollment_id) FROM enrollments WHERE score IS NOT NULL);

    SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_id FROM enrollments;
    INSERT INTO enrollments (enrollment_id, student_id, course_id) VALUES (v_id, 1010, 103);
    UPDATE enrollments SET score = 77.8 WHERE enrollment_id = v_id;
    DELETE FROM enrollments WHERE enrollment_id = v_id;

    report_pkg.audit_report(v_start);
    ROLLBACK;
END;
/

PROMPT ===== The Assignment 5 procedures still work =====

BEGIN
    report_pkg.student_transcript(1001);
END;
/