-- ============================================================================
-- SCRIPT  : 05_report_pkg.sql
-- PURPOSE : Tuition calculation functions and formatted academic/course reports
-- AUTHOR  : Senga Samuel Beni | ID: 24002
-- RULES   : R6, R7, R9, R10
-- ============================================================================

-- ============================================================================
-- PACKAGE : report_pkg (Specification)
-- Purpose : Tuition calculations, student transcripts, and department course reports
-- Public  : tuition_for_student, tuition_for_credits, student_transcript, course_report
-- Author  : Senga Samuel Beni | ID: 24002
-- ============================================================================
CREATE OR REPLACE PACKAGE report_pkg IS

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

-- ============================================================================
-- PACKAGE : report_pkg (Body)
-- Purpose : Implements pure tuition functions and cursor-based reports (R9, R10)
-- Author  : Senga Samuel Beni | ID: 24002
-- ============================================================================
CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- ------------------------------------------------------------------------
    -- FUNCTION: tuition_for_credits
    -- Purpose : Calculates RWF tuition by applying c_tuition_per_credit constant
    -- Params  : p_credits IN NUMBER
    -- Rules   : R9, R10
    -- ------------------------------------------------------------------------
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ------------------------------------------------------------------------
    -- FUNCTION: tuition_for_student
    -- Purpose : Sums Active credits for a student and calls tuition_for_credits
    -- Params  : p_student_id IN NUMBER
    -- Rules   : R9, R10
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
    -- Purpose : Prints a student's course transcript using a cursor FOR loop,
    --           followed by GPA, total Active credits, and formatted tuition
    -- Params  : p_student_id IN NUMBER
    -- Rules   : R6, R7, R9, R10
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
    -- Purpose : Uses explicit outer cursor (OPEN/FETCH/CLOSE) over courses and
    --           parameterized inner cursor over enrollments to report seats left
    --           and grade distribution via reg_util_pkg.letter_grade
    -- Params  : p_department IN VARCHAR2 DEFAULT NULL
    -- Rules   : R3, R6, R9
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

END report_pkg;
/

-- ----------------------------------------------------------------------------
-- Verification Queries & Report Calls (Compare against Phase 0 Baseline)
-- ----------------------------------------------------------------------------
SET SERVEROUTPUT ON;

-- 4.1 Tuition Comparison Query (Students 1001 to 1010)
SELECT
    s.student_id,
    reg_util_pkg.student_name(s.student_id) AS full_name,
    report_pkg.tuition_for_student(s.student_id) AS tuition_rwf,
    reg_util_pkg.format_rwf(report_pkg.tuition_for_student(s.student_id)) AS formatted_tuition
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

-- 4.2 Sample Student Transcript
EXEC report_pkg.student_transcript(1001);

-- 4.3 Computer Science Course Report (Compare with Phase 0 Grade Distribution)
EXEC report_pkg.course_report('Computer Science');