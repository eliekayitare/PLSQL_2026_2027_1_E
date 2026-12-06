-- ===========================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
v_course_id    courses.course_id%TYPE := 101;
v_course_name    courses.course_name%TYPE;
v_credits    courses.credits%TYPE;
v_total_credits  NUMBER := 0;
v_total_tuition  NUMBER := 0;
c_rate CONSTANT NUMBER := 150000;
BEGIN
LOOP
BEGIN
SELECT course_name, credits INTO v_course_name, v_credits
FROM courses WHERE course_id = v_course_id;

    v_total_credits := v_total_credits + v_credits;
    v_total_tuition := v_total_tuition + (v_credits * c_rate);
    DBMS_OUTPUT.PUT_LINE('Added: ' || v_course_name || ' (' || v_credits || ') | Total: '
    || v_total_credits || ' credits | RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));
        EXCEPTION
        WHEN NO_DATA_FOUND THEN NULL;
        END;

    v_course_id := v_course_id + 1;
    EXIT WHEN v_total_credits >= 15;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Final Total Credits: ' || v_total_credits);
    DBMS_OUTPUT.PUT_LINE('Final Total Tuition: RWF ' || TO_CHAR(v_total_tuition, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Cost per Credit: RWF ' || TO_CHAR(ROUND(v_total_tuition / v_total_credits, 2), '999,999.99'));
END;
/

-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
CURSOR c_emp IS SELECT * FROM employees WHERE department = 'Computer Science';
v_emp  c_emp%ROWTYPE;
v_total_employees  NUMBER := 0;
v_total_salary   NUMBER := 0;
v_high_earners  NUMBER := 0;
v_low_earners  NUMBER := 0;
v_highest_salary   NUMBER := 0;
v_highest_name  VARCHAR2(100);
BEGIN
OPEN c_emp;
FETCH c_emp INTO v_emp;

 WHILE c_emp%FOUND LOOP
v_total_employees := v_total_employees + 1;
v_total_salary := v_total_salary + v_emp.salary;

IF v_emp.salary > 75000 THEN v_high_earners := v_high_earners + 1; END IF;
IF v_emp.salary < 65000 THEN v_low_earners := v_low_earners + 1; END IF;

IF v_emp.salary > v_highest_salary THEN
 v_highest_salary := v_emp.salary;
    v_highest_name := v_emp.first_name || ' ' || v_emp.last_name;
        END IF;

    FETCH c_emp INTO v_emp;
    END LOOP;
    CLOSE c_emp;

    DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(ROUND(v_total_salary / v_total_employees, 2), '999,999.99'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_high_earners);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_low_earners);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_name || ' - RWF ' || TO_CHAR(v_highest_salary, '999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');
END;
/

-- ===========================================
-- TASK E3: FOR Loop - Academic Performance Table
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
    v_fname  students.first_name%TYPE;
    v_lname  students.last_name%TYPE;
    v_gpa    students.gpa%TYPE;
    v_enrolls  NUMBER;
    v_perf   VARCHAR2(30);
    v_load     VARCHAR2(20);
    v_printed  NUMBER := 0;
    v_summa NUMBER := 0; v_magna NUMBER := 0; v_cum NUMBER := 0;
    v_satis NUMBER := 0; v_probation NUMBER := 0;
BEGIN
    FOR v_id IN 1001..1010 LOOP
    BEGIN
    SELECT first_name, last_name, gpa INTO v_fname, v_lname, v_gpa
    FROM students WHERE student_id = v_id;

    SELECT COUNT(*) INTO v_enrolls FROM enrollments WHERE student_id = v_id;

    CASE
    WHEN v_gpa >= 3.9 THEN v_perf := 'Summa Cum Laude'; v_summa := v_summa + 1;
    WHEN v_gpa >= 3.7 THEN v_perf := 'Magna Cum Laude'; v_magna := v_magna + 1;
    WHEN v_gpa >= 3.5 THEN v_perf := 'Cum Laude'; v_cum := v_cum + 1;
    WHEN v_gpa >= 3.0 THEN v_perf := 'Satisfactory'; v_satis := v_satis + 1;
    ELSE v_perf := 'Probation'; v_probation := v_probation + 1;
    END CASE;

    CASE
    WHEN v_enrolls <= 1 THEN v_load := 'Under-enrolled';
    WHEN v_enrolls <= 3 THEN v_load := 'Normal Load';
    ELSE v_load := 'Full Load';
    END CASE;

DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' || v_fname || ' ' || v_lname
|| ' | GPA:' || v_gpa || ' | ' || v_perf || ' | ' || v_load);
v_printed := v_printed + 1;
        EXCEPTION
        WHEN NO_DATA_FOUND THEN NULL;
        END;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('Students printed: ' || v_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa || ' | Magna Cum Laude: ' || v_magna
        || ' | Cum Laude: ' || v_cum || ' | Satisfactory: ' || v_satis || ' | Probation: ' || v_probation);
END;
/