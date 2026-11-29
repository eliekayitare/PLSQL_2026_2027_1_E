


-- ===================================================
-- SCRIPT :Phase 4: report_pkg, Reports and Tuition 
-- Purpose : report_pkg specification and body for tuition calculation (Rule R10)
-- Author  : Dukuze Hubert Tobi  ID: 29673
-- ===================================================


---- Phase 4.1 - Tuition Functions
set serveroutput on;

-- ---------------------------------------------------
-- 1. Package Specification (Phase 4.1 Elements)
-- ---------------------------------------------------
CREATE OR REPLACE PACKAGE report_pkg IS
    -- 4.1 Tuition functions
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;
END report_pkg;
/

-- ---------------------------------------------------
-- 2. Package Body (Phase 4.1 Implementation)
-- ---------------------------------------------------
CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- ===================================================
    -- FUNCTION : tuition_for_credits
    -- Purpose  : Applies the tuition rate constant per credit (Rule R10)
    -- ===================================================
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL OR p_credits < 0 THEN
            RETURN 0;
        END IF;
        -- Uses the tuition rate constant from reg_constants_pkg (without leading $)
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ===================================================
    -- FUNCTION : tuition_for_student
    -- Purpose  : Calculates total tuition for a student based on Active enrollments, calling tuition_for_credits (Rule R10)
    -- ===================================================
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_status_active;

        -- Must call tuition_for_credits
        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

END report_pkg;
/

-- ---------------------------------------------------
-- 3. Verification Query (Section 4.1)
-- Compare with Phase 0 tuition baseline for students 1001 to 1010
-- ---------------------------------------------------
SELECT student_id,
       first_name || ' ' || last_name AS student_name,
       report_pkg.tuition_for_student(student_id) AS pkg_tuition,
       reg_util_pkg.format_rwf(report_pkg.tuition_for_student(student_id)) AS formatted_tuition
FROM students
WHERE student_id BETWEEN 1001 AND 1010
ORDER BY student_id;

----4.2. student_transcript(p_student_id IN NUMBER).

SET SERVEROUTPUT ON;

-- ---------------------------------------------------
-- 1. PACKAGE SPECIFICATION: report_pkg
-- ---------------------------------------------------
CREATE OR REPLACE PACKAGE report_pkg IS
    -- Tuition functions (Phase 4.1)
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;

    -- Student transcript (Phase 4.2)
    PROCEDURE student_transcript(p_student_id IN NUMBER);

    -- Course report (Phase 4.3)
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

-- ---------------------------------------------------
-- 2. PACKAGE BODY: report_pkg
-- ---------------------------------------------------
CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- ===================================================
    -- FUNCTION : tuition_for_credits
    -- Purpose  : Calculates tuition based on credit count using rate constant (Rule R10)
    -- ===================================================
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL OR p_credits < 0 THEN
            RETURN 0;
        END IF;
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ===================================================
    -- FUNCTION : tuition_for_student
    -- Purpose  : Calculates total tuition for a student based on Active enrollments (Rule R10)
    -- ===================================================
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER := 0;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id
          AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    END tuition_for_student;

    -- ===================================================
    -- PROCEDURE : student_transcript (Phase 4.2)
    -- Purpose  : Prints a formatted academic transcript for a student using a cursor FOR loop
    -- ===================================================
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_name        VARCHAR2(100);
        v_gpa         NUMBER(3,2);
        v_total_cred  NUMBER := 0;
        v_score_txt   VARCHAR2(20);
        v_grade_txt   VARCHAR2(5);
    BEGIN
        -- Retrieve student full name using reg_util_pkg
        v_name := reg_util_pkg.student_name(p_student_id);
        
        -- Print transcript header layout
        DBMS_OUTPUT.PUT_LINE('===================================================');
        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT FOR: ' || v_name || ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('===================================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('Course Code', 12) || RPAD('Course Name', 30) || RPAD('Credits', 10) || RPAD('Score', 10) || RPAD('Grade', 8));
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

        -- Cursor FOR loop over the student's enrollments
        FOR r IN (
            SELECT c.course_code, c.course_name, c.credits, e.score, e.grade
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
        ) LOOP
            IF r.score IS NULL THEN
                v_score_txt := 'Not graded';
            ELSE
                v_score_txt := TO_CHAR(r.score);
            END IF;

            v_grade_txt := NVL(r.grade, '-');

            -- Print each course row with fixed padding width
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r.course_code, 12) || 
                RPAD(r.course_name, 30) || 
                RPAD(TO_CHAR(r.credits), 10) || 
                RPAD(v_score_txt, 10) || 
                RPAD(v_grade_txt, 8)
            );
        END LOOP;

        -- Fetch cumulative GPA and total active credits/tuition
        SELECT NVL(gpa, 0) INTO v_gpa FROM students WHERE student_id = p_student_id;
        v_total_cred := tuition_for_student(p_student_id) / reg_constants_pkg.c_tuition_per_credit;

        -- Print summary footer
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Cumulative GPA: ' || TO_CHAR(v_gpa, '9.99') || 
                             ' | Total Credits (Active): ' || v_total_cred || 
                             ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
        DBMS_OUTPUT.PUT_LINE('===================================================');
    END student_transcript;

    -- ===================================================
    -- PROCEDURE : course_report (Phase 4.3)
    -- Purpose  : Generates a department course report using explicit outer/inner cursors, seats left, and letter grades (Rules R5, R6)
    -- ===================================================
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department, max_students
            FROM courses
            WHERE (p_department IS NULL OR department = p_department)
            ORDER BY department, course_code;

        CURSOR c_enrollments(p_cid NUMBER) IS
            SELECT score, grade
            FROM enrollments
            WHERE course_id = p_cid;

        v_seats       NUMBER;
        v_a_count     NUMBER;
        v_b_count     NUMBER;
        v_c_count     NUMBER;
        v_d_count     NUMBER;
        v_f_count     NUMBER;
        v_ungraded    NUMBER;
        v_calc_grade  VARCHAR2(2);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - DEPARTMENT: ' || NVL(p_department, 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE('===================================================');

        FOR crs IN c_courses LOOP
            v_seats := reg_util_pkg.seats_left(crs.course_id);

            v_a_count := 0; v_b_count := 0; v_c_count := 0; 
            v_d_count := 0; v_f_count := 0; v_ungraded := 0;

            FOR enr IN c_enrollments(crs.course_id) LOOP
                IF enr.score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    v_calc_grade := reg_util_pkg.letter_grade(enr.score);
                    IF v_calc_grade = 'A' THEN v_a_count := v_a_count + 1;
                    ELSIF v_calc_grade = 'B' THEN v_b_count := v_b_count + 1;
                    ELSIF v_calc_grade = 'C' THEN v_c_count := v_c_count + 1;
                    ELSIF v_calc_grade = 'D' THEN v_d_count := v_d_count + 1;
                    ELSIF v_calc_grade = 'F' THEN v_f_count := v_f_count + 1;
                    END IF;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('Course: ' || crs.course_code || ' - ' || crs.course_name || 
                                 ' | Dept: ' || crs.department || 
                                 ' | Seats Left: ' || NVL(TO_CHAR(v_seats), 'N/A'));
            DBMS_OUTPUT.PUT_LINE('  Grades -> A: ' || v_a_count || 
                                 ', B: ' || v_b_count || 
                                 ', C: ' || v_c_count || 
                                 ', D: ' || v_d_count || 
                                 ', F: ' || v_f_count || 
                                 ' | Ungraded: ' || v_ungraded);
            DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
        END LOOP;
    END course_report;

