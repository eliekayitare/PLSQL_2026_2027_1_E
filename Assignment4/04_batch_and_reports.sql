-- ============================================================
-- Purpose: Recalculate GPA for all eligible active students.
-- Parameters: p_min_graded IN, p_changed OUT, p_unchanged OUT.
-- Rules: R7, R8.
-- Names: Nelia Pius Okumu
-- ID: 28215
-- ============================================================

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed   OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    CURSOR c_students IS
        SELECT student_id
        FROM students
        WHERE status = 'Active';

    v_graded_count NUMBER;
    v_old_gpa      students.gpa%TYPE;
    v_new_gpa      students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR student_rec IN c_students LOOP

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
END pr_recalculate_all_gpas;
/

--Testing
SET SERVEROUTPUT ON;

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/

-- Testing
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/

-- ===========================================================
-- Purpose: Display enrollment and grade reports for courses.
-- Parameter: p_department IN VARCHAR2 DEFAULT NULL.
-- Rules: R5, R6, R7.
-- Names: Nelia Pius Okumu
-- ID: 28215
-- ===========================================================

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
        ORDER BY course_code;

    CURSOR c_enrollments(p_course_id NUMBER) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = 'Active';

    v_graded NUMBER;
    v_total_score NUMBER;
    v_average NUMBER;
    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_department_total NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT');

    FOR course_rec IN c_courses LOOP

        v_graded := 0;
        v_total_score := 0;
        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        DBMS_OUTPUT.PUT_LINE('----------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || course_rec.course_code ||
                             ' - ' || course_rec.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || course_rec.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' ||
                             fn_seats_left(course_rec.course_id));

        FOR enrollment_rec IN c_enrollments(course_rec.course_id) LOOP

            IF enrollment_rec.score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + enrollment_rec.score;
            END IF;

            CASE enrollment_rec.grade
                WHEN 'A' THEN v_a := v_a + 1;
                WHEN 'B' THEN v_b := v_b + 1;
                WHEN 'C' THEN v_c := v_c + 1;
                WHEN 'D' THEN v_d := v_d + 1;
                WHEN 'F' THEN v_f := v_f + 1;
                ELSE NULL;
            END CASE;

        END LOOP;

        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Graded students: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE('Average score: ' ||
                             NVL(TO_CHAR(v_average), 'No grades'));
        DBMS_OUTPUT.PUT_LINE(
            'Grades: A=' || v_a ||
            ', B=' || v_b ||
            ', C=' || v_c ||
            ', D=' || v_d ||
            ', F=' || v_f
        );

        v_department_total := v_department_total + v_graded;

    END LOOP;

    DBMS_OUTPUT.PUT_LINE('----------------------------');
    DBMS_OUTPUT.PUT_LINE('Department total graded enrollments: ' ||
                         v_department_total);

END pr_course_report;
/

-- Testing
SET SERVEROUTPUT ON;

BEGIN
    pr_course_report('Computer Science');
    pr_course_report('English');
    pr_course_report;
END;
/

-- Check all procedures are valid
SELECT object_name, status
FROM user_objects
WHERE object_type = 'PROCEDURE'
AND object_name IN (
    'PR_RECALCULATE_ALL_GPAS',
    'PR_COURSE_REPORT'
);