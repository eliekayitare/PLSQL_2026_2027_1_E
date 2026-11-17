-- =========================================================================
-- AUCA Registrar Module 
-- Student ID: 29677
-- =========================================================================
--Phase 3: Batch Processing and Reports with Cursors.
--Procedure 3.1: pr_recalculate_all_gpas.
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas
(
p_min_graded IN NUMBER DEFAULT 1,
p_changed OUT NUMBER,
p_unchanged OUT NUMBER
)
IS
v_old_gpa NUMBER;
v_new_gpa NUMBER;
CURSOR c_students IS
SELECT s.student_id FROM students s
WHERE s.status = 'Active'
AND (
SELECT COUNT(*)
FROM enrollments e
WHERE e.student_id = s.student_id
AND e.score IS NOT NULL
) >= p_min_graded;
BEGIN
p_changed := 0;
p_unchanged := 0;
FOR rec IN c_students LOOP
pr_recalculate_gpa
(
rec.student_id,
v_old_gpa,
v_new_gpa
);
IF v_old_gpa = v_new_gpa THEN
p_unchanged := p_unchanged + 1;
ELSE
p_changed := p_changed + 1;
END IF;
END LOOP;
END;
/

--Calling the procedure
DECLARE
    v_changed NUMBER;
    v_unchanged NUMBER;
BEGIN
    pr_recalculate_all_gpas
    (
        p_min_graded => 3,
        p_changed    => v_changed,
        p_unchanged  => v_unchanged
    );
    DBMS_OUTPUT.PUT_LINE( 'Changed: ' || v_changed );
    DBMS_OUTPUT.PUT_LINE( 'Unchanged: ' || v_unchanged);
END;
/

--Procedure 3.2: pr_course_report
CREATE OR REPLACE PROCEDURE pr_course_report
(
    p_department IN VARCHAR2 DEFAULT NULL
)
IS
    CURSOR c_courses IS
        SELECT
            course_id,
            course_code,
            course_name,
            max_students
        FROM courses;
    v_course_id      courses.course_id%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_course_name    courses.course_name%TYPE;
    v_max_students   courses.max_students%TYPE;
    v_seats_left     NUMBER;
    v_graded         NUMBER;
    v_avg_score      NUMBER;
    v_a NUMBER;
    v_b NUMBER;
    v_c NUMBER;
    v_d NUMBER;
    v_f NUMBER;
BEGIN
    OPEN c_courses;
    LOOP
        FETCH c_courses INTO
            v_course_id,
            v_course_code,
            v_course_name,
            v_max_students;
        EXIT WHEN c_courses%NOTFOUND;
        SELECT COUNT(*)
        INTO v_graded
        FROM enrollments
        WHERE course_id = v_course_id
        AND score IS NOT NULL;
        SELECT NVL(ROUND(AVG(score),2),0)
        INTO v_avg_score
        FROM enrollments
        WHERE course_id = v_course_id
        AND score IS NOT NULL;
        SELECT COUNT(*)
        INTO v_a
        FROM enrollments
        WHERE course_id = v_course_id
        AND grade = 'A';
        SELECT COUNT(*)
        INTO v_b
        FROM enrollments
        WHERE course_id = v_course_id
        AND grade = 'B';
        SELECT COUNT(*)
        INTO v_c
        FROM enrollments
        WHERE course_id = v_course_id
        AND grade = 'C';
        SELECT COUNT(*)
        INTO v_d
        FROM enrollments
        WHERE course_id = v_course_id
        AND grade = 'D';
        SELECT COUNT(*)
        INTO v_f
        FROM enrollments
        WHERE course_id = v_course_id
        AND grade = 'F';
        v_seats_left := fn_seats_left(v_course_id);
        DBMS_OUTPUT.PUT_LINE('--------------------------------');
        DBMS_OUTPUT.PUT_LINE( 'Course: ' || v_course_code || ' - ' || v_course_name );
        DBMS_OUTPUT.PUT_LINE( 'Seats Left: ' ||v_seats_left );
        DBMS_OUTPUT.PUT_LINE( 'Graded Students: ' || v_graded );
        DBMS_OUTPUT.PUT_LINE( 'Average Score: ' || v_avg_score);
        DBMS_OUTPUT.PUT_LINE(
            'A=' || v_a ||
            ' B=' || v_b ||
            ' C=' || v_c ||
            ' D=' || v_d ||
            ' F=' || v_f
        );
    END LOOP;
    CLOSE c_courses;
END;
/

