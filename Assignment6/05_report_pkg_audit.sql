-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : Tuition calculation, student transcript,
--           course grade/seat reports and the
--           enrollment audit report (R7)
-- Public  : tuition_for_student,
--           tuition_for_credits,
--           student_transcript, course_report,
--           audit_report
-- Author  : SEBATWARE Bonny | ID: 28321
-- ===========================================
SET SERVEROUTPUT ON;
SET PAGESIZE 100;
SET LINESIZE 160;

CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER;

    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER;

    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    );

    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );

END report_pkg;
/


CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- ========================================================================
    -- Function: tuition_for_credits
    -- Purpose : Calculates tuition for a given number of credits
    -- Params  : p_credits (IN NUMBER) -> RETURN NUMBER
    -- Rules   : R10 (using reg_constants_pkg.c_tuition_per_credit)
    -- ========================================================================
    FUNCTION tuition_for_credits(
        p_credits IN NUMBER
    ) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL OR p_credits <= 0 THEN
            RETURN 0;
        END IF;

        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ========================================================================
    -- Function: tuition_for_student
    -- Purpose : Calculates tuition for a student's Active enrollments
    -- Params  : p_student_id (IN NUMBER) -> RETURN NUMBER
    -- Rules   : R10 (calls tuition_for_credits over Active course credits)
    -- ========================================================================
    FUNCTION tuition_for_student(
        p_student_id IN NUMBER
    ) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 0;
        END IF;

        SELECT NVL(SUM(c.credits), 0)
          INTO v_total_credits
          FROM enrollments e
          JOIN courses c
            ON e.course_id = c.course_id
         WHERE e.student_id = p_student_id
           AND e.status     = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    -- ========================================================================
    -- Procedure: student_transcript
    -- Purpose  : Prints course rows plus GPA, total credits, and tuition
    -- Params   : p_student_id (IN NUMBER)
    -- Rules    : R6, R10 (cursor FOR loop + reg_util_pkg.format_rwf)
    -- ========================================================================
    PROCEDURE student_transcript(
        p_student_id IN NUMBER
    ) IS
        v_stu_name    VARCHAR2(120);
        v_gpa         students.gpa%TYPE;
        v_total_cred  NUMBER := 0;
        v_tuition_amt NUMBER := 0;
        v_has_rows    BOOLEAN := FALSE;

        CURSOR c_enrollments IS
            SELECT c.course_code,
                   c.course_name,
                   NVL(c.credits, 0) AS credits,
                   e.score,
                   NVL(e.grade, reg_util_pkg.letter_grade(e.score)) AS grade_disp,
                   e.status
              FROM enrollments e
              JOIN courses c
                ON e.course_id = c.course_id
             WHERE e.student_id = p_student_id
             ORDER BY c.course_code;
    BEGIN
        v_stu_name := reg_util_pkg.student_name(p_student_id);

        BEGIN
            SELECT gpa
              INTO v_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_gpa := NULL;
        END;

        DBMS_OUTPUT.PUT_LINE('========================================================');
        DBMS_OUTPUT.PUT_LINE('Transcript: ' || v_stu_name || ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------');

        FOR r_enr IN c_enrollments LOOP
            v_has_rows := TRUE;
            DBMS_OUTPUT.PUT_LINE(
                r_enr.course_code || ' | ' ||
                r_enr.course_name || ' | Credits: ' || r_enr.credits ||
                ' | Score: ' || NVL(TO_CHAR(r_enr.score, 'FM990.0'), 'Not graded') ||
                ' | Grade: ' || NVL(r_enr.grade_disp, '-')
            );

            IF r_enr.status = reg_constants_pkg.c_status_active THEN
                v_total_cred := v_total_cred + r_enr.credits;
            END IF;
        END LOOP;

        IF NOT v_has_rows THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments found for this student.');
        END IF;

        v_tuition_amt := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('GPA          : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_cred);
        DBMS_OUTPUT.PUT_LINE('Tuition      : ' || reg_util_pkg.format_rwf(v_tuition_amt));
        DBMS_OUTPUT.PUT_LINE('========================================================');
    END student_transcript;

    -- ========================================================================
    -- Procedure: course_report
    -- Purpose  : Prints seat availability and grade counts per course
    -- Params   : p_department (IN VARCHAR2 DEFAULT NULL)
    -- Rules    : R3, R6 (explicit outer cursor + parameterized inner cursor)
    -- ========================================================================
    PROCEDURE course_report(
        p_department IN VARCHAR2 DEFAULT NULL
    ) IS
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department
              FROM courses
             WHERE p_department IS NULL
                OR UPPER(TRIM(department)) = UPPER(TRIM(p_department))
             ORDER BY course_code;

        CURSOR c_course_enrollments(cp_course_id NUMBER) IS
            SELECT score
              FROM enrollments
             WHERE course_id = cp_course_id;

        v_course      c_courses%ROWTYPE;
        v_score       enrollments.score%TYPE;
        v_grade       VARCHAR2(2);
        v_cnt_a       PLS_INTEGER;
        v_cnt_b       PLS_INTEGER;
        v_cnt_c       PLS_INTEGER;
        v_cnt_d       PLS_INTEGER;
        v_cnt_f       PLS_INTEGER;
        v_cnt_ungrad  PLS_INTEGER;
        v_seats       NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================================');
        DBMS_OUTPUT.PUT_LINE('Course Report (Department: ' || NVL(p_department, 'ALL') || ')');
        DBMS_OUTPUT.PUT_LINE('========================================================');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_cnt_a      := 0;
            v_cnt_b      := 0;
            v_cnt_c      := 0;
            v_cnt_d      := 0;
            v_cnt_f      := 0;
            v_cnt_ungrad := 0;
            v_seats      := reg_util_pkg.seats_left(v_course.course_id);

            OPEN c_course_enrollments(v_course.course_id);
            LOOP
                FETCH c_course_enrollments INTO v_score;
                EXIT WHEN c_course_enrollments%NOTFOUND;

                v_grade := reg_util_pkg.letter_grade(v_score);
                IF v_grade IS NULL THEN
                    v_cnt_ungrad := v_cnt_ungrad + 1;
                ELSIF v_grade = 'A' THEN
                    v_cnt_a := v_cnt_a + 1;
                ELSIF v_grade = 'B' THEN
                    v_cnt_b := v_cnt_b + 1;
                ELSIF v_grade = 'C' THEN
                    v_cnt_c := v_cnt_c + 1;
                ELSIF v_grade = 'D' THEN
                    v_cnt_d := v_cnt_d + 1;
                ELSE
                    v_cnt_f := v_cnt_f + 1;
                END IF;
            END LOOP;
            CLOSE c_course_enrollments;

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' (' || v_course.course_name || ')' ||
                ' | Seats Left: ' || NVL(TO_CHAR(v_seats), 'N/A') ||
                ' | A:' || v_cnt_a ||
                ' B:' || v_cnt_b ||
                ' C:' || v_cnt_c ||
                ' D:' || v_cnt_d ||
                ' F:' || v_cnt_f ||
                ' Ungraded:' || v_cnt_ungrad
            );
        END LOOP;
        CLOSE c_courses;
    END course_report;

    -- ========================================================================
    -- Procedure: audit_report
    -- Purpose  : Prints the ENROLLMENT_AUDIT history since p_since
    -- Params   : p_since (IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP))
    -- Rules    : R7 (explicit outer cursor + parameterized inner cursor)
    -- ========================================================================
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        CURSOR c_audited IS
            SELECT a.enrollment_id,
                   MAX(a.student_id)  AS student_id,
                   MAX(c.course_code) AS course_code
              FROM enrollment_audit a
              LEFT JOIN courses c
                ON c.course_id = a.course_id
             WHERE a.changed_at >= p_since
             GROUP BY a.enrollment_id
             ORDER BY MIN(a.audit_id);

        CURSOR c_changes(p_enrollment_id NUMBER) IS
            SELECT action,
                   old_status, new_status,
                   old_score,  new_score,
                   old_grade,  new_grade,
                   changed_by, changed_at
              FROM enrollment_audit
             WHERE enrollment_id = p_enrollment_id
               AND changed_at   >= p_since
             ORDER BY changed_at, audit_id;

        v_enr      c_audited%ROWTYPE;
        v_inserts  PLS_INTEGER := 0;
        v_updates  PLS_INTEGER := 0;
        v_deletes  PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================================');
        DBMS_OUTPUT.PUT_LINE('Enrollment Audit Report since ' ||
                             TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('========================================================');

        OPEN c_audited;
        LOOP
            FETCH c_audited INTO v_enr;
            EXIT WHEN c_audited%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr.enrollment_id || ' | ' ||
                                 reg_util_pkg.student_name(v_enr.student_id) || ' | ' ||
                                 NVL(v_enr.course_code, '-'));

            FOR r IN c_changes(v_enr.enrollment_id) LOOP
                DBMS_OUTPUT.PUT_LINE(
                    '   ' || r.action ||
                    ' | status ' || NVL(r.old_status, '-') || ' -> ' || NVL(r.new_status, '-') ||
                    ' | score '  || NVL(TO_CHAR(r.old_score), '-') || ' -> ' || NVL(TO_CHAR(r.new_score), '-') ||
                    ' | grade '  || NVL(r.old_grade, '-') || ' -> ' || NVL(r.new_grade, '-') ||
                    ' | by ' || r.changed_by || ' at ' || TO_CHAR(r.changed_at, 'HH24:MI:SS'));

                v_inserts := v_inserts + CASE r.action WHEN 'I' THEN 1 ELSE 0 END;
                v_updates := v_updates + CASE r.action WHEN 'U' THEN 1 ELSE 0 END;
                v_deletes := v_deletes + CASE r.action WHEN 'D' THEN 1 ELSE 0 END;
            END LOOP;
        END LOOP;
        CLOSE c_audited;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts || ' | Updates: ' || v_updates ||
                             ' | Deletes: ' || v_deletes);
        DBMS_OUTPUT.PUT_LINE('========================================================');
    END audit_report;

END report_pkg;
/

SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name = 'REPORT_PKG'
 ORDER BY object_type;

-- Phase 4 test: one insert, one update and one delete, then report and undo
DECLARE
    v_new_id enrollments.enrollment_id%TYPE;
BEGIN
    SELECT NVL(MAX(enrollment_id), 0) + 1
      INTO v_new_id
      FROM enrollments;

    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (v_new_id, 1010, 103);

    UPDATE enrollments
       SET score = score
     WHERE enrollment_id = 16;

    DELETE FROM enrollments
     WHERE enrollment_id = v_new_id;

    report_pkg.audit_report;
END;
/

ROLLBACK;

SELECT COUNT(*) AS audit_rows_after_rollback
  FROM enrollment_audit;
