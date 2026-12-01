-- PACKAGE : report_pkg
-- Purpose : tuition calculation and printed reports of the Registrar Module
-- Public  : tuition_for_credits, tuition_for_student,
--           student_transcript, course_report
-- Depends : reg_constants_pkg, reg_util_pkg
-- Author  : Samuella | ID: 28288
SET SERVEROUTPUT ON;

CREATE OR REPLACE PACKAGE report_pkg AS

    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;

    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;

    PROCEDURE student_transcript(p_student_id IN NUMBER);

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);

END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    -- tuition_for_credits
    -- Purpose : credits multiplied by the tuition rate
    -- Params  : p_credits - number of credits (NULL is treated as 0)
    -- Rules   : R10 (rate comes from reg_constants_pkg)
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- tuition_for_student
    -- Purpose : tuition of one student
    -- Params  : p_student_id - the student ID
    -- Returns : RWF amount; 0 for a student without Active enrollments
    -- Rules   : R10 (only Active enrollments count)
    -- Note    : the money calculation is done by tuition_for_credits
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0)
        INTO   v_credits
        FROM   enrollments e
        JOIN   courses c ON c.course_id = e.course_id
        WHERE  e.student_id = p_student_id
        AND    e.status     = reg_constants_pkg.c_enrollment_active;

        RETURN tuition_for_credits(v_credits);
    END tuition_for_student;

    -- student_transcript
    -- Purpose : print the enrollments of a student, then the totals
    -- Params  : p_student_id - the student ID
    -- Method  : cursor FOR loop over the student's enrollments
    -- Rules   : R6 (letter grade is calculated from the score),
    --           R10 (credits and tuition count Active enrollments only)
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_gpa     students.gpa%TYPE;
        v_credits NUMBER := 0;
        v_lines   NUMBER := 0;
    BEGIN
        BEGIN
            SELECT gpa
            INTO   v_gpa
            FROM   students
            WHERE  student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                DBMS_OUTPUT.PUT_LINE('Student not found: ' || p_student_id);
                RETURN;
        END;

        DBMS_OUTPUT.PUT_LINE('===== Transcript: ' || reg_util_pkg.student_name(p_student_id)
                             || ' (ID ' || p_student_id || ') =====');
        DBMS_OUTPUT.PUT_LINE(RPAD('Code', 9) || RPAD('Course', 32)
                             || LPAD('Cr', 3) || LPAD('Score', 12) || '  Grade');

        FOR rec IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.status
                    FROM   enrollments e
                    JOIN   courses c ON c.course_id = e.course_id
                    WHERE  e.student_id = p_student_id
                    ORDER  BY c.course_code)
        LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(rec.course_code, 9)
                || RPAD(rec.course_name, 32)
                || LPAD(rec.credits, 3)
                || LPAD(NVL(TO_CHAR(rec.score, 'FM990.0'), 'Not graded'), 12)
                || '  ' || NVL(reg_util_pkg.letter_grade(rec.score), '-'));

            v_lines := v_lines + 1;

            IF rec.status = reg_constants_pkg.c_enrollment_active THEN
                v_credits := v_credits + rec.credits;
            END IF;
        END LOOP;

        IF v_lines = 0 THEN
            DBMS_OUTPUT.PUT_LINE('(no enrollments)');
        END IF;

        DBMS_OUTPUT.PUT_LINE('GPA           : ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a'));
        DBMS_OUTPUT.PUT_LINE('Total credits : ' || v_credits);
        DBMS_OUTPUT.PUT_LINE('Tuition       : '
                             || reg_util_pkg.format_rwf(tuition_for_credits(v_credits)));
    END student_transcript;

    -- course_report
    -- Purpose : per course: seats left and grade distribution
    -- Params  : p_department - department name; NULL means all departments
    -- Method  : explicit OUTER cursor (OPEN/FETCH/CLOSE) over the courses and
    --           an INNER cursor with a parameter over each course's enrollments
    -- Rules   : R3 (seats left), R6 (grades calculated with letter_grade)
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, department
            FROM   courses
            WHERE  p_department IS NULL
            OR     department = p_department
            ORDER  BY department, course_code;

        CURSOR c_enr(p_course_id NUMBER) IS
            SELECT score
            FROM   enrollments
            WHERE  course_id = p_course_id;

        v_course   c_courses%ROWTYPE;
        v_last_dep courses.department%TYPE := '#';
        v_a        NUMBER;
        v_b        NUMBER;
        v_c        NUMBER;
        v_d        NUMBER;
        v_f        NUMBER;
        v_ungraded NUMBER;
        v_courses  NUMBER := 0;
    BEGIN
        OPEN c_courses;
        LOOP
            FETCH c_courses INTO v_course;
            EXIT WHEN c_courses%NOTFOUND;

            IF NVL(v_course.department, '?') <> NVL(v_last_dep, '?') THEN
                DBMS_OUTPUT.PUT_LINE('===== Department: ' || NVL(v_course.department, 'n/a') || ' =====');
                v_last_dep := v_course.department;
            END IF;

            v_a := 0;  v_b := 0;  v_c := 0;  v_d := 0;  v_f := 0;  v_ungraded := 0;

            FOR e IN c_enr(v_course.course_id) LOOP
                IF e.score IS NULL THEN
                    v_ungraded := v_ungraded + 1;
                ELSE
                    CASE reg_util_pkg.letter_grade(e.score)
                        WHEN 'A' THEN v_a := v_a + 1;
                        WHEN 'B' THEN v_b := v_b + 1;
                        WHEN 'C' THEN v_c := v_c + 1;
                        WHEN 'D' THEN v_d := v_d + 1;
                        ELSE          v_f := v_f + 1;
                    END CASE;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(RPAD(v_course.course_code, 9)
                || RPAD(v_course.course_name, 30)
                || ' Seats left: ' || LPAD(NVL(TO_CHAR(reg_util_pkg.seats_left(v_course.course_id)), 'n/a'), 3)
                || ' | A:' || v_a || ' B:' || v_b || ' C:' || v_c
                || ' D:' || v_d || ' F:' || v_f
                || ' | Ungraded:' || v_ungraded);

            v_courses := v_courses + 1;
        END LOOP;
        CLOSE c_courses;

        IF v_courses = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No courses found.');
        END IF;
    END course_report;

END report_pkg;
/

SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REPORT_PKG'
ORDER BY object_type;

SELECT s.student_id,
       reg_util_pkg.student_name(s.student_id)       AS full_name,
       report_pkg.tuition_for_student(s.student_id)  AS tuition_package,
       (SELECT NVL(SUM(c.credits), 0) * 150000
        FROM   enrollments e
        JOIN   courses c ON c.course_id = e.course_id
        WHERE  e.student_id = s.student_id
        AND    e.status = 'Active')                  AS tuition_baseline,
       CASE
           WHEN report_pkg.tuition_for_student(s.student_id) =
                (SELECT NVL(SUM(c.credits), 0) * 150000
                 FROM   enrollments e
                 JOIN   courses c ON c.course_id = e.course_id
                 WHERE  e.student_id = s.student_id
                 AND    e.status = 'Active')
           THEN 'MATCH' ELSE 'DIFFERENT'
       END                                           AS comparison
FROM students s
WHERE s.student_id BETWEEN 1001 AND 1010
ORDER BY s.student_id;

BEGIN
    report_pkg.student_transcript(1001);
END;
/

BEGIN
    report_pkg.course_report('Computer Science');
END;
/
