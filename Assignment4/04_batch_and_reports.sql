
-- PHASE 3.1: BATCH GPA RECALCULATION
-- Author: Umwali Keza Kenia | ID: 29079
-- Rules: R7, R8

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

    CURSOR c_active_students IS
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
          AND (
              SELECT COUNT(e.score)
              FROM enrollments e
              WHERE e.student_id = s.student_id
          ) >= p_min_graded;

BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR student_rec IN c_active_students LOOP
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
    END LOOP;
END;
/

-- PHASE 3.2: COURSE REPORT
-- Author: Umwali Keza Kenia | ID: 29079

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name,
               instructor, department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY department, course_code;

    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course_rec c_courses%ROWTYPE;
    v_current_department courses.department%TYPE;

    v_seats_left NUMBER;
    v_graded_count NUMBER;
    v_total_score NUMBER;
    v_average_score NUMBER;

    v_grade_a NUMBER;
    v_grade_b NUMBER;
    v_grade_c NUMBER;
    v_grade_d NUMBER;
    v_grade_f NUMBER;

    v_department_courses NUMBER := 0;
    v_department_graded NUMBER := 0;
    v_department_score NUMBER := 0;
    v_course_count NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT');

    IF p_department IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Department: All Departments');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
    END IF;

    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course_rec;
        EXIT WHEN c_courses%NOTFOUND;

        IF v_current_department IS NOT NULL
           AND v_current_department <> v_course_rec.department THEN

            DBMS_OUTPUT.PUT_LINE(
                'Department total: ' || v_current_department ||
                ' | Courses: ' || v_department_courses ||
                ' | Graded: ' || v_department_graded ||
                ' | Average: ' ||
                CASE WHEN v_department_graded > 0
                     THEN TO_CHAR(ROUND(
                         v_department_score / v_department_graded, 2))
                     ELSE 'N/A'
                END
            );

            v_department_courses := 0;
            v_department_graded := 0;
            v_department_score := 0;
        END IF;

        v_current_department := v_course_rec.department;

        v_graded_count := 0;
        v_total_score := 0;
        v_grade_a := 0;
        v_grade_b := 0;
        v_grade_c := 0;
        v_grade_d := 0;
        v_grade_f := 0;

        v_seats_left := fn_seats_left(v_course_rec.course_id);

        FOR enrollment_rec IN c_enrollments(v_course_rec.course_id) LOOP
            IF enrollment_rec.score IS NOT NULL THEN
                v_graded_count := v_graded_count + 1;
                v_total_score := v_total_score + enrollment_rec.score;

                CASE enrollment_rec.grade
                    WHEN 'A' THEN v_grade_a := v_grade_a + 1;
                    WHEN 'B' THEN v_grade_b := v_grade_b + 1;
                    WHEN 'C' THEN v_grade_c := v_grade_c + 1;
                    WHEN 'D' THEN v_grade_d := v_grade_d + 1;
                    WHEN 'F' THEN v_grade_f := v_grade_f + 1;
                    ELSE NULL;
                END CASE;
            END IF;
        END LOOP;

        IF v_graded_count > 0 THEN
            v_average_score :=
                ROUND(v_total_score / v_graded_count, 2);
        ELSE
            v_average_score := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_rec.course_code ||
            ' - ' || v_course_rec.course_name
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course_rec.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('Graded enrollments: ' || v_graded_count);

        IF v_average_score IS NULL THEN
            DBMS_OUTPUT.PUT_LINE('Average score: N/A');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Average score: ' || v_average_score);
        END IF;

        DBMS_OUTPUT.PUT_LINE(
            'Grade distribution: A=' || v_grade_a ||
            ', B=' || v_grade_b ||
            ', C=' || v_grade_c ||
            ', D=' || v_grade_d ||
            ', F=' || v_grade_f
        );

        v_department_courses := v_department_courses + 1;
        v_department_graded := v_department_graded + v_graded_count;
        v_department_score := v_department_score + v_total_score;
        v_course_count := v_course_count + 1;
    END LOOP;

    CLOSE c_courses;

    IF v_current_department IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE(
            'Department total: ' || v_current_department ||
            ' | Courses: ' || v_department_courses ||
            ' | Graded: ' || v_department_graded ||
            ' | Average: ' ||
            CASE WHEN v_department_graded > 0
                 THEN TO_CHAR(ROUND(
                     v_department_score / v_department_graded, 2))
                 ELSE 'N/A'
            END
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('No courses found.');
    END IF;

    DBMS_OUTPUT.PUT_LINE('Total courses reported: ' || v_course_count);
    DBMS_OUTPUT.PUT_LINE('END OF COURSE REPORT');
END;
/

-- PHASE 3 TESTS

SET SERVEROUTPUT ON;
SET LINESIZE 180;

-- QUESTION 3.1: Both calls use the same original GPA baseline.
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    SAVEPOINT before_gpa_test;

    DBMS_OUTPUT.PUT_LINE('TEST 1: DEFAULT MINIMUM OF 1');

    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);

    ROLLBACK TO before_gpa_test;

    DBMS_OUTPUT.PUT_LINE('TEST 2: MINIMUM OF 3');

    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);

    ROLLBACK TO before_gpa_test;
END;
/

-- QUESTION 3.2: Required report calls.

BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 1: COMPUTER SCIENCE');
    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 2: ENGLISH');
    pr_course_report(p_department => 'English');

    DBMS_OUTPUT.PUT_LINE(CHR(10) || 'TEST 3: ALL DEPARTMENTS');
    pr_course_report;
END;
/
