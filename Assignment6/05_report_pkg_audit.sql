-- ============================================================================
-- SCRIPT  : 05_report_pkg_audit.sql
-- PURPOSE : Phase 4 - Re-create report_pkg (specification and body) with the
--           new public procedure audit_report added.
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- ============================================================================

SET SERVEROUTPUT ON;

-- ============================================================================
-- PACKAGE : report_pkg (Specification)
-- Purpose : Tuition calculations, student transcripts, course reports,
--           and enrollment audit trail reporting
-- Public  : tuition_for_student, tuition_for_credits, student_transcript,
--           course_report, audit_report
-- Author  : Senga Samuel Beni | ID: 24002
-- ============================================================================
CREATE OR REPLACE PACKAGE report_pkg IS

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));

END report_pkg;
/

-- ============================================================================
-- PACKAGE : report_pkg (Body)
-- Purpose : Implements tuition functions, cursor-based academic reports,
--           and nested-cursor enrollment audit reporting
-- Author  : Senga Samuel Beni | ID: 24002
-- ============================================================================
CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- ------------------------------------------------------------------------
    -- FUNCTION: tuition_for_credits
    -- ------------------------------------------------------------------------
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ------------------------------------------------------------------------
    -- FUNCTION: tuition_for_student
    -- ------------------------------------------------------------------------
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_exists  NUMBER;
        v_credits NUMBER;
    BEGIN
        SELECT COUNT(*)
          INTO v_exists
          FROM students
         WHERE student_id = p_student_id;

        IF v_exists = 0 THEN
            RETURN NULL;
        END IF;

        SELECT NVL(SUM(c.credits), 0)
          INTO v_credits
          FROM enrollments e
          JOIN courses c ON e.course_id = c.course_id
         WHERE e.student_id = p_student_id
           AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- ------------------------------------------------------------------------
    -- PROCEDURE: student_transcript
    -- ------------------------------------------------------------------------
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_name          VARCHAR2(100);
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_course_count  NUMBER := 0;

        CURSOR c_transcript IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score,
                   e.status
              FROM enrollments e
              JOIN courses c ON e.course_id = c.course_id
             WHERE e.student_id = p_student_id
             ORDER BY c.course_code;
    BEGIN
        BEGIN
            SELECT reg_util_pkg.student_name(student_id), gpa
              INTO v_name, v_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('====================================================================');
        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT: ' || v_name || ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');

        FOR rec IN c_transcript LOOP
            v_course_count := v_course_count + 1;

            IF rec.status = reg_constants_pkg.c_status_active THEN
                v_total_credits := v_total_credits + NVL(rec.credits, 0);
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.course_code, 8) || ' | ' ||
                RPAD(rec.course_name, 30) || ' | ' ||
                rec.credits || ' cr | Score: ' ||
                RPAD(NVL(TO_CHAR(rec.score, '990.0'), 'Not graded'), 10) || ' | Grade: ' ||
                NVL(reg_util_pkg.letter_grade(rec.score), '-')
            );
        END LOOP;

        IF v_course_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No enrollments found for this student.');
        END IF;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Current GPA   : ' || NVL(TO_CHAR(v_gpa, '0.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Active Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition Due   : ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
        DBMS_OUTPUT.PUT_LINE('====================================================================');
    END student_transcript;

    -- ------------------------------------------------------------------------
    -- PROCEDURE: course_report
    -- ------------------------------------------------------------------------
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department,
                   max_students
              FROM courses
             WHERE p_department IS NULL
                OR UPPER(department) = UPPER(TRIM(p_department))
             ORDER BY department, course_code;

        CURSOR c_enrollments(cp_course_id NUMBER) IS
            SELECT score, status
              FROM enrollments
             WHERE course_id = cp_course_id;

        v_course   c_courses%ROWTYPE;
        v_grade    VARCHAR2(2);
        v_cnt_a    NUMBER;
        v_cnt_b    NUMBER;
        v_cnt_c    NUMBER;
        v_cnt_d    NUMBER;
        v_cnt_f    NUMBER;
        v_cnt_ungr NUMBER;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('====================================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - Department: ' || NVL(p_department, 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE('====================================================================');

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_cnt_a    := 0;
            v_cnt_b    := 0;
            v_cnt_c    := 0;
            v_cnt_d    := 0;
            v_cnt_f    := 0;
            v_cnt_ungr := 0;

            FOR enr_rec IN c_enrollments(v_course.course_id) LOOP
                v_grade := reg_util_pkg.letter_grade(enr_rec.score);

                IF v_grade IS NULL THEN
                    v_cnt_ungr := v_cnt_ungr + 1;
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

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course.course_code, 8) || ' (' || v_course.department || ') - ' ||
                v_course.course_name || ' | Seats Left: ' ||
                reg_util_pkg.seats_left(v_course.course_id) || '/' || v_course.max_students
            );
            DBMS_OUTPUT.PUT_LINE(
                '   Grades -> A: ' || v_cnt_a ||
                ' | B: ' || v_cnt_b ||
                ' | C: ' || v_cnt_c ||
                ' | D: ' || v_cnt_d ||
                ' | F: ' || v_cnt_f ||
                ' | Ungraded: ' || v_cnt_ungr
            );
        END LOOP;
        CLOSE c_courses;

        DBMS_OUTPUT.PUT_LINE('====================================================================');
    END course_report;

    -- ------------------------------------------------------------------------
    -- PROCEDURE: audit_report (Phase 4.1)
    -- Purpose  : Uses an explicit outer cursor (OPEN, FETCH, CLOSE) over
    --            distinct enrollments audited since p_since, and a parameterized
    --            inner cursor FOR loop over their audit rows in chronological
    --            order, counting I/U/D actions with a CASE statement.
    -- ------------------------------------------------------------------------
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        -- Explicit outer cursor over distinct enrollments with audit rows since p_since
        CURSOR c_audited_enrollments IS
            SELECT DISTINCT
                   ea.enrollment_id,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code
              FROM enrollment_audit ea
              LEFT JOIN students s ON ea.student_id = s.student_id
              LEFT JOIN courses  c ON ea.course_id  = c.course_id
             WHERE ea.changed_at >= p_since
             ORDER BY ea.enrollment_id;

        -- Parameterized inner cursor over audit rows for a given enrollment_id
        CURSOR c_audit_entries(p_enrollment_id NUMBER) IS
            SELECT audit_id,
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
             WHERE enrollment_id = p_enrollment_id
               AND changed_at >= p_since
             ORDER BY changed_at, audit_id;

        v_enr        c_audited_enrollments%ROWTYPE;
        v_inserts    NUMBER := 0;
        v_updates    NUMBER := 0;
        v_deletes    NUMBER := 0;
        v_detail_str VARCHAR2(200);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('====================================================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT (Since: ' ||
                             TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ')');
        DBMS_OUTPUT.PUT_LINE('====================================================================');

        OPEN c_audited_enrollments;
        LOOP
            FETCH c_audited_enrollments INTO v_enr;
            EXIT WHEN c_audited_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE(
                'Enrollment ' || v_enr.enrollment_id || ' | ' ||
                NVL(v_enr.student_name, 'Unknown Student') || ' | ' ||
                NVL(v_enr.course_code, 'Unknown Course')
            );

            FOR rec IN c_audit_entries(v_enr.enrollment_id) LOOP
                -- Count action types using CASE inside the loop
                CASE rec.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                    ELSE NULL;
                END CASE;

                v_detail_str := '';

                IF rec.old_status IS NOT NULL OR rec.new_status IS NOT NULL THEN
                    IF NVL(rec.old_status, 'NULL') <> NVL(rec.new_status, 'NULL') OR rec.action IN ('I', 'D') THEN
                        v_detail_str := v_detail_str || 'status ' ||
                                        NVL(rec.old_status, 'NULL') || ' -> ' ||
                                        NVL(rec.new_status, 'NULL') || ' | ';
                    END IF;
                END IF;

                IF rec.old_score IS NOT NULL OR rec.new_score IS NOT NULL THEN
                    v_detail_str := v_detail_str || 'score ' ||
                                    NVL(TO_CHAR(rec.old_score), 'NULL') || ' -> ' ||
                                    NVL(TO_CHAR(rec.new_score), 'NULL') || ' | ';
                END IF;

                IF rec.old_grade IS NOT NULL OR rec.new_grade IS NOT NULL THEN
                    v_detail_str := v_detail_str || 'grade ' ||
                                    NVL(rec.old_grade, 'NULL') || ' -> ' ||
                                    NVL(rec.new_grade, 'NULL') || ' | ';
                END IF;

                DBMS_OUTPUT.PUT_LINE(
                    '   ' || rec.action || ' | ' ||
                    v_detail_str ||
                    'by ' || rec.changed_by ||
                    ' at ' || TO_CHAR(rec.changed_at, 'HH24:MI:SS')
                );
            END LOOP;
        END LOOP;
        CLOSE c_audited_enrollments;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Summary -> Inserts: ' || v_inserts ||
            ' | Updates: ' || v_updates ||
            ' | Deletes: ' || v_deletes
        );
        DBMS_OUTPUT.PUT_LINE('====================================================================');
    END audit_report;

END report_pkg;
/

SHOW ERRORS PACKAGE report_pkg;
SHOW ERRORS PACKAGE BODY report_pkg;