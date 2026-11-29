-- ============================================================================
-- File: 05_report_pkg_audit.sql
-- Phase 4: Audit Report in report_pkg (INSY 8311 - Assignment 6)
-- Author: ONDO ABESSOLO Diamant Anthony | ID: 26237
-- ============================================================================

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
        v_total_credits NUMBER := 0;
    BEGIN
        IF p_student_id IS NULL THEN
            RETURN 0;
        END IF;

        SELECT NVL(SUM(c.credits), 0)
          INTO v_total_credits
          FROM enrollments e
          JOIN courses c ON e.course_id = c.course_id
         WHERE e.student_id = p_student_id
           AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_stu_name      VARCHAR2(150);
        v_gpa           students.gpa%TYPE;
        v_status        students.status%TYPE;
        v_total_credits NUMBER := 0;
        v_row_count     PLS_INTEGER := 0;
        v_score_text    VARCHAR2(30);
        v_grade_text    VARCHAR2(15);

        CURSOR cur_transcript IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.status AS enrollment_status
              FROM enrollments e
              JOIN courses c ON e.course_id = c.course_id
             WHERE e.student_id = p_student_id
             ORDER BY c.course_code;
    BEGIN
        BEGIN
            SELECT gpa, status
              INTO v_gpa, v_status
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ' || NVL(TO_CHAR(p_student_id), 'NULL') || ' not found.');
                RETURN;
        END;

        v_stu_name := reg_util_pkg.student_name(p_student_id);

        DBMS_OUTPUT.PUT_LINE('========================================================================');
        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT: ' || v_stu_name || ' (ID: ' || p_student_id || ', Status: ' || v_status || ')');
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------');

        FOR rec IN cur_transcript LOOP
            v_row_count := v_row_count + 1;

            IF rec.score IS NULL THEN
                v_score_text := 'Not graded';
                v_grade_text := '-';
            ELSE
                v_score_text := TO_CHAR(rec.score, 'FM990.0');
                v_grade_text := NVL(reg_util_pkg.letter_grade(rec.score), '-');
            END IF;

            IF rec.enrollment_status = reg_constants_pkg.c_status_active THEN
                v_total_credits := v_total_credits + NVL(rec.credits, 0);
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.course_code, 8) || ' | ' ||
                RPAD(SUBSTR(rec.course_name, 1, 30), 30) || ' | ' ||
                'Credits: ' || rec.credits || ' | ' ||
                'Score: ' || RPAD(v_score_text, 10) || ' | ' ||
                'Grade: ' || v_grade_text
            );
        END LOOP;

        IF v_row_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments recorded.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'GPA: ' || NVL(TO_CHAR(v_gpa, 'FM990.00'), 'N/A') ||
            ' | Active Credits: ' || v_total_credits ||
            ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id))
        );
        DBMS_OUTPUT.PUT_LINE('========================================================================');
    END student_transcript;

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR cur_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department,
                   max_students
              FROM courses
             WHERE p_department IS NULL
                OR UPPER(TRIM(department)) = UPPER(TRIM(p_department))
             ORDER BY course_code;

        CURSOR cur_enrollments(cp_course_id IN NUMBER) IS
            SELECT score
              FROM enrollments
             WHERE course_id = cp_course_id;

        v_course_rec   cur_courses%ROWTYPE;
        v_grade        VARCHAR2(2);
        v_cnt_a        PLS_INTEGER;
        v_cnt_b        PLS_INTEGER;
        v_cnt_c        PLS_INTEGER;
        v_cnt_d        PLS_INTEGER;
        v_cnt_f        PLS_INTEGER;
        v_cnt_ungraded PLS_INTEGER;
        v_courses_seen PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - Department: ' || NVL(p_department, 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE('========================================================================');

        OPEN cur_courses;
        LOOP
            FETCH cur_courses INTO v_course_rec;
            EXIT WHEN cur_courses%NOTFOUND;

            v_courses_seen := v_courses_seen + 1;
            v_cnt_a        := 0;
            v_cnt_b        := 0;
            v_cnt_c        := 0;
            v_cnt_d        := 0;
            v_cnt_f        := 0;
            v_cnt_ungraded := 0;

            FOR enr IN cur_enrollments(v_course_rec.course_id) LOOP
                IF enr.score IS NULL THEN
                    v_cnt_ungraded := v_cnt_ungraded + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(enr.score);
                    CASE v_grade
                        WHEN 'A' THEN v_cnt_a := v_cnt_a + 1;
                        WHEN 'B' THEN v_cnt_b := v_cnt_b + 1;
                        WHEN 'C' THEN v_cnt_c := v_cnt_c + 1;
                        WHEN 'D' THEN v_cnt_d := v_cnt_d + 1;
                        WHEN 'F' THEN v_cnt_f := v_cnt_f + 1;
                        ELSE NULL;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course_rec.course_code, 8) || ' | ' ||
                RPAD(SUBSTR(v_course_rec.course_name, 1, 30), 30) || ' | ' ||
                'Seats left: ' || NVL(TO_CHAR(reg_util_pkg.seats_left(v_course_rec.course_id)), 'N/A') || ' | ' ||
                'A:' || v_cnt_a ||
                ' B:' || v_cnt_b ||
                ' C:' || v_cnt_c ||
                ' D:' || v_cnt_d ||
                ' F:' || v_cnt_f ||
                ' Ungraded:' || v_cnt_ungraded
            );
        END LOOP;
        CLOSE cur_courses;

        IF v_courses_seen = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || NVL(p_department, 'ALL'));
        END IF;

        DBMS_OUTPUT.PUT_LINE('========================================================================');
    END course_report;

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        v_cutoff TIMESTAMP := NVL(p_since, TRUNC(SYSTIMESTAMP));

        CURSOR cur_enrollments_audited IS
            SELECT DISTINCT enrollment_id
              FROM enrollment_audit
             WHERE changed_at >= v_cutoff
             ORDER BY enrollment_id;

        CURSOR cur_audit_detail(cp_enrollment_id IN NUMBER) IS
            SELECT audit_id,
                   student_id,
                   course_id,
                   action,
                   old_status,
                   new_status,
                   old_score,
                   new_score,
                   old_grade,
                   new_grade,
                   changed_by,
                   changed_at
              FROM enrollment_audit
             WHERE enrollment_id = cp_enrollment_id
               AND changed_at >= v_cutoff
             ORDER BY changed_at ASC, audit_id ASC;

        v_enr_id       enrollment_audit.enrollment_id%TYPE;
        v_stu_id       enrollment_audit.student_id%TYPE;
        v_crs_id       enrollment_audit.course_id%TYPE;
        v_stu_name     VARCHAR2(150);
        v_course_code  courses.course_code%TYPE;
        v_ins_cnt      PLS_INTEGER := 0;
        v_upd_cnt      PLS_INTEGER := 0;
        v_del_cnt      PLS_INTEGER := 0;
        v_enr_cnt      PLS_INTEGER := 0;
        v_change_desc  VARCHAR2(400);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT (Since: ' || TO_CHAR(v_cutoff, 'YYYY-MM-DD HH24:MI:SS') || ')');
        DBMS_OUTPUT.PUT_LINE('========================================================================');

        OPEN cur_enrollments_audited;
        LOOP
            FETCH cur_enrollments_audited INTO v_enr_id;
            EXIT WHEN cur_enrollments_audited%NOTFOUND;

            v_enr_cnt  := v_enr_cnt + 1;
            v_stu_id   := NULL;
            v_crs_id   := NULL;
            v_stu_name := 'Unknown student';
            v_course_code := 'N/A';

            SELECT MAX(student_id), MAX(course_id)
              INTO v_stu_id, v_crs_id
              FROM enrollment_audit
             WHERE enrollment_id = v_enr_id
               AND changed_at >= v_cutoff;

            IF v_stu_id IS NOT NULL THEN
                v_stu_name := reg_util_pkg.student_name(v_stu_id);
            END IF;

            IF v_crs_id IS NOT NULL THEN
                BEGIN
                    SELECT course_code
                      INTO v_course_code
                      FROM courses
                     WHERE course_id = v_crs_id;
                EXCEPTION
                    WHEN NO_DATA_FOUND THEN
                        v_course_code := 'COURSE#' || v_crs_id;
                END;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || NVL(TO_CHAR(v_enr_id), 'NULL') ||
                ' | ' || v_stu_name ||
                ' | ' || v_course_code
            );

            FOR det IN cur_audit_detail(v_enr_id) LOOP
                CASE det.action
                    WHEN 'I' THEN
                        v_ins_cnt := v_ins_cnt + 1;
                        v_change_desc := 'status ' || NVL(det.new_status, 'NULL') ||
                                         ' score ' || NVL(TO_CHAR(det.new_score, 'FM990.0'), 'NULL') ||
                                         ' grade ' || NVL(det.new_grade, 'NULL');
                    WHEN 'U' THEN
                        v_upd_cnt := v_upd_cnt + 1;
                        v_change_desc := 'score ' || NVL(TO_CHAR(det.old_score, 'FM990.0'), 'NULL') ||
                                         ' -> ' || NVL(TO_CHAR(det.new_score, 'FM990.0'), 'NULL') ||
                                         ' grade ' || NVL(det.old_grade, 'NULL') ||
                                         ' -> ' || NVL(det.new_grade, 'NULL') ||
                                         CASE
                                             WHEN NVL(det.old_status, '~') <> NVL(det.new_status, '~') THEN
                                                 ' status ' || NVL(det.old_status, 'NULL') || ' -> ' || NVL(det.new_status, 'NULL')
                                             ELSE ''
                                         END;
                    WHEN 'D' THEN
                        v_del_cnt := v_del_cnt + 1;
                        v_change_desc := 'deleted old status ' || NVL(det.old_status, 'NULL') ||
                                         ' score ' || NVL(TO_CHAR(det.old_score, 'FM990.0'), 'NULL') ||
                                         ' grade ' || NVL(det.old_grade, 'NULL');
                    ELSE
                        v_change_desc := 'action ' || NVL(det.action, '?');
                END CASE;

                DBMS_OUTPUT.PUT_LINE(
                    '  ' || NVL(det.action, '?') || ' ' || v_change_desc ||
                    ' | by ' || det.changed_by ||
                    ' at ' || TO_CHAR(det.changed_at, 'HH24:MI:SS')
                );
            END LOOP;
        END LOOP;
        CLOSE cur_enrollments_audited;

        IF v_enr_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No audit activity found since ' || TO_CHAR(v_cutoff, 'YYYY-MM-DD HH24:MI:SS') || '.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Summary -> Inserts: ' || v_ins_cnt || ', Updates: ' || v_upd_cnt || ', Deletes: ' || v_del_cnt);
        DBMS_OUTPUT.PUT_LINE('========================================================================');
    END audit_report;
END report_pkg;
/

SET SERVEROUTPUT ON;
BEGIN
    report_pkg.audit_report;
END;
/