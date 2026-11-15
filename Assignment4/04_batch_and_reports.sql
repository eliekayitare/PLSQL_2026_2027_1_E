-- =========================================================
/*
    Procedure: pr_recalculate_all_gpas
    Purpose: Recalculate GPAs for Active students who have at least
             the required number of graded courses.
    Parameters:
        p_min_graded IN NUMBER DEFAULT 1
        p_changed OUT NUMBER
        p_unchanged OUT NUMBER
    Rules: R7 - GPA calculation and update.
    Author: [NSHIZIRUNGU SHEMA CHRISTIAN]
    Student ID: [29684]
*/
-- =========================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    CURSOR c_active_students IS
        SELECT student_id
        FROM students
        WHERE status = 'Active'
        ORDER BY student_id;

    v_graded_count NUMBER;
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;

BEGIN
    p_changed := 0;
    p_unchanged := 0;

    IF p_min_graded IS NULL OR p_min_graded < 1 THEN
        RAISE_APPLICATION_ERROR(
            -20010,
            'Minimum graded courses must be at least 1.'
        );
    END IF;

    FOR student_rec IN c_active_students LOOP

        SELECT COUNT(*)
        INTO v_graded_count
        FROM enrollments
        WHERE student_id = student_rec.student_id
          AND score IS NOT NULL;

        IF v_graded_count >= p_min_graded THEN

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

-- =========================================================
/*
    Procedure: pr_course_report
    Purpose: Display a report for courses in one department
             or all departments.
    Parameters:
        p_department IN VARCHAR2 DEFAULT NULL
    Rules: Uses fn_seats_left to calculate available seats.
    Author: [NSHIZIRUNGU SHEMA CHRISTIAN]
    Student ID: [29684]
*/
-- =========================================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id,
               course_code,
               course_name,
               instructor,
               department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY department, course_code;
        
            v_course_id   courses.course_id%TYPE;
            v_course_code courses.course_code%TYPE;
            v_course_name courses.course_name%TYPE;
            v_instructor  courses.instructor%TYPE;
            v_department  courses.department%TYPE;

    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id
        ORDER BY enrollment_id;

    v_seats_left NUMBER;
    v_graded_count NUMBER;
    v_score_total NUMBER;
    v_average_score NUMBER;

    v_a_count NUMBER;
    v_b_count NUMBER;
    v_c_count NUMBER;
    v_d_count NUMBER;
    v_f_count NUMBER;

    v_total_courses NUMBER := 0;
    v_total_graded  NUMBER := 0;
    v_total_score   NUMBER := 0;

    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;

BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('             COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('========================================');

    IF p_department IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Department: ALL DEPARTMENTS');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
    END IF;

    DBMS_OUTPUT.PUT_LINE('========================================');

    OPEN c_courses;

    LOOP
        FETCH c_courses INTO
            v_course_id,
            v_course_code,
            v_course_name,
            v_instructor,
            v_department;

        EXIT WHEN c_courses%NOTFOUND;

        v_graded_count := 0;
        v_score_total := 0;

        v_a_count := 0;
        v_b_count := 0;
        v_c_count := 0;
        v_d_count := 0;
        v_f_count := 0;

        v_total_courses := v_total_courses + 1;

        v_seats_left := fn_seats_left(v_course_id);

        FOR enrollment_rec IN c_enrollments(v_course_id) LOOP

            IF enrollment_rec.score IS NOT NULL THEN

                v_graded_count := v_graded_count + 1;
                v_score_total := v_score_total + enrollment_rec.score;

                CASE UPPER(enrollment_rec.grade)
                    WHEN 'A' THEN
                        v_a_count := v_a_count + 1;
                    WHEN 'B' THEN
                        v_b_count := v_b_count + 1;
                    WHEN 'C' THEN
                        v_c_count := v_c_count + 1;
                    WHEN 'D' THEN
                        v_d_count := v_d_count + 1;
                    WHEN 'F' THEN
                        v_f_count := v_f_count + 1;
                    ELSE
                        NULL;
                END CASE;

            END IF;

        END LOOP;

        IF v_graded_count > 0 THEN
            v_average_score :=
                ROUND(v_score_total / v_graded_count, 2);
        ELSE
            v_average_score := NULL;
        END IF;

        v_total_graded := v_total_graded + v_graded_count;
        v_total_score := v_total_score + v_score_total;

        v_total_a := v_total_a + v_a_count;
        v_total_b := v_total_b + v_b_count;
        v_total_c := v_total_c + v_c_count;
        v_total_d := v_total_d + v_d_count;
        v_total_f := v_total_f + v_f_count;

        -- Print the current course report.
        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course_code || ' - ' || v_course_name
        );
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats_left);
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded_count);

        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' ||
            NVL(TO_CHAR(v_average_score), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a_count ||
            ', B=' || v_b_count ||
            ', C=' || v_c_count ||
            ', D=' || v_d_count ||
            ', F=' || v_f_count
        );

    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('             REPORT TOTAL');
    DBMS_OUTPUT.PUT_LINE('========================================');

    DBMS_OUTPUT.PUT_LINE('Total courses: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Total graded: ' || v_total_graded);

    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Overall average: ' ||
            ROUND(v_total_score / v_total_graded, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Overall average: N/A');
    END IF;

    DBMS_OUTPUT.PUT_LINE(
        'Grade totals: A=' || v_total_a ||
        ', B=' || v_total_b ||
        ', C=' || v_total_c ||
        ', D=' || v_total_d ||
        ', F=' || v_total_f
    );

    DBMS_OUTPUT.PUT_LINE('========================================');

EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;

        RAISE;
END;
/


DECLARE
    v_changed_default NUMBER;
    v_unchanged_default NUMBER;
    v_changed_3 NUMBER;
    v_unchanged_3 NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========== GPA BATCH TEST ==========');

    pr_recalculate_all_gpas(
        p_changed   => v_changed_default,
        p_unchanged => v_unchanged_default
    );

    DBMS_OUTPUT.PUT_LINE('Test 1: Default minimum (1 graded course)');
    DBMS_OUTPUT.PUT_LINE('GPAs changed: ' || v_changed_default);
    DBMS_OUTPUT.PUT_LINE('GPAs unchanged: ' || v_unchanged_default);

    DBMS_OUTPUT.PUT_LINE('------------------------------------');

    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed    => v_changed_3,
        p_unchanged  => v_unchanged_3
    );

    DBMS_OUTPUT.PUT_LINE('Test 2: Minimum of 3 graded courses');
    DBMS_OUTPUT.PUT_LINE('GPAs changed: ' || v_changed_3);
    DBMS_OUTPUT.PUT_LINE('GPAs unchanged: ' || v_unchanged_3);

    DBMS_OUTPUT.PUT_LINE('====================================');
END;
/


BEGIN
    DBMS_OUTPUT.PUT_LINE(
        '========== COMPUTER SCIENCE =========='
    );

    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE(
        '========== ENGLISH =========='
    );

    pr_course_report(
        p_department => 'English'
    );

    DBMS_OUTPUT.PUT_LINE(
        '========== ALL DEPARTMENTS =========='
    );

    pr_course_report();

END;
/


SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
  AND object_name IN (
      'PR_RECALCULATE_ALL_GPAs',
      'PR_COURSE_REPORT'
  )
ORDER BY object_name;

