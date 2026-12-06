-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
SET SERVEROUTPUT ON;
DECLARE
v_course_name  VARCHAR2(100);
v_credits  NUMBER(1);
v_sem_start DATE := DATE '2024-09-01';
v_heavy_course  BOOLEAN;
v_heavy_text    VARCHAR2(5);
BEGIN
SELECT course_name, credits
INTO v_course_name, v_credits
FROM courses
course_id = 101;

 v_heavy_course := (v_credits >= 3);
 IF v_heavy_course THEN
  v_heavy_text := 'TRUE';
    ELSE
v_heavy_text := 'FALSE';
END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_sem_start, 'DD-MON-YY'));
    DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy_text);
END;
/

-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
v_course_name courses.course_name%TYPE;
v_instructor  courses.instructor%TYPE;
v_credits   courses.credits%TYPE;
v_max_students  courses.max_students%TYPE;
BEGIN
SELECT course_name, instructor, credits, max_students
INTO v_course_name, v_instructor, v_credits, v_max_students
FROM courses
WHERE course_id = 110;

DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

IF v_max_students <= 25 THEN
DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/

-- ===========================================
-- TASK B3: %ROWTYPE and Date Calculation
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
    v_emp  employees%ROWTYPE;
    v_hire_year NUMBER;
    v_years_worked  NUMBER;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 22;

    v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
END;
/