END report_pkg;
/


SET SERVEROUTPUT ON;

BEGIN
    DBMS_OUTPUT.PUT_LINE('--- TESTING STUDENT TRANSCRIPT ---');
    report_pkg.student_transcript(1001);
    
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '--- TESTING COURSE REPORT (CS DEPARTMENT) ---');
    report_pkg.course_report('CS');
END;
/


-- ===================================================
-- PHASE 4.3 : course_report procedure
-- Purpose : Generates a department course report using explicit outer/inner cursors, seats left, and letter grades (Rules R5, R6)
-- ===================================================

CREATE OR REPLACE PACKAGE report_pkg IS
    -- Course report (Phase 4.3)
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department, max_students
            FROM courses
            WHERE (p_department IS NULL OR UPPER(TRIM(department)) = UPPER(TRIM(p_department)))
            ORDER BY department, course_code;

        CURSOR c_enrollments(p_cid NUMBER) IS
            SELECT score, grade
            FROM enrollments
            WHERE course_id = p_cid;

        v_seats       NUMBER;
        v_a_count     NUMBER;
        v_b_count     NUMBER;
        v_c_count     NUMBER;
        v_d_count     NUMBER;
        v_f_count     NUMBER;
        v_ungraded    NUMBER;
        v_calc_grade  VARCHAR2(2);
        v_found       BOOLEAN := FALSE;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('===================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - DEPARTMENT: ' || NVL(UPPER(p_department), 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE('===================================================');

        FOR crs IN c_courses LOOP
            v_found := TRUE;
            v_seats := reg_util_pkg.seats_left(crs.course_id);

            v_a_count := 0; v_b_count := 0; v_c_count := 0; 
            v_d_count := 0; v_f_count := 0; v_ungraded := 0;

            FOR enr IN c_enrollments(crs.course_id) LOOP
                IF enr.score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    v_calc_grade := reg_util_pkg.letter_grade(enr.score);
                    IF v_calc_grade = 'A' THEN v_a_count := v_a_count + 1;
                    ELSIF v_calc_grade = 'B' THEN v_b_count := v_b_count + 1;
                    ELSIF v_calc_grade = 'C' THEN v_c_count := v_c_count + 1;
                    ELSIF v_calc_grade = 'D' THEN v_d_count := v_d_count + 1;
                    ELSIF v_calc_grade = 'F' THEN v_f_count := v_f_count + 1;
                    END IF;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE('Course: ' || crs.course_code || ' - ' || crs.course_name || 
                                 ' | Dept: ' || crs.department || 
                                 ' | Seats Left: ' || NVL(TO_CHAR(v_seats), 'N/A'));
            DBMS_OUTPUT.PUT_LINE('  Grades -> A: ' || v_a_count || 
                                 ', B: ' || v_b_count || 
                                 ', C: ' || v_c_count || 
                                 ', D: ' || v_d_count || 
                                 ', F: ' || v_f_count || 
                                 ' | Ungraded: ' || v_ungraded);
            DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
        END LOOP;

        IF NOT v_found THEN
            DBMS_OUTPUT.PUT_LINE('No courses found for department: ' || p_department);
        END IF;
    END course_report;

END report_pkg;
/

-- Test Script for Phase 4.3
SET SERVEROUTPUT ON;

BEGIN
    report_pkg.course_report('Computer Science');
END;
/













