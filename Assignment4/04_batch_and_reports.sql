
-- ===========================================
-- AUCA REGISTRAR MODULE
-- PHASE 3: BATCH PROCESSING AND REPORTS
-- Author: Mazimpaka Ikirezi Ora Lesly
-- Student ID: 27802
-- ===========================================


-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Recalculates GPAs for Active students
-- Params  : p_min_graded IN NUMBER DEFAULT 1
--           p_changed OUT NUMBER
--           p_unchanged OUT NUMBER
-- Rules   : R7, R8, R9
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas(
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
    v_graded NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR student_rec IN (
        SELECT student_id
        FROM students
        WHERE status = 'Active'
    )
    LOOP
        SELECT COUNT(*)
        INTO v_graded
        FROM enrollments
        WHERE student_id = student_rec.student_id
        AND score IS NOT NULL;

        IF v_graded >= p_min_graded THEN

            pr_recalculate_gpa(
                student_rec.student_id,
                v_old_gpa,
                v_new_gpa
            );

            IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
                p_changed := p_changed + 1;
            ELSE
                p_unchanged := p_unchanged + 1;
            END IF;

        END IF;
    END LOOP;
END;
/


-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : Displays course enrollment reports
-- Params  : p_department IN VARCHAR2 DEFAULT NULL
-- Rules   : R3, R6, R7, R9
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_course_report(
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR course_cursor IS
        SELECT course_id, course_code, course_name,
               instructor, department
        FROM courses
        WHERE p_department IS NULL
           OR LOWER(department) = LOWER(p_department)
        ORDER BY course_code;

    CURSOR enrollment_cursor(p_course_id courses.course_id%TYPE) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id
        AND status = 'Active';

    v_course course_cursor%ROWTYPE;
    v_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;

    v_graded NUMBER;
    v_total_score NUMBER;
    v_average NUMBER;
    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
BEGIN
    OPEN course_cursor;

    LOOP
        FETCH course_cursor INTO v_course;
        EXIT WHEN course_cursor%NOTFOUND;

        v_graded := 0;
        v_total_score := 0;
        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_total_courses := v_total_courses + 1;

        OPEN enrollment_cursor(v_course.course_id);

        LOOP
            FETCH enrollment_cursor INTO v_score, v_grade;
            EXIT WHEN enrollment_cursor%NOTFOUND;

            IF v_score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + v_score;

                CASE fn_letter_grade(v_score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        CLOSE enrollment_cursor;

        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        v_total_graded := v_total_graded + v_graded;

        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );
        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' || v_course.instructor
        );
        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || v_course.department
        );
        DBMS_OUTPUT.PUT_LINE(
            'Seats left: ' || fn_seats_left(v_course.course_id)
        );
        DBMS_OUTPUT.PUT_LINE(
            'Number graded: ' || v_graded
        );
        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' || NVL(TO_CHAR(v_average), 'N/A')
        );
        DBMS_OUTPUT.PUT_LINE(
            'Grades A: ' || v_a ||
            ', B: ' || v_b ||
            ', C: ' || v_c ||
            ', D: ' || v_d ||
            ', F: ' || v_f
        );

    END LOOP;

    CLOSE course_cursor;

    DBMS_OUTPUT.PUT_LINE('================================');
    DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL');
    DBMS_OUTPUT.PUT_LINE('Courses: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Graded enrollments: ' || v_total_graded);
    DBMS_OUTPUT.PUT_LINE('================================');

EXCEPTION
    WHEN OTHERS THEN
        IF course_cursor%ISOPEN THEN
            CLOSE course_cursor;
        END IF;
        RAISE;
END;
/


-- ===========================================
-- TEST 1: DEFAULT PARAMETER
-- ===========================================

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Default minimum graded:');
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/


-- ===========================================
-- TEST 2: NAMED NOTATION
-- ===========================================

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Minimum graded = 3:');
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/


-- ===========================================
-- TEST 3: COMPUTER SCIENCE
-- ===========================================

BEGIN
    pr_course_report('Computer Science');
END;
/


-- ===========================================
-- TEST 4: ENGLISH USING NAMED NOTATION
-- ===========================================

BEGIN
    pr_course_report(p_department => 'English');
END;
/


-- ===========================================
-- TEST 5: ALL DEPARTMENTS
-- ===========================================

BEGIN
    pr_course_report;
END;
/


-- ===========================================
-- VERIFY PHASE 3
-- ===========================================

SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
AND object_name IN (
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY object_name;


-- ===========================================
-- END OF PHASE 3
-- ===========================================


