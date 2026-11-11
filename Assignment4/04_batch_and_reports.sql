SET SERVEROUTPUT ON;

-- ============================================================
-- PROCEDURE 1: pr_recalculate_all_gpas
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
)
IS
    CURSOR c_students IS
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
          AND (
              SELECT COUNT(*)
              FROM enrollments e
              WHERE e.student_id = s.student_id
                AND e.score IS NOT NULL
          ) >= NVL(p_min_graded, 1);

    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;

BEGIN

    p_changed := 0;
    p_unchanged := 0;

    FOR r_student IN c_students LOOP

        pr_recalculate_gpa(
            r_student.student_id,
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


-- ============================================================
-- PROCEDURE 2: pr_course_report
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS

    CURSOR c_courses IS
        SELECT
            course_id,
            course_code,
            course_name,
            instructor,
            department
        FROM courses
        WHERE p_department IS NULL
           OR UPPER(department) = UPPER(p_department)
        ORDER BY department, course_code;

    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id;

    v_course c_courses%ROWTYPE;

    v_seats_left NUMBER;
    v_graded_count NUMBER := 0;
    v_course_score_total NUMBER := 0;
    v_course_average NUMBER;

    v_grade VARCHAR2(2);

    v_a NUMBER := 0;
    v_b NUMBER := 0;
    v_c NUMBER := 0;
    v_d NUMBER := 0;
    v_f NUMBER := 0;

    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_total_score NUMBER := 0;

    v_total_a NUMBER := 0;
    v_total_b NUMBER := 0;
    v_total_c NUMBER := 0;
    v_total_d NUMBER := 0;
    v_total_f NUMBER := 0;

    v_total_average NUMBER;
    v_has_courses BOOLEAN := FALSE;

BEGIN

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('================================================');
    DBMS_OUTPUT.PUT_LINE(
        'COURSE REPORT: ' || NVL(p_department, 'ALL DEPARTMENTS')
    );
    DBMS_OUTPUT.PUT_LINE('================================================');

    OPEN c_courses;

    LOOP

        FETCH c_courses INTO v_course;

        EXIT WHEN c_courses%NOTFOUND;

        v_has_courses := TRUE;
        v_total_courses := v_total_courses + 1;

        v_seats_left := fn_seats_left(v_course.course_id);

        v_graded_count := 0;
        v_course_score_total := 0;
        v_course_average := NULL;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;


        -- Open the parameterized inner cursor.
        FOR r_enrollment IN c_enrollments(v_course.course_id) LOOP

            IF r_enrollment.score IS NOT NULL THEN

                v_graded_count := v_graded_count + 1;

                v_course_score_total :=
                    v_course_score_total + r_enrollment.score;

                v_grade := NVL(
                    r_enrollment.grade,
                    fn_letter_grade(r_enrollment.score)
                );

                CASE v_grade
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;

            END IF;

        END LOOP;


        IF v_graded_count > 0 THEN
            v_course_average :=
                ROUND(v_course_score_total / v_graded_count, 2);
        END IF;


        v_total_graded := v_total_graded + v_graded_count;

        v_total_score := v_total_score + v_course_score_total;

        v_total_a := v_total_a + v_a;
        v_total_b := v_total_b + v_b;
        v_total_c := v_total_c + v_c;
        v_total_d := v_total_d + v_d;
        v_total_f := v_total_f + v_f;


        DBMS_OUTPUT.PUT_LINE('-----------------------------------------------');

        DBMS_OUTPUT.PUT_LINE(
            'Course: ' || v_course.course_code ||
            ' - ' || v_course.course_name
        );

        DBMS_OUTPUT.PUT_LINE(
            'Instructor: ' || NVL(v_course.instructor, 'Not assigned')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Department: ' || NVL(v_course.department, 'Not assigned')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Seats left: ' || NVL(TO_CHAR(v_seats_left), 'N/A')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Number graded: ' || v_graded_count
        );

        DBMS_OUTPUT.PUT_LINE(
            'Average score: ' ||
            NVL(TO_CHAR(v_course_average), 'No graded scores')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );

    END LOOP;


    CLOSE c_courses;


    DBMS_OUTPUT.PUT_LINE('================================================');

    IF v_has_courses THEN

        IF v_total_graded > 0 THEN
            v_total_average :=
                ROUND(v_total_score / v_total_graded, 2);
        ELSE
            v_total_average := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('DEPARTMENT TOTAL');

        DBMS_OUTPUT.PUT_LINE(
            'Total courses: ' || v_total_courses
        );

        DBMS_OUTPUT.PUT_LINE(
            'Total graded enrollments: ' || v_total_graded
        );

        DBMS_OUTPUT.PUT_LINE(
            'Overall average score: ' ||
            NVL(TO_CHAR(v_total_average), 'No graded scores')
        );

        DBMS_OUTPUT.PUT_LINE(
            'Grade distribution: A=' || v_total_a ||
            ', B=' || v_total_b ||
            ', C=' || v_total_c ||
            ', D=' || v_total_d ||
            ', F=' || v_total_f
        );

    ELSE

        DBMS_OUTPUT.PUT_LINE(
            'No courses found for the selected department.'
        );

    END IF;

    DBMS_OUTPUT.PUT_LINE('================================================');

END;
/


-- ============================================================
-- VERIFY PROCEDURE COMPILATION
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT PHASE 3 PROCEDURE STATUS
PROMPT ============================================

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
AND object_name IN (
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY object_name;


PROMPT
PROMPT ============================================
PROMPT PHASE 3 COMPILATION ERRORS
PROMPT ============================================

SELECT name, type, line, position, text
FROM user_errors
WHERE name IN (
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY name, sequence;


-- ============================================================
-- TESTS FOR PHASE 3
-- ============================================================

SAVEPOINT phase3_test_start;

DECLARE

    v_changed NUMBER;
    v_unchanged NUMBER;

BEGIN

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('TESTING PHASE 3');
    DBMS_OUTPUT.PUT_LINE('============================================');


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('TEST 1: GPA batch using default parameter');

    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPAs changed: ' || v_changed
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPAs unchanged: ' || v_unchanged
    );


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('TEST 2: GPA batch with minimum 3 graded courses');

    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPAs changed: ' || v_changed
    );

    DBMS_OUTPUT.PUT_LINE(
        'GPAs unchanged: ' || v_unchanged
    );


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('TEST 3: Computer Science report');

    pr_course_report('Computer Science');


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('TEST 4: English report');

    pr_course_report(
        p_department => 'English'
    );


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('TEST 5: All departments report');

    pr_course_report;


    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('============================================');
    DBMS_OUTPUT.PUT_LINE('PHASE 3 TESTS COMPLETED');
    DBMS_OUTPUT.PUT_LINE('============================================');

END;
/


ROLLBACK TO phase3_test_start;


-- ============================================================
-- FINAL VERIFICATION AFTER TEST ROLLBACK
-- ============================================================

PROMPT
PROMPT ============================================
PROMPT FINAL PHASE 3 STATUS
PROMPT ============================================

SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
AND object_name IN (
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
)
ORDER BY object_name;


