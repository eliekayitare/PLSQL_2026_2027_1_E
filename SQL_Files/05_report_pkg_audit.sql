-- ===========================================
-- FILE    : 05_report_pkg_audit.sql
-- Purpose : Phase 4 - report_pkg from Assignment 5, re-created
--           with the new audit_report procedure
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
SET SERVEROUTPUT ON
SET ECHO ON

-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition (R10 of A5), transcript, course report and
--           the ENROLLMENT_AUDIT report (R7 of A6)
-- Public  : tuition_for_student, tuition_for_credits,
--           student_transcript, course_report, audit_report
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS

    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

    -- NEW in Assignment 6
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- -------------------------------------------
    -- FUNCTION: tuition_for_credits
    -- Purpose : price of a number of credits
    -- Params  : p_credits IN NUMBER
    -- Returns : credits * tuition rate (NULL credits count as 0)
    -- -------------------------------------------
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- -------------------------------------------
    -- FUNCTION: tuition_for_student
    -- Purpose : tuition over a student's Active enrollments
    -- Params  : p_student_id IN NUMBER
    -- Returns : tuition in RWF (0 if no Active enrollments)
    -- -------------------------------------------
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT SUM(c.credits)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses     c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- -------------------------------------------
    -- PROCEDURE: student_transcript
    -- Purpose : one line per course, then GPA, credits, tuition
    -- Params  : p_student_id IN NUMBER
    -- -------------------------------------------
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa     students.gpa%TYPE;
        v_credits NUMBER := 0;
        v_score   VARCHAR2(12);
    BEGIN
        BEGIN
            SELECT gpa INTO v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Unknown student: ' || p_student_id);
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT - '
            || reg_util_pkg.student_name(p_student_id)
            || ' (' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 30)
            || RPAD('Cr', 4) || RPAD('Score', 12) || 'Grade');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));

        FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                         e.score, e.status
                  FROM   enrollments e
                  JOIN   courses     c ON c.course_id = e.course_id
                  WHERE  e.student_id = p_student_id
                  ORDER  BY c.course_code)
        LOOP
            IF r.score IS NULL THEN
                v_score := 'Not graded';
            ELSE
                v_score := TO_CHAR(r.score);
            END IF;

            DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9)
                || RPAD(r.course_name, 30)
                || RPAD(r.credits, 4)
                || RPAD(v_score, 12)
                || NVL(reg_util_pkg.letter_grade(r.score), '-'));

            IF r.status = reg_constants_pkg.c_status_active THEN
                v_credits := v_credits + r.credits;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));
        DBMS_OUTPUT.PUT_LINE('GPA           : ' || TO_CHAR(v_gpa, 'FM0.00'));
        DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition       : '
            || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    END student_transcript;

    -- -------------------------------------------
    -- PROCEDURE: course_report
    -- Purpose : per course: seats left and grade distribution
    -- Params  : p_department IN VARCHAR2 (NULL = all departments)
    -- -------------------------------------------
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS

        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department
            FROM   courses
            WHERE  p_department IS NULL
            OR     department = p_department
            ORDER  BY department, course_code;

        CURSOR c_enr(cp_course_id NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = cp_course_id;

        r_course  c_courses%ROWTYPE;

        v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
        v_ungraded NUMBER;
        v_courses  NUMBER := 0;
        v_t_a NUMBER := 0; v_t_b NUMBER := 0; v_t_c NUMBER := 0;
        v_t_d NUMBER := 0; v_t_f NUMBER := 0; v_t_ungraded NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - '
            || NVL(p_department, 'All departments'));
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 30)
            || RPAD('Seats', 7) || 'A  B  C  D  F  Ungraded');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 72, '-'));

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO r_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_courses := v_courses + 1;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
            v_ungraded := 0;

            FOR r_enr IN c_enr(r_course.course_id) LOOP
                CASE reg_util_pkg.letter_grade(r_enr.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                    ELSE v_ungraded := v_ungraded + 1;
                END CASE;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(RPAD(r_course.course_code, 9)
                || RPAD(r_course.course_name, 30)
                || RPAD(reg_util_pkg.seats_left(r_course.course_id), 7)
                || RPAD(v_a, 3) || RPAD(v_b, 3) || RPAD(v_c, 3)
                || RPAD(v_d, 3) || RPAD(v_f, 3) || v_ungraded);

            v_t_a := v_t_a + v_a;  v_t_b := v_t_b + v_b;
            v_t_c := v_t_c + v_c;  v_t_d := v_t_d + v_d;
            v_t_f := v_t_f + v_f;  v_t_ungraded := v_t_ungraded + v_ungraded;
        END LOOP;
        CLOSE c_courses;

        IF v_courses = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found.');
        ELSE
            DBMS_OUTPUT.PUT_LINE(RPAD('-', 72, '-'));
            DBMS_OUTPUT.PUT_LINE(RPAD('TOTAL (' || v_courses || ' courses)', 46)
                || RPAD(v_t_a, 3) || RPAD(v_t_b, 3) || RPAD(v_t_c, 3)
                || RPAD(v_t_d, 3) || RPAD(v_t_f, 3) || v_t_ungraded);
        END IF;
    END course_report;

    -- -------------------------------------------
    -- PROCEDURE: audit_report (NEW)
    -- Purpose : prints every audited change since p_since, grouped
    --           by enrollment, then the number of I / U / D rows
    -- Params  : p_since IN TIMESTAMP (default: start of today)
    -- Rules   : R7; explicit outer cursor + parameterised inner cursor
    -- -------------------------------------------
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS

        -- outer cursor: one row per enrollment that has audit rows.
        -- student and course come from the audit row itself, so a
        -- deleted enrollment can still be reported.
        CURSOR c_enr IS
            SELECT enrollment_id,
                   MAX(student_id) AS student_id,
                   MAX(course_id)  AS course_id
            FROM   enrollment_audit
            WHERE  changed_at >= p_since
            GROUP  BY enrollment_id
            ORDER  BY enrollment_id;

        -- inner cursor: the changes of ONE enrollment, oldest first
        CURSOR c_changes(p_enrollment_id NUMBER) IS
            SELECT action, old_status, new_status, old_score, new_score,
                   old_grade, new_grade, changed_by, changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = p_enrollment_id
            AND    changed_at   >= p_since
            ORDER  BY changed_at, audit_id;

        r_enr  c_enr%ROWTYPE;
        v_code courses.course_code%TYPE;
        v_ins  NUMBER := 0;
        v_upd  NUMBER := 0;
        v_del  NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('AUDIT REPORT since '
            || TO_CHAR(p_since, 'DD-MON-YYYY HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 72, '-'));

        OPEN c_enr;
        LOOP
            FETCH c_enr INTO r_enr;
            EXIT WHEN c_enr%NOTFOUND;

            BEGIN
                SELECT course_code INTO v_code
                FROM   courses
                WHERE  course_id = r_enr.course_id;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_code := 'unknown course';
            END;

            DBMS_OUTPUT.PUT_LINE('Enrollment ' || r_enr.enrollment_id
                || ' | ' || reg_util_pkg.student_name(r_enr.student_id)
                || ' | ' || v_code);

            FOR r IN c_changes(r_enr.enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE('  ' || r.action
                    || ' | status ' || NVL(r.old_status, '-')
                    || ' -> '       || NVL(r.new_status, '-')
                    || ' | score '  || NVL(TO_CHAR(r.old_score), '-')
                    || ' -> '       || NVL(TO_CHAR(r.new_score), '-')
                    || ' | grade '  || NVL(r.old_grade, '-')
                    || ' -> '       || NVL(r.new_grade, '-')
                    || ' | by '     || r.changed_by
                    || ' at '       || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

                -- count each kind of change
                CASE r.action
                    WHEN trg_support_pkg.c_act_insert THEN v_ins := v_ins + 1;
                    WHEN trg_support_pkg.c_act_update THEN v_upd := v_upd + 1;
                    ELSE v_del := v_del + 1;
                END CASE;
            END LOOP;
        END LOOP;
        CLOSE c_enr;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 72, '-'));
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_ins || ' | Updates: ' || v_upd
            || ' | Deletes: ' || v_del);
    END audit_report;

END report_pkg;
/

COLUMN object_name FORMAT A20
COLUMN object_type FORMAT A15
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG';

-- -------------------------------------------
-- Phase 4 test: insert, update, delete one enrollment and fix the
-- grade of enrollment 16, then print the report (rolled back)
-- -------------------------------------------
DECLARE
    v_start TIMESTAMP := SYSTIMESTAMP;
    v_eid   enrollments.enrollment_id%TYPE;
BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103)
    RETURNING enrollment_id INTO v_eid;
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_eid;
    DELETE FROM enrollments WHERE enrollment_id = v_eid;

    UPDATE enrollments SET score = score WHERE enrollment_id = 16;

    report_pkg.audit_report(v_start);
END;
/

ROLLBACK;
