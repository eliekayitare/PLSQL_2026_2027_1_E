
-- 3.1 pr_recalculate_all_gpas

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
)
IS
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR r IN (
        SELECT s.student_id
        FROM students s
        WHERE s.status = 'Active'
        AND (
            SELECT COUNT(*)
            FROM enrollments e
            WHERE e.student_id = s.student_id
            AND e.score IS NOT NULL
        ) >= p_min_graded
    )
    LOOP
        pr_recalculate_gpa(
            r.student_id,
            v_old_gpa,
            v_new_gpa
        );

        IF v_old_gpa <> v_new_gpa THEN
            p_changed := p_changed + 1;
        ELSE
            p_unchanged := p_unchanged + 1;
        END IF;
    END LOOP;
END;
/


-- 3.2 pr_course_report

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, department
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department;

    CURSOR c_enrollments (p_course_id NUMBER) IS
        SELECT grade, score
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = 'Active';

    v_course c_courses%ROWTYPE;
    v_grade VARCHAR2(2);
    v_score NUMBER;

    v_seats NUMBER;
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
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_graded := 0;
        v_total_score := 0;

        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        v_seats := fn_seats_left(v_course.course_id);

        OPEN c_enrollments(v_course.course_id);

        LOOP
            FETCH c_enrollments INTO v_grade, v_score;
            EXIT WHEN c_enrollments%NOTFOUND;

            IF v_score IS NOT NULL THEN
                v_graded := v_graded + 1;
                v_total_score := v_total_score + v_score;

                CASE v_grade
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                END CASE;
            END IF;
        END LOOP;

        CLOSE c_enrollments;

        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := 0;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code ||
                             ' - ' || v_course.course_name);

        DBMS_OUTPUT.PUT_LINE('Seats left: ' || v_seats ||
                             ', Graded: ' || v_graded);

        DBMS_OUTPUT.PUT_LINE('Average: ' || v_average);

        DBMS_OUTPUT.PUT_LINE('A: ' || v_a ||
                             ', B: ' || v_b ||
                             ', C: ' || v_c ||
                             ', D: ' || v_d ||
                             ', F: ' || v_f);

        v_total_courses := v_total_courses + 1;
        v_total_graded := v_total_graded + v_graded;

    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('Department Total: Courses = ' ||
                         v_total_courses ||
                         ', Graded = ' || v_total_graded);
END;
/
