-- =====================================================================
-- FILE   : 05_report_pkg_audit.sql
-- PHASE  : 4 - Audit Report 
-- AUTHOR : Hornella Murerwa | ID: 28229
-- COURSE : INSY 8311 - Database Development with PL/SQL
-- =====================================================================
-- Re-creates report_pkg from Assignment 5 and ADDS the audit_report
-- procedure.  Uses an explicit outer cursor + a parameterised inner
-- cursor processed with a cursor FOR loop, and ends with the I / U / D
-- counts built from a CASE inside the loop.
-- =====================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- ----------------------------------------------------------------
-- SPECIFICATION
-- ----------------------------------------------------------------
CREATE OR REPLACE PACKAGE report_pkg AS
    -- ==========================================================
    -- PACKAGE : report_pkg
    -- Purpose : Tuition (R10), transcript, course report, and the
    --           new AUDIT REPORT added for Assignment 6.
    -- Public  : tuition_for_credits, tuition_for_student,
    --           student_transcript, course_report, audit_report
    -- Author  : Hornella Murerwa | ID: 28229
    -- ==========================================================

    FUNCTION tuition_for_credits (p_credits    IN NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript (p_student_id IN NUMBER);
    PROCEDURE course_report      (p_department IN VARCHAR2 DEFAULT NULL);

    PROCEDURE audit_report       (p_since      IN TIMESTAMP
                                                  DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/
SHOW ERRORS

-- ----------------------------------------------------------------
-- BODY
-- ----------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY report_pkg AS

    ------------------------------------------------------------
    -- tuition_for_credits  (R10)
    ------------------------------------------------------------
    FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits,0) * reg_constants_pkg.c_tuition_rate;
    END tuition_for_credits;

    ------------------------------------------------------------
    -- tuition_for_student (R10)
    ------------------------------------------------------------
    FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses     c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enrol_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    ------------------------------------------------------------
    -- student_transcript  (unchanged from Assignment 5)
    ------------------------------------------------------------
    PROCEDURE student_transcript (p_student_id IN NUMBER) IS
        v_name     VARCHAR2(100);
        v_gpa      students.gpa%TYPE;
        v_credits  NUMBER := 0;
    BEGIN
        v_name := reg_util_pkg.student_name(p_student_id);

        BEGIN
            SELECT NVL(gpa,0) INTO v_gpa
            FROM   students WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ' || p_student_id || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('===== Transcript : ' || v_name
                             || ' (ID ' || p_student_id || ') =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('CODE',8) || RPAD('COURSE NAME',30)
                             || RPAD('CR',4) || RPAD('SCORE',8) || 'GR');
        DBMS_OUTPUT.PUT_LINE(RPAD('-',55,'-'));

        FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                         e.score, e.status
                  FROM   enrollments e
                  JOIN   courses     c ON c.course_id = e.course_id
                  WHERE  e.student_id = p_student_id
                  ORDER  BY c.course_code) LOOP

            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.course_code, 8) ||
                RPAD(SUBSTR(r.course_name,1,28), 30) ||
                RPAD(r.credits, 4) ||
                RPAD(NVL(TO_CHAR(r.score),'Not graded'), 8) ||
                NVL(reg_util_pkg.letter_grade(r.score),'-'));

            IF r.status = reg_constants_pkg.c_enrol_active THEN
                v_credits := v_credits + r.credits;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD('-',55,'-'));
        DBMS_OUTPUT.PUT_LINE('GPA           : ' || v_gpa);
        DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition       : '
            || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    END student_transcript;

    ------------------------------------------------------------
    -- course_report  (unchanged from Assignment 5 - uses
    -- COURSES.DEPARTMENT directly)
    ------------------------------------------------------------
    PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses (cp_dept VARCHAR2) IS
            SELECT course_id, course_code, course_name,
                   credits, max_students, department
            FROM   courses
            WHERE  cp_dept IS NULL
               OR  department = cp_dept
            ORDER  BY department, course_code;

        CURSOR c_enr (cp_course_id NUMBER) IS
            SELECT score FROM enrollments WHERE course_id = cp_course_id;

        r_c       c_courses%ROWTYPE;
        r_e       c_enr%ROWTYPE;
        v_a NUMBER; v_b NUMBER; v_cg NUMBER; v_d NUMBER; v_f NUMBER; v_u NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== Course Report '
            || CASE WHEN p_department IS NULL THEN '(ALL departments)'
                    ELSE '(' || p_department || ')' END || ' =====');

        OPEN c_courses(p_department);
        LOOP
            FETCH c_courses INTO r_c;
            EXIT WHEN c_courses%NOTFOUND;

            v_a := 0; v_b := 0; v_cg := 0; v_d := 0; v_f := 0; v_u := 0;

            OPEN c_enr(r_c.course_id);
            LOOP
                FETCH c_enr INTO r_e;
                EXIT WHEN c_enr%NOTFOUND;

                CASE reg_util_pkg.letter_grade(r_e.score)
                    WHEN 'A' THEN v_a  := v_a  + 1;
                    WHEN 'B' THEN v_b  := v_b  + 1;
                    WHEN 'C' THEN v_cg := v_cg + 1;
                    WHEN 'D' THEN v_d  := v_d  + 1;
                    WHEN 'F' THEN v_f  := v_f  + 1;
                    ELSE          v_u  := v_u  + 1;
                END CASE;
            END LOOP;
            CLOSE c_enr;

            DBMS_OUTPUT.PUT_LINE(
                r_c.course_code || ' ' || RPAD(SUBSTR(r_c.course_name,1,24),26)
                || ' seats_left=' || reg_util_pkg.seats_left(r_c.course_id)
                || '  A=' || v_a  || ' B=' || v_b  || ' C=' || v_cg
                || ' D=' || v_d  || ' F=' || v_f  || ' U=' || v_u);
        END LOOP;
        CLOSE c_courses;
    END course_report;

    ------------------------------------------------------------
    -- NEW : audit_report  (Assignment 6 Phase 4)
    -- Explicit outer cursor + parameterised inner cursor (FOR loop)
    -- Counts I / U / D with a CASE inside the inner loop.
    ------------------------------------------------------------
    PROCEDURE audit_report (p_since IN TIMESTAMP
                                       DEFAULT TRUNC(SYSTIMESTAMP)) IS
        -- Outer cursor : distinct enrollments touched since p_since,
        -- with the student name and course code.
        CURSOR c_enr (cp_since TIMESTAMP) IS
            SELECT DISTINCT a.enrollment_id,
                   reg_util_pkg.student_name(a.student_id) AS student_name,
                   (SELECT course_code FROM courses c
                    WHERE  c.course_id = a.course_id)      AS course_code
            FROM   enrollment_audit a
            WHERE  a.changed_at >= cp_since
            ORDER  BY a.enrollment_id;

        -- Inner cursor : every audit row for that enrollment, in order.
        CURSOR c_rows (cp_enrollment_id NUMBER,
                       cp_since          TIMESTAMP) IS
            SELECT action, old_status, new_status,
                   old_score,  new_score,
                   old_grade,  new_grade,
                   changed_by, changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = cp_enrollment_id
            AND    changed_at   >= cp_since
            ORDER  BY changed_at, audit_id;

        r_e        c_enr%ROWTYPE;
        v_ins      NUMBER := 0;
        v_upd      NUMBER := 0;
        v_del      NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== Audit Report since '
            || TO_CHAR(p_since,'YYYY-MM-DD HH24:MI:SS') || ' =====');

        OPEN c_enr(p_since);
        LOOP
            FETCH c_enr INTO r_e;
            EXIT WHEN c_enr%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE('Enrollment ' || r_e.enrollment_id
                || ' | ' || r_e.student_name
                || ' | ' || NVL(r_e.course_code,'-'));

            FOR r IN c_rows(r_e.enrollment_id, p_since) LOOP
                DBMS_OUTPUT.PUT_LINE('  '
                    || r.action
                    || ' | score ' || NVL(TO_CHAR(r.old_score),'-')
                    || ' -> '      || NVL(TO_CHAR(r.new_score),'-')
                    || ' | grade ' || NVL(r.old_grade,'-')
                    || ' -> '      || NVL(r.new_grade,'-')
                    || ' | by '    || r.changed_by
                    || ' at '      || TO_CHAR(r.changed_at,'HH24:MI:SS'));

                v_ins := v_ins + CASE WHEN r.action = 'I' THEN 1 ELSE 0 END;
                v_upd := v_upd + CASE WHEN r.action = 'U' THEN 1 ELSE 0 END;
                v_del := v_del + CASE WHEN r.action = 'D' THEN 1 ELSE 0 END;
            END LOOP;
        END LOOP;
        CLOSE c_enr;

        DBMS_OUTPUT.PUT_LINE('---------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Totals  : I=' || v_ins
                             || '  U=' || v_upd
                             || '  D=' || v_del);
    END audit_report;

END report_pkg;
/
SHOW ERRORS

PROMPT ==========================================================
PROMPT  report_pkg (with audit_report) compiled.  Status:
PROMPT ==========================================================
COLUMN object_name FORMAT A22
COLUMN object_type FORMAT A14
COLUMN status      FORMAT A10
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG'
ORDER  BY object_type;

PROMPT ==========================================================
PROMPT  Smoke test : audit_report (expect "No audit rows" style
PROMPT  output if ENROLLMENT_AUDIT is still empty)
PROMPT ==========================================================
BEGIN
    report_pkg.audit_report;
END;
/
