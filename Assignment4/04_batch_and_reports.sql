/*
Purpose: Recalculate GPA for multiple active students.
Parameters:
p_min_graded IN NUMBER - minimum graded courses required.
p_changed OUT NUMBER - number of GPAs changed.
p_unchanged OUT NUMBER - number of GPAs unchanged.
Return: Counts through OUT parameters.
Rules applied: R7, R8, R9.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas(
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

    FOR student_rec IN (
        SELECT S.STUDENT_ID
        FROM STUDENTS S
        WHERE S.STATUS = 'Active'
        AND (
            SELECT COUNT(*)
            FROM ENROLLMENTS E
            WHERE E.STUDENT_ID = S.STUDENT_ID
            AND E.SCORE IS NOT NULL
        ) >= p_min_graded
    )
    LOOP
        pr_recalculate_gpa(
            student_rec.STUDENT_ID,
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






/*
Purpose: Display a report for courses.
Parameter:
p_department IN VARCHAR2 - department to filter courses.
Rules applied: R6, R7, R8, R9.
Author: Ornella
Student ID: 29204
*/

CREATE OR REPLACE PROCEDURE pr_course_report(
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT COURSE_ID, COURSE_CODE, COURSE_NAME,
               INSTRUCTOR, DEPARTMENT
        FROM COURSES
        WHERE p_department IS NULL
        OR DEPARTMENT = p_department;

    CURSOR c_enrollments(p_id NUMBER) IS
        SELECT SCORE, GRADE
        FROM ENROLLMENTS
        WHERE COURSE_ID = p_id;

    v_course_id COURSES.COURSE_ID%TYPE;
    v_course_code COURSES.COURSE_CODE%TYPE;
    v_course_name COURSES.COURSE_NAME%TYPE;
    v_instructor COURSES.INSTRUCTOR%TYPE;
    v_department COURSES.DEPARTMENT%TYPE;

    v_score ENROLLMENTS.SCORE%TYPE;
    v_grade ENROLLMENTS.GRADE%TYPE;

    v_graded NUMBER;
    v_sum NUMBER;
    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;

    v_total_courses NUMBER := 0;
    v_total_graded NUMBER := 0;
    v_total_sum NUMBER := 0;

BEGIN
    OPEN c_courses;

    LOOP
        FETCH c_courses INTO
            v_course_id, v_course_code, v_course_name,
            v_instructor, v_department;

        EXIT WHEN c_courses%NOTFOUND;

        v_graded := 0;
        v_sum := 0;
        v_a := 0;
        v_b := 0;
        v_c := 0;
        v_d := 0;
        v_f := 0;
OPEN c_enrollments(v_course_id);

LOOP
    FETCH c_enrollments INTO v_score, v_grade;
    EXIT WHEN c_enrollments%NOTFOUND;

    IF v_score IS NOT NULL THEN
        v_graded := v_graded + 1;
        v_sum := v_sum + v_score;
    END IF;

    CASE v_grade
        WHEN 'A' THEN v_a := v_a + 1;
        WHEN 'B' THEN v_b := v_b + 1;
        WHEN 'C' THEN v_c := v_c + 1;
        WHEN 'D' THEN v_d := v_d + 1;
        WHEN 'F' THEN v_f := v_f + 1;
        ELSE NULL;
    END CASE;

END LOOP;

CLOSE c_enrollments;

        v_total_courses := v_total_courses + 1;
        v_total_graded := v_total_graded + v_graded;
        v_total_sum := v_total_sum + v_sum;

        DBMS_OUTPUT.PUT_LINE('-------------------------');
        DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_code ||
                             ' - ' || v_course_name);
        DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
        DBMS_OUTPUT.PUT_LINE('Seats left: ' ||
                             fn_seats_left(v_course_id));
        DBMS_OUTPUT.PUT_LINE('Graded students: ' || v_graded);

        IF v_graded > 0 THEN
            DBMS_OUTPUT.PUT_LINE('Average score: ' ||
                                 ROUND(v_sum / v_graded, 2));
        ELSE
            DBMS_OUTPUT.PUT_LINE('Average score: No scores');
        END IF;

        DBMS_OUTPUT.PUT_LINE('A: ' || v_a || ', B: ' || v_b ||
                             ', C: ' || v_c || ', D: ' || v_d ||
                             ', F: ' || v_f);

    END LOOP;

    CLOSE c_courses;

    DBMS_OUTPUT.PUT_LINE('========== DEPARTMENT TOTAL ==========');
    DBMS_OUTPUT.PUT_LINE('Total courses: ' || v_total_courses);
    DBMS_OUTPUT.PUT_LINE('Total graded students: ' || v_total_graded);

    IF v_total_graded > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Department average: ' ||
                             ROUND(v_total_sum / v_total_graded, 2));
    ELSE
        DBMS_OUTPUT.PUT_LINE('Department average: No scores');
    END IF;

END;
/