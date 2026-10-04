-- ===========================================
-- TASK B1: Variables and DBMS_OUTPUT
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_course_name   VARCHAR2(100) := 'Database Management Systems';
    v_credits       NUMBER(1)     := 4;
    v_sem_start     DATE          := DATE '2024-09-01';
    v_heavy_course  BOOLEAN;
    v_heavy_text    VARCHAR2(5);
BEGIN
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
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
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
-- TASK B3: %ROWTYPE
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_employee   employees%ROWTYPE;
    v_hire_year  NUMBER;
    v_years_worked NUMBER;
BEGIN
    SELECT * INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_hire_year := EXTRACT(YEAR FROM v_employee.hire_date);
    v_years_worked := TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE('Name: ' || v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_employee.department);
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_employee.salary);
    DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
    DBMS_OUTPUT.PUT_LINE('Years Worked: ' || v_years_worked);
END;
/

-- ===========================================
-- TASK C1: Employee Commission Checker
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================

DECLARE
    v_employee        employees%ROWTYPE;
    v_message         VARCHAR2(100);
    v_total_earnings  NUMBER;
BEGIN
    SELECT * INTO v_employee
    FROM employees
    WHERE employee_id = 1;

    IF v_employee.commission_pct IS NOT NULL AND v_employee.salary > 80000 THEN
        v_message := 'High-value manager with commission';
    ELSIF v_employee.commission_pct IS NOT NULL AND v_employee.salary <= 80000 THEN
        v_message := 'Manager with commission, standard tier';
    ELSIF v_employee.commission_pct IS NULL AND v_employee.salary > 90000 THEN
        v_message := 'Senior employee, consider adding a commission incentive';
    ELSE
        v_message := 'Standard employee profile';
    END IF;

    v_total_earnings := v_employee.salary + (v_employee.salary * NVL(v_employee.commission_pct, 0));

    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_employee.first_name || ' ' || v_employee.last_name);
    DBMS_OUTPUT.PUT_LINE('Message: ' || v_message);
    DBMS_OUTPUT.PUT_LINE('Total Potential Earnings: ' || v_total_earnings);
END;
/

-- ===========================================
-- TASK C2: Course Availability Check
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_course_name    courses.course_name%TYPE;
    v_max_students   courses.max_students%TYPE;
    v_enrolled       NUMBER;
    v_status         VARCHAR2(50);
BEGIN
    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*) INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

    IF v_enrolled < v_max_students * 0.5 THEN
        v_status := 'Open, plenty of seats available';
    ELSIF v_enrolled >= v_max_students * 0.5 AND v_enrolled <= v_max_students * 0.8 THEN
        v_status := 'Filling up, limited seats';
    ELSIF v_enrolled > v_max_students * 0.8 AND v_enrolled < v_max_students THEN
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
-- Student: Buregeya Teta Samuella | ID: 28288
-- ===========================================
DECLARE
    v_student        students%ROWTYPE;
    v_age            NUMBER;
    v_enroll_year    NUMBER;
BEGIN
    SELECT * INTO v_student
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(MONTHS_BETWEEN(SYSDATE, v_student.date_of_birth) / 12);
    v_enroll_year := EXTRACT(YEAR FROM v_student.enrollment_date);

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_student.first_name || ' ' || v_student.last_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE('Minor student, parental consent required');
    ELSIF v_age >= 18 AND v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Traditional student age');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Mature student, eligible for the evening program');
    END IF;

    IF v_enroll_year = 2023 THEN
        DBMS_OUTPUT.PUT_LINE('First-year cohort (2023)');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Joined in ' || v_enroll_year);
    END IF;
END;
/
