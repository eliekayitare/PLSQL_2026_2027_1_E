-----Section A: SQL Recap
---- question 1: Using LEFT JOIN to join table Department and Employees

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.location
ORDER BY
    total_salary_bill DESC;
    
    
    
----- question 2 by using GROUP BY AND HAVING ----

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY
    amount_over_budget DESC;
    
    
----Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT

/*block that declares and initializes the variables, then
prints all four values in a formatted way */

SET SERVEROUTPUT ON
DECLARE
    v_course_name VARCHAR2(100) := 'Database Management Systems';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN

    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Semester Start: ' ||
                         TO_CHAR(v_semester_start, 'DD-MON-YY'));

    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/

/* B2 Using SELECT INTO and variables declared with %TYPE, fetch the course name,
instructor, credits and max_students of course_id 110 (Machine Learning) and print them. If the
course has 25 or fewer seats (max_students), also print 'Limited seats available!'.*/

SET SERVEROUTPUT ON 
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN

    SELECT course_name,
           instructor,
           credits,
           max_students
    INTO v_course_name,
         v_instructor,
         v_credits,
         v_max_students
    FROM courses
    WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Maximum Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;

END;
/


/* Declare a variable of type employees%ROWTYPE and fetch the full row for
employee_id 22 (Amy, Full Professor) into it. Print her full name, department, salary and hire year
(use EXTRACT(YEAR FROM hire_date)). Then calculate and print how many complete years
she has worked at the university */

SET SERVEROUPUT ON 
DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;
BEGIN

    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years_worked :=
        TRUNC(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    DBMS_OUTPUT.PUT_LINE(
        'Full Name: ' ||
        v_employee.first_name || ' ' ||
        v_employee.last_name
    );

    DBMS_OUTPUT.PUT_LINE(
        'Department: ' || v_employee.department
    );

    DBMS_OUTPUT.PUT_LINE(
        'Salary: RWF ' || v_employee.salary
    );

    DBMS_OUTPUT.PUT_LINE(
        'Hire Year: ' ||
        EXTRACT(YEAR FROM v_employee.hire_date)
    );

    DBMS_OUTPUT.PUT_LINE(
        'Complete Years Worked: ' || v_years_worked
    );

END;
/

------- Section C: IF / ELSIF / ELSE Conditions

/* Employee Commission Checker. Fetch employee_id 1 (John Manager). Using
IF/ELSIF/ELSE */

SET SERVEROUTPUT ON 
DECLARE
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total_earnings NUMBER;
BEGIN

    SELECT salary, commission_pct
    INTO v_salary, v_commission
    FROM employees
    WHERE employee_id = 1;

    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'High-value manager with commission'
        );

    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Manager with commission, standard tier'
        );

    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Senior employee, consider adding a commission incentive'
        );

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Standard employee profile'
        );
    END IF;

    v_total_earnings :=
        v_salary + (v_salary * NVL(v_commission, 0));

    DBMS_OUTPUT.PUT_LINE(
        'Total Potential Earnings: RWF ' || v_total_earnings
    );

END;
/

----------------------------------------------

/* C2 Course Availability Check. Fetch course_id 103 (PL/SQL Programming) and count
the students enrolled in it using the ENROLLMENTS table */

SET SERVEROUTPUT ON
DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled NUMBER;
    v_status VARCHAR2(100);
BEGIN

    SELECT course_name, max_students
    INTO v_course_name, v_max_students
    FROM courses
    WHERE course_id = 103;

    SELECT COUNT(*)
    INTO v_enrolled
    FROM enrollments
    WHERE course_id = 103;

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
    DBMS_OUTPUT.PUT_LINE('Maximum Capacity: ' || v_max_students);
    DBMS_OUTPUT.PUT_LINE('Current Enrollment: ' || v_enrolled);
    DBMS_OUTPUT.PUT_LINE('Availability Status: ' || v_status);

END;
/

/* C3 Student Age Check. Fetch student_id 1020 (Tom Clark) and calculate his age in whole
years with TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12) */

SET SERVEROUTPUT ON
DECLARE
    v_student_name students.first_name%TYPE;
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age NUMBER;
BEGIN

    SELECT first_name,
           date_of_birth,
           enrollment_date
    INTO v_student_name,
         v_date_of_birth,
         v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age := TRUNC(
        MONTHS_BETWEEN(SYSDATE, v_date_of_birth) / 12
    );

    DBMS_OUTPUT.PUT_LINE('Student: ' || v_student_name);
    DBMS_OUTPUT.PUT_LINE('Age: ' || v_age);

    IF v_age < 18 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Minor student, parental consent required'
        );

    ELSIF v_age <= 25 THEN
        DBMS_OUTPUT.PUT_LINE(
            'Traditional student age'
        );

    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Mature student, eligible for the evening program'
        );
    END IF;

    IF EXTRACT(YEAR FROM v_enrollment_date) = 2023 THEN
        DBMS_OUTPUT.PUT_LINE(
            'First-year cohort (2023)'
        );
    ELSE
        DBMS_OUTPUT.PUT_LINE(
            'Joined in ' ||
            EXTRACT(YEAR FROM v_enrollment_date)
        );
    END IF;

