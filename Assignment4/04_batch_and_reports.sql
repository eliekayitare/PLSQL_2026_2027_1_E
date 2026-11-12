SET SERVEROUTPUT ON;

-- ===========================================
-- PROCEDURE: pr_recalculate_all_gpas
-- Purpose : recalculates the GPA of every Active student who has enough graded courses
-- Params  : p_min_graded IN  NUMBER DEFAULT 1
--           p_changed    OUT NUMBER   (GPAs that changed)
--           p_unchanged  OUT NUMBER   (GPAs that stayed the same)
-- Rules   : R7, R8 (through pr_recalculate_gpa), R9
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
p_min_graded IN  NUMBER DEFAULT 1,
p_changed    OUT NUMBER,
p_unchanged  OUT NUMBER
)
IS
v_old students.gpa%TYPE;
v_new students.gpa%TYPE;
BEGIN
    p_changed   := 0;
    p_unchanged := 0;
 FOR r IN (SELECT s.student_id,(SELECT COUNT(*) FROM   enrollments e
 WHERE  e.student_id = s.student_id
AND  e.score IS NOT NULL) AS graded_courses
 FROM   students s
WHERE  s.status = 'Active')
LOOP
IF r.graded_courses >= p_min_graded THEN
pr_recalculate_gpa(r.student_id, v_old, v_new);

iF NVL(v_old, -1) <> NVL(v_new, -1) THEN
p_changed := p_changed + 1;
ELSE
p_unchanged := p_unchanged + 1;
END IF;
END IF;
END LOOP;
END pr_recalculate_all_gpas;
/


DECLARE
v_changed   NUMBER;
v_unchanged NUMBER;
BEGIN
pr_recalculate_all_gpas(p_changed => v_changed, p_unchanged => v_unchanged);
 DBMS_OUTPUT.PUT_LINE('Default (min 1 graded): changed=' || v_changed || ', unchanged=' || v_unchanged);
END;
/
ROLLBACK;


DECLARE
v_changed   NUMBER;
v_unchanged NUMBER;
BEGIN
pr_recalculate_all_gpas(p_min_graded => 3, p_changed => v_changed, p_unchanged => v_unchanged);
DBMS_OUTPUT.PUT_LINE('Min 3 graded: changed=' || v_changed || ', unchanged=' || v_unchanged);
END;
/
ROLLBACK;

-- ===========================================
-- PROCEDURE: pr_course_report
-- Purpose : prints a course report with grade distribution and a department total
-- Params  : p_department IN courses.department%TYPE DEFAULT NULL (NULL = all departments)
-- Rules   : R3 (through fn_seats_left), R6 (through fn_letter_grade)
-- Author  : Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN courses.department%TYPE DEFAULT NULL
)
IS

CURSOR c_courses IS
SELECT course_id, course_code, course_name, instructor
FROM  courses
WHERE  p_department IS NULL OR department = p_department
ORDER  BY course_code;
CURSOR c_enroll (p_course_id courses.course_id%TYPE) IS
SELECT score
FROM   enrollments
WHERE  course_id = p_course_id;

 v_course c_courses%ROWTYPE;
v_enr c_enroll%ROWTYPE;
v_graded NUMBER;
v_sum    NUMBER;
v_a NUMBER;  v_b NUMBER;  v_c NUMBER;  v_d NUMBER;  v_f NUMBER;
v_dept_courses NUMBER := 0;
v_dept_graded  NUMBER := 0;
v_dept_sum     NUMBER := 0;
BEGIN
DBMS_OUTPUT.PUT_LINE('===== Course Report: ' || NVL(p_department, 'All departments') || ' =====');
OPEN c_courses;
LOOP
FETCH c_courses INTO v_course;
EXIT WHEN c_courses%NOTFOUND;
v_graded := 0; v_sum := 0;
v_a := 0; v_b := 0; v_c := 0; v_d := 0; v_f := 0;

OPEN c_enroll(v_course.course_id);
LOOP
FETCH c_enroll INTO v_enr;
EXIT WHEN c_enroll%NOTFOUND;

IF v_enr.score IS NOT NULL THEN
v_graded := v_graded + 1;
v_sum    := v_sum + v_enr.score;
            
CASE fn_letter_grade(v_enr.score)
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
DBMS_OUTPUT.PUT_LINE('  Seats left: ' || fn_seats_left(v_course.course_id)
|| ' | Graded: ' || v_graded
|| ' | Average: ' || CASE WHEN v_graded = 0 THEN 'n/a'
ELSE TO_CHAR(ROUND(v_sum / v_graded, 2), 'FM990.00') END);
DBMS_OUTPUT.PUT_LINE('  Grades: A=' || v_a || ' B=' || v_b || ' C=' || v_c
|| ' D=' || v_d || ' F=' || v_f);

v_dept_courses := v_dept_courses + 1;
v_dept_graded  := v_dept_graded + v_graded;
v_dept_sum     := v_dept_sum + v_sum;
END LOOP;
CLOSE c_courses;

DBMS_OUTPUT.PUT_LINE('TOTAL: ' || v_dept_courses || ' courses | ' || v_dept_graded
|| ' graded | Average: '|| CASE WHEN v_dept_graded = 0 THEN 'n/a'
ELSE TO_CHAR(ROUND(v_dept_sum / v_dept_graded, 2), 'FM990.00') END);
END pr_course_report;
/

BEGIN
    pr_course_report('Computer Science');          
    pr_course_report(p_department => 'English');   
    pr_course_report;                              
END;
/