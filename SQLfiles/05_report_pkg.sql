
SET SERVEROUTPUT ON



CREATE OR REPLACE PACKAGE report_pkg IS

    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- -------------------------------------------
    -- FUNCTION: tuition_for_credits
    -- Purpose : price of a number of credits
    -- Params  : p_credits IN NUMBER
    -- Returns : credits * tuition rate (NULL credits count as 0)
    -- Rules   : R10
    -- -------------------------------------------
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- -------------------------------------------
    -- FUNCTION: tuition_for_student
    -- Purpose : tuition over a student's Active enrollments
    -- Params  : p_student_id IN NUMBER
    -- Returns : tuition in RWF (0 if no Active enrollments)
    -- Rules   : R10
    -- -------------------------------------------
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        -- total credits of the student's Active enrollments
        SELECT SUM(c.credits)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses     c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_status_active;

        -- reuse the rate function (no repeated formula)
        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- -------------------------------------------
    -- PROCEDURE: student_transcript
    -- Purpose : prints one line per course, then GPA, credits, tuition
    -- Params  : p_student_id IN NUMBER
    -- Rules   : R6 (grade), R10 (tuition); uses a cursor FOR loop
    -- -------------------------------------------
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa     students.gpa%TYPE;
        v_credits NUMBER := 0;   -- Active credits, added up in the loop
        v_score   VARCHAR2(12);
    BEGIN
        -- stop early for an unknown student
        BEGIN
            SELECT gpa INTO v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Unknown student: ' || p_student_id);
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('TRANSCRIPT - '
            || reg_util_pkg.student_name(p_student_id)
            || ' (' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 30)
            || RPAD('Cr', 4) || RPAD('Score', 12) || 'Grade');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));

        -- cursor FOR loop: opens, fetches and closes by itself
        FOR r IN (SELECT c.course_code, c.course_name, c.credits,
                         e.score, e.status
                  FROM   enrollments e
                  JOIN   courses     c ON c.course_id = e.course_id
                  WHERE  e.student_id = p_student_id
                  ORDER  BY c.course_code)
        LOOP
            -- show 'Not graded' instead of an empty score
            IF r.score IS NULL THEN
                v_score := 'Not graded';
            ELSE
                v_score := TO_CHAR(r.score);
            END IF;

            DBMS_OUTPUT.PUT_LINE(RPAD(r.course_code, 9)
                || RPAD(r.course_name, 30)
                || RPAD(r.credits, 4)
                || RPAD(v_score, 12)
                || NVL(reg_util_pkg.letter_grade(r.score), '-'));

            -- only Active enrollments count toward credits (R10)
            IF r.status = reg_constants_pkg.c_status_active THEN
                v_credits := v_credits + r.credits;
            END IF;
        END LOOP;

        DBMS_OUTPUT.PUT_LINE(RPAD('-', 60, '-'));
        DBMS_OUTPUT.PUT_LINE('GPA           : ' || TO_CHAR(v_gpa, 'FM0.00'));
        DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition       : '
            || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
    END student_transcript;

    -- -------------------------------------------
    -- PROCEDURE: course_report
    -- Purpose : per course: seats left and grade distribution
    -- Params  : p_department IN VARCHAR2 (NULL = all departments)
    -- Rules   : R3 (seats), R6 (grades); explicit outer cursor and
    --           an inner cursor with a parameter
    -- -------------------------------------------
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS

        -- outer cursor: the courses to report on
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department
            FROM   courses
            WHERE  p_department IS NULL
            OR     department = p_department
            ORDER  BY department, course_code;

        -- inner cursor: the enrollments of ONE course (the parameter)
        CURSOR c_enr(cp_course_id NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = cp_course_id;

        r_course  c_courses%ROWTYPE;

        -- counters for one course
        v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
        v_ungraded NUMBER;
        -- report totals
        v_courses  NUMBER := 0;
        v_t_a NUMBER := 0; v_t_b NUMBER := 0; v_t_c NUMBER := 0;
        v_t_d NUMBER := 0; v_t_f NUMBER := 0; v_t_ungraded NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('COURSE REPORT - '
            || NVL(p_department, 'All departments'));
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 30)
            || RPAD('Seats', 7) || 'A  B  C  D  F  Ungraded');
        DBMS_OUTPUT.PUT_LINE(RPAD('-', 72, '-'));

        OPEN c_courses;
        LOOP
            FETCH c_courses INTO r_course;
            EXIT WHEN c_courses%NOTFOUND;

            v_courses := v_courses + 1;
            v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;
            v_ungraded := 0;

            -- inner loop: count each grade with letter_grade + CASE
            FOR r_enr IN c_enr(r_course.course_id) LOOP
                CASE reg_util_pkg.letter_grade(r_enr.score)
                    WHEN 'A' THEN v_a := v_a + 1;
                    WHEN 'B' THEN v_b := v_b + 1;
                    WHEN 'C' THEN v_c := v_c + 1;
                    WHEN 'D' THEN v_d := v_d + 1;
                    WHEN 'F' THEN v_f := v_f + 1;
                    ELSE v_ungraded := v_ungraded + 1;  -- NULL score
                END CASE;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(RPAD(r_course.course_code, 9)
                || RPAD(r_course.course_name, 30)
                || RPAD(reg_util_pkg.seats_left(r_course.course_id), 7)
                || RPAD(v_a, 3) || RPAD(v_b, 3) || RPAD(v_c, 3)
                || RPAD(v_d, 3) || RPAD(v_f, 3) || v_ungraded);

            -- add this course to the totals
            v_t_a := v_t_a + v_a;  v_t_b := v_t_b + v_b;
            v_t_c := v_t_c + v_c;  v_t_d := v_t_d + v_d;
            v_t_f := v_t_f + v_f;  v_t_ungraded := v_t_ungraded + v_ungraded;
        END LOOP;
        CLOSE c_courses;

        IF v_courses = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found.');
        ELSE
            DBMS_OUTPUT.PUT_LINE(RPAD('-', 72, '-'));
            DBMS_OUTPUT.PUT_LINE(RPAD('TOTAL (' || v_courses || ' courses)', 46)
                || RPAD(v_t_a, 3) || RPAD(v_t_b, 3) || RPAD(v_t_c, 3)
                || RPAD(v_t_d, 3) || RPAD(v_t_f, 3) || v_t_ungraded);
        END IF;
    END course_report;

