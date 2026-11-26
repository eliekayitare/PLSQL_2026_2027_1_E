-- ===========================================
-- PACKAGE : report_pkg
-- Purpose : tuition, student transcript and course report
-- Public  : tuition_for_student, tuition_for_credits, student_transcript, course_report
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg AS
FUNCTION  tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER;
FUNCTION  tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER;
PROCEDURE student_transcript  (p_student_id IN NUMBER);
PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL);
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS

-- tuition_for_credits | Params: p_credits IN | Returns: credits * rate | Rules: R10
FUNCTION tuition_for_credits (p_credits IN NUMBER) RETURN NUMBER IS
BEGIN
RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
END tuition_for_credits;

-- tuition_for_student | Params: p_student_id IN | Returns: tuition over Active enrollments | Rules: R10
FUNCTION tuition_for_student (p_student_id IN NUMBER) RETURN NUMBER IS
v_credits NUMBER;
BEGIN
SELECT NVL(SUM(c.credits), 0) INTO v_credits
FROM  enrollments e
JOIN  courses c ON c.course_id = e.course_id
WHERE e.student_id = p_student_id
AND  e.status = reg_constants_pkg.c_enrollment_active;
RETURN tuition_for_credits(v_credits);   -- reuse, as the task requires
END tuition_for_student;

-- student_transcript | Params: p_student_id IN | Prints one line per course, then GPA, credits, tuition
PROCEDURE student_transcript (p_student_id IN NUMBER) IS
v_gpa students.gpa%TYPE;
v_credits NUMBER := 0;
BEGIN
DBMS_OUTPUT.PUT_LINE('===== Transcript: ' || reg_util_pkg.student_name(p_student_id) || ' =====');

FOR r IN (SELECT c.course_code, c.course_name, c.credits, e.score, e.grade, e.status
FROM  enrollments e
JOIN  courses c ON c.course_id = e.course_id
WHERE  e.student_id = p_student_id
ORDER  BY c.course_code)
LOOP
DBMS_OUTPUT.PUT_LINE(r.course_code || ' | ' || r.course_name || ' | Credits: ' || r.credits
|| ' | Score: ' || NVL(TO_CHAR(r.score), 'Not graded')
|| ' | Grade: ' || NVL(r.grade, '-'));
IF r.status = reg_constants_pkg.c_enrollment_active THEN
v_credits := v_credits + r.credits;
END IF;
END LOOP;

BEGIN
SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
EXCEPTION
WHEN NO_DATA_FOUND THEN v_gpa := NULL;
END;

DBMS_OUTPUT.PUT_LINE('GPA: ' || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'n/a')
|| ' | Total credits (Active): ' || v_credits
|| ' | Tuition: ' || reg_util_pkg.format_rwf(tuition_for_student(p_student_id)));
END student_transcript;

-- course_report | Params: p_department IN DEFAULT NULL (all departments)
PROCEDURE course_report (p_department IN VARCHAR2 DEFAULT NULL) IS
-- outer explicit cursor: the courses of the department
CURSOR c_courses IS
SELECT course_id, course_code, course_name, instructor
FROM  courses
WHERE  p_department IS NULL OR department = p_department
ORDER  BY course_code;

-- inner cursor with a parameter: the enrollments of one course
CURSOR c_enroll (p_course_id courses.course_id%TYPE) IS
SELECT score FROM enrollments WHERE course_id = p_course_id;

v_course c_courses%ROWTYPE;
v_enr  c_enroll%ROWTYPE;
v_graded NUMBER;  v_ungraded NUMBER;  v_sum NUMBER;
v_a NUMBER; v_b NUMBER; v_c NUMBER; v_d NUMBER; v_f NUMBER;
v_t_courses NUMBER := 0;  v_t_graded NUMBER := 0;  v_t_sum NUMBER := 0;
BEGIN
DBMS_OUTPUT.PUT_LINE('===== Course Report: ' || NVL(p_department, 'All departments') || ' =====');
OPEN c_courses;
LOOP
FETCH c_courses INTO v_course;
EXIT WHEN c_courses%NOTFOUND;

v_graded := 0; v_ungraded := 0; v_sum := 0;
v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

OPEN c_enroll(v_course.course_id);
LOOP
FETCH c_enroll INTO v_enr;
EXIT WHEN c_enroll%NOTFOUND;
IF v_enr.score IS NULL THEn 
v_ungraded := v_ungraded + 1;
ELSE
v_graded := v_graded + 1;
v_sum := v_sum + v_enr.score;
CASE reg_util_pkg.letter_grade(v_enr.score)
WHEN 'A' THEN v_a := v_a + 1;
WHEN 'B' THEN v_b := v_b + 1;
WHEN 'C' THEN v_c := v_c + 1;
WHEN 'D' THEN v_d := v_d + 1;
ELSE v_f := v_f + 1;
END CASE;
END IF;
END LOOP;
CLOSE c_enroll;

DBMS_OUTPUT.PUT_LINE(v_course.course_code || ' - ' || v_course.course_name
|| ' | Instructor: ' || v_course.instructor);
DBMS_OUTPUT.PUT_LINE('  Seats left: ' || reg_util_pkg.seats_left(v_course.course_id)
|| ' | Graded: ' || v_graded || ' | Ungraded: ' || v_ungraded
|| ' | Average: ' || CASE WHEN v_graded = 0 THEN 'n/a'
ELSE TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00') END);
DBMS_OUTPUT.PUT_LINE('  Grades: A=' || v_a || ' B=' || v_b || ' C=' || v_c || ' D=' || v_d || ' F=' || v_f);

v_t_courses := v_t_courses + 1;
v_t_graded  := v_t_graded + v_graded;
v_t_sum := v_t_sum + v_sum;
END LOOP;
CLOSE c_courses;

DBMS_OUTPUT.PUT_LINE('TOTAL: ' || v_t_courses || ' courses | ' || v_t_graded || ' graded | Average: '
|| CASE WHEN v_t_graded = 0 THEN 'n/a'
ELSE TO_CHAR(ROUND(v_t_sum / v_t_graded, 2), 'FM990.00') END);
    END course_report;

END report_pkg;
/

-- ===========================================
-- PHASE 4 TESTS
-- ===========================================
SET SERVEROUTPUT ON;

-- 4.1: tuition_for_student inside a SELECT for students 1001 to 1010 (compare with the Phase 0 baseline)
SELECT student_id,
reg_util_pkg.student_name(student_id)        AS student_name,
report_pkg.tuition_for_student(student_id)   AS tuition_rwf
FROM   students
WHERE  student_id BETWEEN 1001 AND 1010
ORDER  BY student_id;

-- 4.2: transcript of two students
BEGIN
report_pkg.student_transcript(1001);
report_pkg.student_transcript(1010);
END;
/

-- 4.3: course report: positional, named, and no argument
BEGIN
report_pkg.course_report('Computer Science');
report_pkg.course_report(p_department => 'English');
report_pkg.course_report;
END;
/