END;
/
-----  Section D
/* D1 Score to Grade Conversion.*/

SET SERVEROUTPUT ON
DECLARE
    v_score        NUMBER;
    v_stored_grade VARCHAR2(10);
    v_comp_grade   VARCHAR2(20);
BEGIN
    -- Fetch the score and stored grade for enrollment_id 5
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    -- Evaluates score using a searched CASE statement
    CASE 
        WHEN v_score IS NULL THEN v_comp_grade := 'Not yet graded';
        WHEN v_score >= 90   THEN v_comp_grade := 'A';
        WHEN v_score >= 80   THEN v_comp_grade := 'B';
        WHEN v_score >= 70   THEN v_comp_grade := 'C';
        WHEN v_score >= 60   THEN v_comp_grade := 'D';
        ELSE v_comp_grade := 'F';
    END CASE;

    -- Compare computed grade with stored grade and output results
    IF (v_stored_grade = v_comp_grade) OR (v_stored_grade IS NULL AND v_comp_grade = 'Not yet graded') THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_comp_grade || ')');
    END IF;
    
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Enrollment ID 5 does not exist.');
END;
/


/*D2 (5 pts). Department Building Codes.*/

SET SERVEROUTPUT ON
DECLARE
    v_dept           departments%ROWTYPE;
    v_building_code  VARCHAR2(50);
BEGIN

    SELECT *
    INTO v_dept
    FROM departments
    WHERE department_name = 'Computer Science'
      AND ROWNUM = 1; -- Prevents ORA-01422


    CASE v_dept.department_name
        WHEN 'Computer Science' THEN v_building_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics'      THEN v_building_code := 'BLD-MT | Science Wing';
        WHEN 'Business'         THEN v_building_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering'      THEN v_building_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology'       THEN v_building_code := 'BLD-PS | Humanities Wing';
        ELSE                         v_building_code := 'BLD-GN | General Wing';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_dept.department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_building_code);

    DBMS_OUTPUT.PUT_LINE('Budget Status: ' || 
        CASE 
            WHEN v_dept.budget > 600000 THEN 'Well Funded'
            WHEN v_dept.budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Computer Science department not found.');
    WHEN TOO_MANY_ROWS THEN
        DBMS_OUTPUT.PUT_LINE('Error: Multiple rows returned.');
END;
/

/*Job Title Rank. Fetch employee_id 14 (Nina, Assistant Professor). */

SET SERVEROUTPUT ON
DECLARE
    v_emp_id       employees.employee_id%TYPE := 14;
    v_first_name   employees.first_name%TYPE;
    v_job_title    employees.job_title%TYPE;
    v_salary       employees.salary%TYPE;
    
    v_rank_num     NUMBER;
    v_rank_title   VARCHAR2(50);
BEGIN
 
    SELECT first_name, job_title, salary
    INTO v_first_name, v_job_title, v_salary
    FROM employees
    WHERE employee_id = v_emp_id;

 
    CASE 
        WHEN v_job_title = 'Full Professor' THEN 
            v_rank_num := 1; v_rank_title := 'Senior Academic';
        WHEN v_job_title = 'Associate Professor' THEN 
            v_rank_num := 2; v_rank_title := 'Mid Academic';
        WHEN v_job_title = 'Assistant Professor' THEN 
            v_rank_num := 3; v_rank_title := 'Junior Academic';
        WHEN v_job_title LIKE '%Developer%' OR v_job_title LIKE '%Engineer%' THEN 
            v_rank_num := 4; v_rank_title := 'Technical Staff';
        WHEN v_job_title LIKE '%Admin%' OR v_job_title LIKE '%Coordinator%' THEN 
            v_rank_num := 5; v_rank_title := 'Administrative Staff';
        ELSE 
            v_rank_num := 6; v_rank_title := 'General Staff';
    END CASE;


    DBMS_OUTPUT.PUT_LINE('Employee Name: ' || v_first_name);
    DBMS_OUTPUT.PUT_LINE('Job Title:     ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank Number:   ' || v_rank_num);
    DBMS_OUTPUT.PUT_LINE('Rank Title:    ' || v_rank_title);
    DBMS_OUTPUT.PUT_LINE('Salary:        ' || TO_CHAR(v_salary, '$999,999.00'));


    IF v_rank_num <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Promotion status: Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Promotion status: Not eligible for promotion yet');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE('Error: Employee ID ' || v_emp_id || ' does not exist.');
END;
/