END report_pkg;
/

COLUMN object_name FORMAT A20
COLUMN object_type FORMAT A15
SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name = 'REPORT_PKG';

-- Test 1 (4.1): tuition_for_student next to the Phase 0 baseline

COLUMN full_name   FORMAT A16
COLUMN pkg_tuition FORMAT A15
SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)  AS full_name,
       reg_util_pkg.format_rwf(
           report_pkg.tuition_for_student(s.student_id)) AS pkg_tuition,
       b.tuition                                AS baseline,
       CASE WHEN report_pkg.tuition_for_student(s.student_id) = b.tuition
            THEN 'YES' ELSE 'NO' END            AS match
FROM   students s
JOIN  (SELECT s2.student_id,
              NVL(SUM(c.credits), 0) * 150000 AS tuition
       FROM   students s2
       LEFT JOIN enrollments e ON e.student_id = s2.student_id
                              AND e.status     = 'Active'
       LEFT JOIN courses     c ON c.course_id  = e.course_id
       GROUP  BY s2.student_id) b ON b.student_id = s.student_id
WHERE  s.student_id BETWEEN 1001 AND 1010
ORDER  BY s.student_id;

-- Test 2 (4.2): transcript

BEGIN
    report_pkg.student_transcript(1001);
END;
/

-- -------------------------------------------
-- Test 3 (4.3): course report, compare CS with Phase 0 query 0.2b
-- -------------------------------------------
BEGIN
    report_pkg.course_report('Computer Science');      -- positional
    DBMS_OUTPUT.PUT_LINE(' ');
    report_pkg.course_report(p_department => 'English'); -- named
    DBMS_OUTPUT.PUT_LINE(' ');
    report_pkg.course_report;                            -- default (all)
END;
/