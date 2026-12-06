-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
    v_emp   employees%ROWTYPE;
    v_total_earnings  NUMBER;
BEGIN
    SELECT * INTO v_emp FROM employees WHERE employee_id = 1;

IF v_emp.commission_pct IS NOT NULL AND v_emp.salary > 80000 THEN
DBMS_OUTPUT.PUT_LINE('High-value manager with commission');
ELSIF v_emp.commission_pct IS NOT NULL AND v_emp.salary <= 80000 THEN
DBMS_OUTPUT.PUT_LINE('Manager with commission, standard tier');
ELSIF v_emp.commission_pct IS NULL AND v_emp.salary > 90000 THEN
DBMS_OUTPUT.PUT_LINE('Senior employee, consider adding a commission incentive');
ELSE
DBMS_OUTPUT.PUT_LINE('Standard employee profile');
END IF;

v_total_earnings := v_emp.salary + (v_emp.salary * NVL(v_emp.commission_pct, 0));
DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total_earnings);
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students  courses.max_students%TYPE;
    v_enrolled  NUMBER;
    v_status  VARCHAR2(50);
BEGIN
    SELECT course_name, max_students INTO v_course_name, v_max_students
    FROM courses WHERE course_id = 103;

    SELECT COUNT(*) INTO v_enrolled FROM enrollments WHERE course_id = 103;

    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled < v_max_students THEN
        v_status := 'Almost full, enroll soon';
    ELSE
        v_status := 'FULL, enrollment closed';
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Max Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Status: ' || v_status);
END;
/

-- ===========================================
-- TASK C3: Student Age Check
-- Student: Niyonkuru Aime Theotime | ID: 20251SEN078
-- ===========================================
DECLARE
    v_student  students%ROWTYPE;
    v_age NUMBER;
BEGIN
SELECT * INTO v_student FROM students WHERE student_id = 1020;

v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);

IF v_age < 18 THEN
DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
ELSIF v_age <= 25 THEN
DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

IF EXTRACT(YEAR FROM v_student.enrollment_date) = 2023 THEN
DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
dBMS_OUTPUT.PUT_LINE('Joined in ' || EXTRACT(YEAR FROM v_student.enrollment_date));
    END IF;
END;
/