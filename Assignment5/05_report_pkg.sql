-- ============================================================================
-- File: 05_report_pkg.sql
-- Phase 4: report_pkg (tuition functions, transcript, course report)
-- Author: Daddy Muhire | ID: 29637
-- ============================================================================

CREATE OR REPLACE PACKAGE report_pkg AS
/*
PACKAGE: report_pkg
Purpose: Tuition calculation functions, formatted student transcripts, and
         course grade/seat distribution reports
Public:  tuition_for_credits, tuition_for_student, student_transcript,
         course_report
Author:  Daddy Muhire | ID: 29637
*/

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    /*
    FUNCTION: tuition_for_credits
    Parameters: p_credits IN NUMBER
    Rules: R10 (credits * tuition rate per credit)
    */
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    /*
    FUNCTION: tuition_for_student
    Parameters: p_student_id IN NUMBER
    Rules: R1, R10 (active course credits * tuition rate per credit)
    */
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
          INTO v_total_credits
          FROM enrollments e
          JOIN courses c
            ON c.course_id = e.course_id
         WHERE e.student_id = p_student_id
           AND UPPER(TRIM(e.status)) = UPPER(reg_constants_pkg.c_status_active);

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    /*
    PROCEDURE: student_transcript
    Parameters: p_student_id IN NUMBER
    Rules: R5, R6, R10 (prints courses, scores, grades, GPA, active credits, RWF tuition)
    */
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_stu_name      VARCHAR2(200);
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition       NUMBER := 0;
        v_grade         VARCHAR2(5);

        CURSOR c_enrollments IS
            SELECT c.course_code,
                   c.course_name,
                   c.credits,
                   e.score
              FROM enrollments e
              JOIN courses c
                ON c.course_id = e.course_id
             WHERE e.student_id = p_student_id
             ORDER BY c.course_code;
    BEGIN
        v_stu_name := reg_util_pkg.student_name(p_student_id);

        BEGIN
            SELECT NVL(gpa, 0)
              INTO v_gpa
              FROM students
             WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                v_gpa := 0;
        END;

        DBMS_OUTPUT.PUT_LINE('=== Transcript: ' || v_stu_name || ' (ID: ' || p_student_id || ') ===');

        FOR r_enr IN c_enrollments LOOP
            IF r_enr.score IS NULL THEN
                v_grade := 'N/A';
                DBMS_OUTPUT.PUT_LINE('  ' || r_enr.course_code || ' | ' || r_enr.course_name
                    || ' | Credits: ' || r_enr.credits
                    || ' | Score: Not graded'
                    || ' | Grade: ' || v_grade);
            ELSE
                v_grade := reg_util_pkg.letter_grade(reg_util_pkg.round_score(r_enr.score));
                DBMS_OUTPUT.PUT_LINE('  ' || r_enr.course_code || ' | ' || r_enr.course_name
                    || ' | Credits: ' || r_enr.credits
                    || ' | Score: ' || TO_CHAR(r_enr.score, 'FM990.0')
                    || ' | Grade: ' || v_grade);
            END IF;
        END LOOP;

        SELECT NVL(SUM(c.credits), 0)
          INTO v_total_credits
          FROM enrollments e
          JOIN courses c
            ON c.course_id = e.course_id
         WHERE e.student_id = p_student_id
           AND UPPER(TRIM(e.status)) = UPPER(reg_constants_pkg.c_status_active);

        v_tuition := tuition_for_student(p_student_id);

        DBMS_OUTPUT.PUT_LINE('GPA           : ' || TO_CHAR(v_gpa, 'FM0.00'));
        DBMS_OUTPUT.PUT_LINE('Active Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition       : ' || reg_util_pkg.format_rwf(v_tuition));
    END student_transcript;

    /*
    PROCEDURE: course_report
    Parameters: p_department IN VARCHAR2 DEFAULT NULL
    Rules: R1, R6 (explicit cursor loop per course; seats left and A/B/C/D/F/ungraded counts)
    */
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id,
                   course_code,
                   course_name,
                   department
              FROM courses
             WHERE p_department IS NULL
                OR UPPER(TRIM(department)) = UPPER(TRIM(p_department))
             ORDER BY course_code;

        CURSOR c_course_scores(cp_course_id NUMBER) IS
            SELECT score
              FROM enrollments
             WHERE course_id = cp_course_id;

        v_course c_courses%ROWTYPE;
        v_grade  VARCHAR2(5);
        v_cnt_a  NUMBER;
        v_cnt_b  NUMBER;
        v_cnt_c  NUMBER;
        v_cnt_d  NUMBER;
        v_cnt_f  NUMBER;
        v_cnt_ng NUMBER;
    BEGIN
        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_cnt_a  := 0;
            v_cnt_b  := 0;
            v_cnt_c  := 0;
            v_cnt_d  := 0;
            v_cnt_f  := 0;
            v_cnt_ng := 0;

            FOR r_sc IN c_course_scores(v_course.course_id) LOOP
                IF r_sc.score IS NULL THEN
                    v_cnt_ng := v_cnt_ng + 1;
                ELSE
                    v_grade := reg_util_pkg.letter_grade(r_sc.score);
                    CASE v_grade
                        WHEN 'A' THEN v_cnt_a := v_cnt_a + 1;
                        WHEN 'B' THEN v_cnt_b := v_cnt_b + 1;
                        WHEN 'C' THEN v_cnt_c := v_cnt_c + 1;
                        WHEN 'D' THEN v_cnt_d := v_cnt_d + 1;
                        ELSE v_cnt_f := v_cnt_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                v_course.course_code || ' (' || v_course.course_name || ')'
                || ' | Seats left: ' || NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), 'N/A')
                || ' | A:' || v_cnt_a
                || ' B:' || v_cnt_b
                || ' C:' || v_cnt_c
                || ' D:' || v_cnt_d
                || ' F:' || v_cnt_f
                || ' Ungraded:' || v_cnt_ng
            );
        END LOOP;
        CLOSE c_courses;
    END course_report;

END report_pkg;
/

-- Proof query: tuition_for_student and format_rwf for students 1001 to 1010
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id) AS full_name,
       report_pkg.tuition_for_student(s.student_id) AS pkg_tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS formatted_tuition
  FROM students s
 WHERE s.student_id BETWEEN 1001 AND 1010
 ORDER BY s.student_id;