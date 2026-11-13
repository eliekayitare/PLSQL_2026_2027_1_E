CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed OUT NUMBER,
    p_unchanged OUT NUMBER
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
          ) >= p_min_graded;

    v_old_gpa students.gpa%TYPE;
    v_new_gpa students.gpa%TYPE;
BEGIN
    p_changed := 0;
    p_unchanged := 0;

    FOR v_student IN c_students LOOP
        pr_recalculate_gpa(
            v_student.student_id,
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

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor
        FROM courses
        WHERE p_department IS NULL
           OR department = p_department
        ORDER BY course_code;

    CURSOR c_enrollments (
        p_course_id courses.course_id%TYPE
    ) IS
        SELECT score
        FROM enrollments
        WHERE course_id = p_course_id
          AND status = 'Active';

    v_course c_courses%ROWTYPE;
    v_score NUMBER;
    v_graded NUMBER;
    v_total_score NUMBER;
    v_average NUMBER;
    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;
    v_course_count NUMBER := 0;
    v_department_graded NUMBER := 0;
    v_department_score NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('COURSE REPORT');
    DBMS_OUTPUT.PUT_LINE('Department: ' || NVL(p_department, 'All Departments'));

    OPEN c_courses;

    LOOP
        FETCH c_courses INTO v_course;
        EXIT WHEN c_courses%NOTFOUND;

        v_course_count := v_course_count + 1;
        v_graded := 0;
        v_total_score := 0;
        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;

        FOR v_enrollment IN c_enrollments(v_course.course_id) LOOP
            IF v_enrollment.score IS NOT NULL THEN
                v_score := v_enrollment.score;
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

        IF v_graded > 0 THEN
            v_average := ROUND(v_total_score / v_graded, 2);
        ELSE
            v_average := NULL;
        END IF;

        v_department_graded := v_department_graded + v_graded;
        v_department_score := v_department_score + v_total_score;

        DBMS_OUTPUT.PUT_LINE('----------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course.course_code || ' - ' || v_course.course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_course.instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' || fn_seats_left(v_course.course_id));
        DBMS_OUTPUT.PUT_LINE('Number graded: ' || v_graded);
        DBMS_OUTPUT.PUT_LINE('Average score: ' || NVL(TO_CHAR(v_average), 'N/A'));
        DBMS_OUTPUT.PUT_LINE(
            'Grades A: ' || v_a ||
            ' B: ' || v_b ||
            ' C: ' || v_c ||
            ' D: ' || v_d ||
            ' F: ' || v_f
        );
    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Department total courses: ' || v_course_count);
    DBMS_OUTPUT.PUT_LINE('Department total graded enrollments: ' || v_department_graded);

    IF v_department_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Department average score: ' ||
            ROUND(v_department_score / v_department_graded, 2)
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department average score: N/A');
    END IF;

EXCEPTION
    WHEN OTHERS THEN
        IF c_courses%ISOPEN THEN
            CLOSE c_courses;
        END IF;
        RAISE;
END;
/

DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas(
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('Default p_min_graded');
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);

    pr_recalculate_all_gpas(
        p_min_graded => 3,
        p_changed => v_changed,
        p_unchanged => v_unchanged
    );

    DBMS_OUTPUT.PUT_LINE('p_min_graded = 3');
    DBMS_OUTPUT.PUT_LINE('Changed: ' || v_changed);
    DBMS_OUTPUT.PUT_LINE('Unchanged: ' || v_unchanged);
END;
/

BEGIN
    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report;
END;
/

ROLLBACK;







SET SERVEROUTPUT ON

BEGIN
    pr_course_report('Computer Science');
    pr_course_report(p_department => 'English');
    pr_course_report;
END;
/
