SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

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

    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa     students.gpa%TYPE;
        v_credits NUMBER := 0;
        v_lines   NUMBER := 0;
    BEGIN
        BEGIN
            SELECT gpa
            INTO   v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student not found: ' || p_student_id);
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('===== Transcript: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (ID ' || p_student_id || ') =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 32)
                             || LPAD('Cr', 3) || LPAD('Score', 12) || '  Grade');

        FOR rec IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.status
                    FROM   enrollments e
                    JOIN   courses c ON c.course_id = e.course_id
                    WHERE  e.student_id = p_student_id
                    ORDER  BY c.course_code)
        LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(rec.course_code, 9)
                || RPAD(rec.course_name, 32)
                || LPAD(rec.credits, 3)
                || LPAD(NVL(TO_CHAR(rec.score, 'FM990.0'), 'Not graded'), 12)
                || '  ' || NVL(reg_util_pkg.letter_grade(rec.score), '-'));

            v_lines := v_lines + 1;

            IF rec.status = reg_constants_pkg.c_enrollment_active THEN
                v_credits := v_credits + rec.credits;
            END IF;
        END LOOP;

        IF v_lines = 0 THEN
            DBMS_OUTPUT.PUT_LINE('(no enrollments)');
        END IF;

        DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
        DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition       : '
                             || reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
    END student_transcript;

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department
            FROM   courses
            WHERE  p_department IS NULL
            OR     department = p_department
            ORDER  BY department, course_code;

        CURSOR c_enr(p_course_id NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = p_course_id;

        v_course   c_courses%ROWTYPE;
        v_last_dep courses.department%TYPE := '#';
        v_a        NUMBER;
        v_b        NUMBER;
        v_c        NUMBER;
        v_d        NUMBER;
        v_f        NUMBER;
        v_ungraded NUMBER;
        v_courses  NUMBER := 0;
    BEGIN
        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            IF NVL(v_course.department, '?') <> NVL(v_last_dep, '?') THEN
                DBMS_OUTPUT.PUT_LINE('===== Department: ' || NVL(v_course.department, 'n/a') || ' =====');
                v_last_dep := v_course.department;
            END IF;

            v_a := 0;  v_b := 0;  v_c := 0;  v_d := 0;  v_f := 0;  v_ungraded := 0;

            FOR e IN c_enr(v_course.course_id) LOOP
                IF e.score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    CASE reg_util_pkg.letter_grade(e.score)
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        ELSE          v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 9)
                || RPAD(v_course.course_name, 30)
                || ' Seats left: ' || LPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), 'n/a'), 3)
                || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c
                || ' D:' || v_d || ' F:' || v_f
                || ' | Ungraded:' || v_ungraded);

            v_courses := v_courses + 1;
        END LOOP;
        CLOSE c_courses;

        IF v_courses = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found.');
        END IF;
    END course_report;

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        CURSOR c_enr IS
            SELECT enrollment_id, MAX(student_id) AS student_id, MAX(course_id) AS course_id
            FROM   enrollment_audit
            WHERE  changed_at >= p_since
            GROUP  BY enrollment_id
            ORDER  BY enrollment_id;

        CURSOR c_aud(p_enrollment_id NUMBER) IS
            SELECT audit_id, action, old_status, new_status, old_score, new_score,
                   old_grade, new_grade, changed_by, changed_at
            FROM   enrollment_audit
            WHERE  enrollment_id = p_enrollment_id
            AND    changed_at   >= p_since
            ORDER  BY audit_id;

        v_enr      c_enr%ROWTYPE;
        v_code     courses.course_code%TYPE;
        v_inserts  NUMBER := 0;
        v_updates  NUMBER := 0;
        v_deletes  NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===== Audit report since ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ' =====');

        OPEN c_enr;
        LOOP
            FETCH c_enr INTO v_enr;
            EXIT WHEN c_enr%NOTFOUND;

            SELECT MAX(course_code) INTO v_code FROM courses WHERE course_id = v_enr.course_id;

            DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | '
                                 || reg_util_pkg.student_name(v_enr.student_id) || ' | '
                                 || NVL(v_code, 'n/a'));

            FOR a IN c_aud(v_enr.enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE('  ' || a.action
                    || ' | status ' || NVL(a.old_status, '-') || ' -> ' || NVL(a.new_status, '-')
                    || ' | score ' || NVL(TO_CHAR(a.old_score, 'FM990.0'), '-') || ' -> '
                                   || NVL(TO_CHAR(a.new_score, 'FM990.0'), '-')
                    || ' | grade ' || NVL(a.old_grade, '-') || ' -> ' || NVL(a.new_grade, '-')
                    || ' | by ' || a.changed_by || ' at ' || TO_CHAR(a.changed_at, 'HH24:MI:SS'));

                v_inserts := v_inserts + CASE a.action WHEN 'I' THEN 1 ELSE 0 END;
                v_updates := v_updates + CASE a.action WHEN 'U' THEN 1 ELSE 0 END;
                v_deletes := v_deletes + CASE a.action WHEN 'D' THEN 1 ELSE 0 END;
            END LOOP;
        END LOOP;
        CLOSE c_enr;

        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts || ' | Updates: ' || v_updates
                             || ' | Deletes: ' || v_deletes);
    END audit_report;

END report_pkg;
/

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REPORT_PKG'
 ORDER BY object_type;

SELECT name, type, line, text
  FROM user_errors
 WHERE name = 'REPORT_PKG';

UPDATE enrollments SET score = score WHERE enrollment_id IN (14, 16);

BEGIN
    report_pkg.audit_report;
END;
/

ROLLBACK;

SELECT COUNT(*) AS audit_rows_after_rollback FROM enrollment_audit;
