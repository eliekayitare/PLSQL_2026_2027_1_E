-- ============================================================
-- INSY 8311 - Database Development with PL/SQL
-- Assignment 2: PL/SQL Fundamentals
-- PostgreSQL 17 / pgAdmin 4 adaptation
--
-- IMPORTANT:
-- Oracle's DBMS_OUTPUT.PUT_LINE is replaced by PostgreSQL's
-- RAISE NOTICE.
-- ============================================================

-- ============================================================
-- SECTION A: SQL RECAP
-- ============================================================

-- ------------------------------------------------------------
-- TASK A1(a): Department summary
-- ------------------------------------------------------------
SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    COALESCE(SUM(e.salary), 0) AS total_salary_bill,
    COALESCE(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.location
ORDER BY total_salary_bill DESC;

-- ------------------------------------------------------------
-- TASK A1(b): Departments over budget
-- ------------------------------------------------------------
SELECT
    d.department_name,
    d.budget,
    SUM(e.salary) AS total_salary_bill,
    SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
    ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


-- ============================================================
-- SECTION B: VARIABLES, %TYPE, %ROWTYPE AND OUTPUT
-- ============================================================

-- ============================================================
-- TASK B1: Variables and DBMS_OUTPUT equivalent
-- Student: [Eloge MUGISHA] | ID: [27210]
-- ============================================================
DO $$
DECLARE
    v_course_name VARCHAR(100);
    v_credits NUMERIC(1,0);
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;
BEGIN
    -- Select any course from COURSES.
    SELECT c.course_name, c.credits
    INTO v_course_name, v_credits
    FROM courses c
    ORDER BY c.course_id
    LIMIT 1;

    v_heavy_course := v_credits >= 3;

    RAISE NOTICE 'Course: %', v_course_name;
    RAISE NOTICE 'Credits: %', v_credits;
    RAISE NOTICE 'Semester Start: %',
        TO_CHAR(v_semester_start, 'DD-MON-YY');

    IF v_heavy_course THEN
        RAISE NOTICE 'Heavy Course: TRUE';
    ELSE
        RAISE NOTICE 'Heavy Course: FALSE';
    END IF;
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- TASK B2: SELECT INTO with %TYPE
-- ============================================================
DO $$
DECLARE
    v_course_name courses.course_name%TYPE;
    v_instructor courses.instructor%TYPE;
    v_credits courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name, instructor, credits, max_students
    INTO v_course_name, v_instructor, v_credits, v_max_students
    FROM courses
    WHERE course_id = 110;

    RAISE NOTICE 'Course: %', v_course_name;
    RAISE NOTICE 'Instructor: %', v_instructor;
    RAISE NOTICE 'Credits: %', v_credits;
    RAISE NOTICE 'Maximum Students: %', v_max_students;

    IF v_max_students <= 25 THEN
        RAISE NOTICE 'Limited seats available!';
    END IF;
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- TASK B3: %ROWTYPE and years of service
-- ============================================================
DO $$
DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked INTEGER;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 22;

    v_years_worked :=
        EXTRACT(YEAR FROM AGE(CURRENT_DATE, v_employee.hire_date))::INTEGER;

    RAISE NOTICE 'Employee: % %',
        v_employee.first_name, v_employee.last_name;
    RAISE NOTICE 'Department: %', v_employee.department;
    RAISE NOTICE 'Salary: RWF %',
        TO_CHAR(v_employee.salary, 'FM999,999,999');
    RAISE NOTICE 'Hire Year: %',
        EXTRACT(YEAR FROM v_employee.hire_date)::INTEGER;
    RAISE NOTICE 'Complete Years Worked: %', v_years_worked;
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- SECTION C: IF / ELSIF / ELSE CONDITIONS
-- ============================================================

-- ============================================================
-- TASK C1: Employee Commission Checker
-- ============================================================
DO $$
DECLARE
    v_salary employees.salary%TYPE;
    v_commission employees.commission_pct%TYPE;
    v_total_earnings NUMERIC;
BEGIN
    SELECT salary, commission_pct
    INTO v_salary, v_commission
    FROM employees
    WHERE employee_id = 1;

    IF v_commission IS NOT NULL AND v_salary > 80000 THEN
        RAISE NOTICE 'High-value manager with commission';
    ELSIF v_commission IS NOT NULL AND v_salary <= 80000 THEN
        RAISE NOTICE 'Manager with commission, standard tier';
    ELSIF v_commission IS NULL AND v_salary > 90000 THEN
        RAISE NOTICE 'Senior employee, consider adding a commission incentive';
    ELSE
        RAISE NOTICE 'Standard employee profile';
    END IF;

    v_total_earnings :=
        v_salary + (v_salary * COALESCE(v_commission, 0));

    RAISE NOTICE 'Total Potential Earnings: RWF %',
        TO_CHAR(v_total_earnings, 'FM999,999,999.00');
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- TASK C2: Course Availability Check
-- ============================================================
DO $$
DECLARE
    v_course_name courses.course_name%TYPE;
    v_max_students courses.max_students%TYPE;
    v_enrolled INTEGER;
    v_status TEXT;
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

    RAISE NOTICE 'Course: %', v_course_name;
    RAISE NOTICE 'Maximum Capacity: %', v_max_students;
    RAISE NOTICE 'Current Enrollment: %', v_enrolled;
    RAISE NOTICE 'Availability: %', v_status;
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- TASK C3: Student Age Check
-- ============================================================
DO $$
DECLARE
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_date_of_birth students.date_of_birth%TYPE;
    v_enrollment_date students.enrollment_date%TYPE;
    v_age INTEGER;
    v_year INTEGER;
BEGIN
    SELECT first_name, last_name, date_of_birth, enrollment_date
    INTO v_first_name, v_last_name, v_date_of_birth, v_enrollment_date
    FROM students
    WHERE student_id = 1020;

    v_age :=
        EXTRACT(YEAR FROM AGE(CURRENT_DATE, v_date_of_birth))::INTEGER;

    RAISE NOTICE 'Student: % %', v_first_name, v_last_name;
    RAISE NOTICE 'Age: %', v_age;

    IF v_age < 18 THEN
        RAISE NOTICE 'Minor student, parental consent required';
    ELSIF v_age <= 25 THEN
        RAISE NOTICE 'Traditional student age';
    ELSE
        RAISE NOTICE 'Mature student, eligible for the evening program';
    END IF;

    v_year := EXTRACT(YEAR FROM v_enrollment_date)::INTEGER;

    IF v_year = 2023 THEN
        RAISE NOTICE 'First-year cohort (2023)';
    ELSE
        RAISE NOTICE 'Joined in %', v_year;
    END IF;
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- SECTION D: CASE STATEMENTS AND EXPRESSIONS
-- ============================================================

-- ============================================================
-- TASK D1: Score to Grade Conversion
-- ============================================================
DO $$
DECLARE
    v_score enrollments.score%TYPE;
    v_stored_grade enrollments.grade%TYPE;
    v_computed_grade TEXT;
BEGIN
    SELECT score, grade
    INTO v_score, v_stored_grade
    FROM enrollments
    WHERE enrollment_id = 5;

    v_computed_grade :=
        CASE
            WHEN v_score IS NULL THEN 'Not yet graded'
            WHEN v_score >= 90 THEN 'A'
            WHEN v_score >= 80 THEN 'B'
            WHEN v_score >= 70 THEN 'C'
            WHEN v_score >= 60 THEN 'D'
            ELSE 'F'
        END;

    RAISE NOTICE 'Score: %', COALESCE(v_score::TEXT, 'NULL');
    RAISE NOTICE 'Stored Grade: %', COALESCE(v_stored_grade, 'NULL');
    RAISE NOTICE 'Computed Grade: %', v_computed_grade;

    IF v_stored_grade IS NOT DISTINCT FROM v_computed_grade THEN
        RAISE NOTICE 'Grade match: YES';
    ELSE
        RAISE NOTICE 'Grade match: NO (stored %, computed %)',
            COALESCE(v_stored_grade, 'NULL'), v_computed_grade;
    END IF;
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- TASK D2: Department Building Codes
-- ============================================================
DO $$
DECLARE
    v_department departments%ROWTYPE;
    v_building_code TEXT;
    v_budget_status TEXT;
BEGIN
    SELECT *
    INTO v_department
    FROM departments
    WHERE department_name = 'Computer Science';

    v_building_code :=
        CASE v_department.department_name
            WHEN 'Computer Science' THEN 'BLD-CS | ICT Wing'
            WHEN 'Mathematics' THEN 'BLD-MT | Science Wing'
            WHEN 'Business' THEN 'BLD-BS | Commerce Wing'
            WHEN 'Engineering' THEN 'BLD-EN | Technical Wing'
            WHEN 'Psychology' THEN 'BLD-PS | Humanities Wing'
            ELSE 'BLD-GN | General Wing'
        END;

    v_budget_status :=
        CASE
            WHEN v_department.budget > 600000 THEN 'Well Funded'
            WHEN v_department.budget >= 400000 THEN 'Adequately Funded'
            ELSE 'Underfunded'
        END;

    RAISE NOTICE 'Department: %', v_department.department_name;
    RAISE NOTICE 'Building Code: %', v_building_code;
    RAISE NOTICE 'Budget: RWF %',
        TO_CHAR(v_department.budget, 'FM999,999,999');
    RAISE NOTICE 'Budget Status: %', v_budget_status;
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- TASK D3: Job Title Rank
-- ============================================================
DO $$
DECLARE
    v_employee employees%ROWTYPE;
    v_rank INTEGER;
    v_rank_title TEXT;
BEGIN
    SELECT *
    INTO v_employee
    FROM employees
    WHERE employee_id = 14;

    CASE
        WHEN v_employee.job_title = 'Full Professor' THEN
            v_rank := 1;
            v_rank_title := 'Senior Academic';
        WHEN v_employee.job_title = 'Associate Professor' THEN
            v_rank := 2;
            v_rank_title := 'Mid Academic';
        WHEN v_employee.job_title = 'Assistant Professor' THEN
            v_rank := 3;
            v_rank_title := 'Junior Academic';
        WHEN v_employee.job_title LIKE '%Developer%'
          OR v_employee.job_title LIKE '%Engineer%' THEN
            v_rank := 4;
            v_rank_title := 'Technical Staff';
        WHEN v_employee.job_title LIKE '%Admin%'
          OR v_employee.job_title LIKE '%Coordinator%' THEN
            v_rank := 5;
            v_rank_title := 'Administrative Staff';
        ELSE
            v_rank := 6;
            v_rank_title := 'General Staff';
    END CASE;

    RAISE NOTICE 'Employee: % %',
        v_employee.first_name, v_employee.last_name;
    RAISE NOTICE 'Job Title: %', v_employee.job_title;
    RAISE NOTICE 'Rank Number: %', v_rank;
    RAISE NOTICE 'Rank Title: %', v_rank_title;
    RAISE NOTICE 'Salary: RWF %',
        TO_CHAR(v_employee.salary, 'FM999,999,999');

    IF v_rank <= 2 AND v_employee.salary < 100000 THEN
        RAISE NOTICE 'Promotion eligible';
    ELSE
        RAISE NOTICE 'Not eligible for promotion yet';
    END IF;
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- SECTION E: LOOPS
-- ============================================================

-- ============================================================
-- TASK E1: Basic LOOP - Tuition Fee Calculator
-- ============================================================
DO $$
DECLARE
    v_course_id INTEGER := 101;
    v_course_name courses.course_name%TYPE;
    v_credits courses.credits%TYPE;
    v_total_credits INTEGER := 0;
    v_total_tuition NUMERIC := 0;
    v_tuition_per_credit CONSTANT NUMERIC := 150000;
BEGIN
    LOOP
        SELECT course_name, credits
        INTO v_course_name, v_credits
        FROM courses
        WHERE course_id = v_course_id;

        v_total_credits := v_total_credits + v_credits;
        v_total_tuition :=
            v_total_tuition + (v_credits * v_tuition_per_credit);

        RAISE NOTICE 'Added: % (%) | Total: % credits | RWF %',
            v_course_name,
            v_credits,
            v_total_credits,
            TO_CHAR(v_total_tuition, 'FM999,999,999');

        EXIT WHEN v_total_credits >= 15;

        v_course_id := v_course_id + 1;
    END LOOP;

    RAISE NOTICE 'Final Total: % credits | RWF %',
        v_total_credits,
        TO_CHAR(v_total_tuition, 'FM999,999,999');

    RAISE NOTICE 'Average Cost per Credit: RWF %',
        TO_CHAR(v_total_tuition / v_total_credits, 'FM999,999,999.00');
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- TASK E2: WHILE Loop - Department Salary Report
-- ============================================================
DO $$
DECLARE
    v_employee employees%ROWTYPE;
    v_total_employees INTEGER := 0;
    v_total_salary NUMERIC := 0;
    v_high_earners INTEGER := 0;
    v_low_earners INTEGER := 0;
    v_highest_salary NUMERIC := 0;
    v_highest_name TEXT := '';
    v_found BOOLEAN := TRUE;
    cs_cursor CURSOR FOR
        SELECT *
        FROM employees
        WHERE department = 'Computer Science'
        ORDER BY employee_id;
BEGIN
    OPEN cs_cursor;

    WHILE v_found LOOP
        FETCH cs_cursor INTO v_employee;
        v_found := FOUND;

        IF v_found THEN
            v_total_employees := v_total_employees + 1;
            v_total_salary := v_total_salary + v_employee.salary;

            IF v_employee.salary > 75000 THEN
                v_high_earners := v_high_earners + 1;
            END IF;

            IF v_employee.salary < 65000 THEN
                v_low_earners := v_low_earners + 1;
            END IF;

            IF v_employee.salary > v_highest_salary THEN
                v_highest_salary := v_employee.salary;
                v_highest_name :=
                    v_employee.first_name || ' ' || v_employee.last_name;
            END IF;
        END IF;
    END LOOP;

    CLOSE cs_cursor;

    RAISE NOTICE '===== Computer Science Salary Report =====';
    RAISE NOTICE 'Total Employees: %', v_total_employees;
    RAISE NOTICE 'Total Salary Bill: RWF %',
        TO_CHAR(v_total_salary, 'FM999,999,999');
    RAISE NOTICE 'Average Salary: RWF %',
        TO_CHAR(v_total_salary / NULLIF(v_total_employees, 0),
                'FM999,999,999.00');
    RAISE NOTICE 'High Earners (>75k): %', v_high_earners;
    RAISE NOTICE 'Low Earners (<65k): %', v_low_earners;
    RAISE NOTICE 'Highest Paid: % - RWF %',
        v_highest_name,
        TO_CHAR(v_highest_salary, 'FM999,999,999');
    RAISE NOTICE '==========================================';
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- TASK E3: FOR Loop - Academic Performance Table
-- ============================================================
DO $$
DECLARE
    v_student_id INTEGER;
    v_first_name students.first_name%TYPE;
    v_last_name students.last_name%TYPE;
    v_gpa students.gpa%TYPE;
    v_enrollment_count INTEGER;
    v_performance TEXT;
    v_course_load TEXT;
    v_printed INTEGER := 0;

    v_summa INTEGER := 0;
    v_magna INTEGER := 0;
    v_cum INTEGER := 0;
    v_satisfactory INTEGER := 0;
    v_probation INTEGER := 0;
BEGIN
    FOR v_student_id IN 1001..1010 LOOP

        SELECT first_name, last_name, gpa
        INTO v_first_name, v_last_name, v_gpa
        FROM students
        WHERE student_id = v_student_id;

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE student_id = v_student_id;

        v_performance :=
            CASE
                WHEN v_gpa >= 3.9 THEN 'Summa Cum Laude'
                WHEN v_gpa >= 3.7 THEN 'Magna Cum Laude'
                WHEN v_gpa >= 3.5 THEN 'Cum Laude'
                WHEN v_gpa >= 3.0 THEN 'Satisfactory'
                ELSE 'Probation'
            END;

        v_course_load :=
            CASE
                WHEN v_enrollment_count <= 1 THEN 'Under-enrolled'
                WHEN v_enrollment_count <= 3 THEN 'Normal Load'
                ELSE 'Full Load'
            END;

        RAISE NOTICE 'ID:% | % | GPA:% | % | %',
            v_student_id,
            RPAD(v_first_name || ' ' || v_last_name, 20, ' '),
            TO_CHAR(v_gpa, 'FM0.0'),
            RPAD(v_performance, 20, ' '),
            v_course_load;

        v_printed := v_printed + 1;

        CASE v_performance
            WHEN 'Summa Cum Laude' THEN v_summa := v_summa + 1;
            WHEN 'Magna Cum Laude' THEN v_magna := v_magna + 1;
            WHEN 'Cum Laude' THEN v_cum := v_cum + 1;
            WHEN 'Satisfactory' THEN v_satisfactory := v_satisfactory + 1;
            WHEN 'Probation' THEN v_probation := v_probation + 1;
        END CASE;
    END LOOP;

    RAISE NOTICE 'Students Printed: %', v_printed;
    RAISE NOTICE 'Summa Cum Laude: %', v_summa;
    RAISE NOTICE 'Magna Cum Laude: %', v_magna;
    RAISE NOTICE 'Cum Laude: %', v_cum;
    RAISE NOTICE 'Satisfactory: %', v_satisfactory;
    RAISE NOTICE 'Probation: %', v_probation;
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- SECTION F: COMBINED CHALLENGE
-- ============================================================

-- ============================================================
-- TASK F1: Employee Profile Report
-- Student: [Eloge MUGISHA] | ID: [27210]
--
-- Pay Grade design:
-- Grade 1: salary >= 120,000
-- Grade 2: 100,000 - 119,999.99
-- Grade 3: 85,000 - 99,999.99
-- Grade 4: 70,000 - 84,999.99
-- Grade 5: below 70,000
-- ============================================================
DO $$
DECLARE
    v_tom employees%ROWTYPE;
    v_years_service NUMERIC;
    v_service_status TEXT;
    v_pay_grade INTEGER;
    v_raise_status TEXT;
    v_proposed_salary NUMERIC;
    v_colleagues INTEGER := 0;
    v_highest_department_salary NUMERIC := 0;
    v_colleagues_earning_more INTEGER := 0;
    v_colleague employees%ROWTYPE;
BEGIN
    -- Step 1: Profile
    SELECT *
    INTO v_tom
    FROM employees
    WHERE employee_id = 5;

    v_years_service :=
        EXTRACT(YEAR FROM AGE(CURRENT_DATE, v_tom.hire_date))
        + EXTRACT(MONTH FROM AGE(CURRENT_DATE, v_tom.hire_date)) / 12.0;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    -- Step 2: Salary Analysis
    v_pay_grade :=
        CASE
            WHEN v_tom.salary >= 120000 THEN 1
            WHEN v_tom.salary >= 100000 THEN 2
            WHEN v_tom.salary >= 85000 THEN 3
            WHEN v_tom.salary >= 70000 THEN 4
            ELSE 5
        END;

    IF v_years_service > 3 AND v_tom.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_tom.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_tom.salary;
    END IF;

    -- Step 3: Department Summary
    FOR v_colleague IN
        SELECT *
        FROM employees
        WHERE department = v_tom.department
        ORDER BY employee_id
    LOOP
        IF v_colleague.employee_id <> v_tom.employee_id THEN
            v_colleagues := v_colleagues + 1;

            IF v_colleague.salary > v_tom.salary THEN
                v_colleagues_earning_more :=
                    v_colleagues_earning_more + 1;
            END IF;
        END IF;

        IF v_colleague.salary > v_highest_department_salary THEN
            v_highest_department_salary := v_colleague.salary;
        END IF;
    END LOOP;

    -- Step 4: Report
    RAISE NOTICE '========================================';
    RAISE NOTICE '   EMPLOYEE PROFILE REPORT';
    RAISE NOTICE '   AUCA Staff Records System';
    RAISE NOTICE '========================================';
    RAISE NOTICE 'Employee: % % (ID: %)',
        v_tom.first_name, v_tom.last_name, v_tom.employee_id;
    RAISE NOTICE 'Department: %', v_tom.department;
    RAISE NOTICE 'Job Title: %', v_tom.job_title;
    RAISE NOTICE 'Hire Date: % | Years of Service: %',
        TO_CHAR(v_tom.hire_date, 'DD-MON-YY'),
        TO_CHAR(v_years_service, 'FM0.0');
    RAISE NOTICE 'Service Status: %', v_service_status;
    RAISE NOTICE '----------------------------------------';
    RAISE NOTICE 'Salary: RWF % | Pay Grade: %',
        TO_CHAR(v_tom.salary, 'FM999,999'),
        v_pay_grade;
    RAISE NOTICE 'Raise Status: %', v_raise_status;
    RAISE NOTICE 'Proposed Salary: RWF %',
        TO_CHAR(v_proposed_salary, 'FM999,999');
    RAISE NOTICE '----------------------------------------';
    RAISE NOTICE 'Dept. Colleagues: %', v_colleagues;
    RAISE NOTICE 'Dept. Highest Salary: RWF %',
        TO_CHAR(v_highest_department_salary, 'FM999,999');
    RAISE NOTICE 'Colleagues Earning More: %',
        v_colleagues_earning_more;
    RAISE NOTICE '========================================';
END
$$ LANGUAGE plpgsql;


-- ============================================================
-- SECTION G: SQL
-- ============================================================

-- ============================================================
-- TASK G1: Plain SQL equivalent of the E2 report
-- ============================================================
WITH cs AS (
    SELECT *
    FROM employees
    WHERE department = 'Computer Science'
),
highest_paid AS (
    SELECT
        first_name || ' ' || last_name AS employee_name,
        salary
    FROM cs
    ORDER BY salary DESC, employee_id
    LIMIT 1
)
SELECT
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    COUNT(*) FILTER (WHERE salary > 75000) AS high_earners,
    COUNT(*) FILTER (WHERE salary < 65000) AS low_earners,
    (SELECT employee_name FROM highest_paid) AS highest_paid_employee,
    (SELECT salary FROM highest_paid) AS highest_paid_salary
FROM cs;
