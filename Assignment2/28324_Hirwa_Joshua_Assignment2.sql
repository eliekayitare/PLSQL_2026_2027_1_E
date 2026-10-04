
-- TASK A1(a): Show each department with employee count, salary totals, and course count
-- Student: HIRWA JOSHUA | ID: 28324



SELECT departments.department_name, departments.location , count (employees.employee_id) as Number_of_Employees, NVL(sum(employees.salary), 0) 
as Total_Salary_Bill ,NVL(ROUND(AVG(employees.salary), 2), 0) 
as Average_Salary,(SELECT COUNT(*) FROM COURSES c WHERE c.DEPARTMENT = departments.DEPARTMENT_NAME) as Total_Courses from departments
left join employees on departments.DEPARTMENT_NAME=employees.DEPARTMENT
Group by departments.department_name, departments.location
Order by total_salary_bill desc;

-- TASK A1(b): Departments where salary bill is bigger than budget
-- Student: HIRWA JOSHUA | ID: 28324

SELECT
    d.department_name,
    d.budget,
    SUM(e.salary)                AS total_salary_bill,
    SUM(e.salary) - d.budget     AS amount_over_budget
FROM departments d
JOIN employees e
  ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget
ORDER BY amount_over_budget DESC;


-- TASK B1: Declare four variables and print them
-- Student: HIRWA JOSHUA | ID: 28324

SET SERVEROUTPUT ON;

DECLARE
v_course_name VARCHAR2(100):='Computer Science';
v_credits Number(1) :=4;
v_starting_date DATE:= TO_DATE('2024-09-01','YYYY-MM-DD');
v_is_heavy boolean;
v_heavy varchar2(20);

BEGIN
IF v_credits>=3 then
v_is_heavy:= true;
v_heavy := 'TRUE';
ELSE 
v_is_heavy := false;
v_heavy:='FALSE';
END IF;

DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
DBMS_OUTPUT.PUT_LINE('Semester Start: ' || TO_CHAR(v_starting_date,'DD-MON-YY'));
DBMS_OUTPUT.PUT_LINE('Heavy Course: ' || v_heavy);
END;
/
-- ===========================================
-- TASK B2: SELECT INTO with %TYPE
-- Student: HIRWA Joshua | ID: 28324
-- ===========================================

declare
v_course_name courses.COURSE_NAME%TYPE;
v_instructor courses.INSTRUCTOR%TYPE;
v_credits courses.CREDITS%TYPE;
v_max_students courses.MAX_STUDENTS%TYPE;
v_course_id courses.COURSE_ID%TYPE;
begin
SELECT COURSE_NAME, INSTRUCTOR, CREDITS, MAX_STUDENTS
INTO v_course_name,v_instructor,v_credits, v_max_students
FROM courses
WHERE course_id = 110;

DBMS_OUTPUT.PUT_LINE('Course Name: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
DBMS_OUTPUT.PUT_LINE('MAX STUDENTS: ' || v_max_students);

IF v_max_students <= 25 then
DBMS_OUTPUT.PUT_LINE('Limited Seats Available!');
END IF;
END;
/
-- ===========================================
-- TASK B: %ROWTYPE Employee Record
-- Student: HIRWA Joshua | ID: 28324
-- ===========================================
DECLARE
v_emp employees%ROWTYPE;
v_hire_year NUMBER;
v_years_worked NUMBER;
begin
SELECT * 
INTO v_emp
FROM EMPLOYEES
WHERE EMPLOYEE_ID=22;

v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
v_years_worked:= EXTRACT(YEAR FROM SYSDATE)-v_hire_year;

DBMS_OUTPUT.PUT_LINE('Employee Name: ' ||v_emp.first_name || ' ' || v_emp.last_name);
DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);

END;
/


-- ===========================================
-- TASK C1:  Employee Commission Checker
-- Student: HIRWA Joshua | ID: 28324
-- ===========================================
declare
v_emp_first_name employees.FIRST_NAME%TYPE;
v_emp_last_name employees.LAST_NAME%TYPE;
v_emp_commission employees.COMMISSION_PCT%TYPE;
v_emp_salary employees.SALARY%TYPE;
v_emp_status varchar2(20);
v_potential_earning number;
BEGIN
    SELECT FIRST_NAME, LAST_NAME, COMMISSION_PCT, SALARY
    INTO v_emp_first_name,v_emp_last_name,v_emp_commission, v_emp_salary
    FROM EMPLOYEES
    WHERE EMPLOYEE_ID=23;

IF v_emp_commission is not null and v_emp_salary > 80000 THEN
v_emp_status :='High-Value Manager with Commision';
ELSIF v_emp_commission is not null and v_emp_salary <= 80000 THEN
v_emp_status :='Manager with Commission, Standardtier';
ELSIF  v_emp_commission is not null and v_emp_salary > 90000 THEN
v_emp_status :='Senior Employee, Consider adding a commission incentive';
ELSIF v_emp_commission is null THEN
v_emp_status :='NO Commission';
ELSE
v_emp_status :='Standard Employee Profile';
END IF;
v_potential_earning:= v_emp_salary+(v_emp_salary*NVL(v_emp_commission,0));
DBMS_OUTPUT.PUT_LINE('EMPLOYEE: '|| v_emp_first_name ||' ' || v_emp_last_name);
DBMS_OUTPUT.PUT_LINE('STATUS: ' || v_emp_status);
DBMS_OUTPUT.PUT_LINE('TOTAL POTENTIAL: ' || v_potential_earning);

END;
/


-- ===========================================
-- TASK C2:  Course Availability Check
-- Student: HIRWA Joshua | ID: 28324
-- ===========================================

declare
v_course_name courses.COURSE_NAME%TYPE;
v_max_student courses.MAX_STUDENTS%TYPE;
v_enrolled number;
v_status varchar2(100);

begin

SELECT COURSES.COURSE_NAME,COURSES.MAX_STUDENTS AS MAXIMUM_CAPACITY, COUNT(ENROLLMENTS.STUDENT_ID) AS NUMBER_OF_STUDENTS_ENROLED 
INTO v_course_name,v_max_student,v_enrolled
FROM COURSES
LEFT JOIN ENROLLMENTS ON COURSES.COURSE_ID=ENROLLMENTS.COURSE_ID
WHERE COURSES.COURSE_ID=103
GROUP BY COURSES.COURSE_NAME,COURSES.MAX_STUDENTS;

IF v_enrolled < v_max_student *0.5 then
v_status :='Open, Plenty of Seats available';

elsif v_enrolled >= (v_max_student *0.5) AND v_enrolled <= (v_max_student*0.8) THEN 
v_status :='Filling up, limited seats';

elsif v_enrolled > (v_max_student *0.8) AND  v_enrolled < v_max_student THEN
v_status :='Almost full, enroll soon';

else
v_status:='Full , enrollement Closed';
END IF;

DBMS_OUTPUT.PUT_LINE('COURSE NAME: ' || v_course_name);
DBMS_OUTPUT.PUT_LINE('MAXIMUM: ' || v_max_student);
DBMS_OUTPUT.PUT_LINE('CURRENT ENROLLMENT: ' || v_enrolled);
DBMS_OUTPUT.PUT_LINE('AVAILABILITY: ' || v_status);

END;
/

-- ===========================================
-- TASK C3:  Student Age Check
-- Student: HIRWA Joshua | ID: 28324
-- ===========================================

declare
v_student_first_name students.FIRST_NAME%TYPE;
v_student_last_name students.LAST_NAME%TYPE;
v_Age Number;
v_enrolled_year Number;
v_Age_status varchar2(100);
v_cohort varchar2(100);
begin
SELECT first_name , last_name, trunc(MONTHS_BETWEEN(SYSDATE,DATE_OF_BIRTH)/12),extract(YEAR FROM ENROLLMENT_DATE)
INTO v_student_first_name,v_student_last_name,v_Age,v_enrolled_year
FROM STUDENTS
WHERE STUDENT_ID=1020;

if v_Age < 18 then
v_Age_status :='Minor Student,Parental consent required';
elsif v_Age >= 18 AND v_Age <=25 then
v_Age_status :='Traditional student age';
else
v_Age_status := 'Mature student, eligible for the evening program';
end if;

if v_enrolled_year = 2023 then
v_cohort :='First-Year cohort (2023)';
else
v_cohort :='Joined in '||v_enrolled_year;
end if;

DBMS_OUTPUT.PUT_LINE('STUDENT NAME: '||v_student_first_name|| ' '|| v_student_last_name);
DBMS_OUTPUT.PUT_LINE('AGE: '||v_Age);
DBMS_OUTPUT.PUT_LINE('AGE STATUS: '||v_Age_status);
DBMS_OUTPUT.PUT_LINE('NOTE: '||v_cohort);

END;
/

-- ===========================================
-- TASK D1:  Score to Grade Conversion
-- Student: HIRWA Joshua | ID: 28324
-- ===========================================

declare
v_score enrollments.SCORE%TYPE;
v_stored_grade enrollments.GRADE%TYPE;
v_computed_grade varchar2(10);
begin
SELECT SCORE , GRADE 
INTO v_score,v_stored_grade
from ENROLLMENTS
where enrollment_id=5;

CASE
 WHEN v_score IS NULL THEN v_computed_grade := 'Not yet graded';
 WHEN v_score >= 90 THEN v_computed_grade := 'A';
 WHEN v_score >= 80 THEN v_computed_grade := 'B';
 WHEN v_score >= 70 THEN v_computed_grade := 'C';
 WHEN v_score >= 60 THEN v_computed_grade := 'D';
ELSE v_computed_grade := 'F';
END CASE;  
  IF (v_stored_grade = v_computed_grade) OR (v_stored_grade IS NULL AND v_computed_grade = 'Not yet graded') THEN
        DBMS_OUTPUT.PUT_LINE('Grade match: YES');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Grade match: NO (stored ' || NVL(v_stored_grade, 'NULL') || ', computed ' || v_computed_grade || ')');
    END IF;

    
END;
/


-- ===========================================
-- TASK D2:  Department Building Codes
-- Student: HIRWA Joshua | ID: 28324
-- ===========================================

declare
v_department_name departments.DEPARTMENT_NAME%TYPE;
v_budget departments.BUDGET%TYPE;
v_bld_code varchar2(100);

BEGIN
    SELECT DEPARTMENT_NAME , BUDGET
    INTO v_department_name,v_budget
    FROM DEPARTMENTS
    WHERE DEPARTMENT_NAME='Computer Science';

    CASE v_department_name
        WHEN 'Computer Science' THEN v_bld_code := 'BLD-CS | ICT Wing';
        WHEN 'Mathematics' THEN v_bld_code := 'BLD-MT | Science Wing';
        WHEN 'Business' THEN v_bld_code := 'BLD-BS | Commerce Wing';
        WHEN 'Engineering' THEN v_bld_code := 'BLD-EN | Technical Wing';
        WHEN 'Psychology' THEN v_bld_code := 'BLD-PS | Humanities Wing';
        ELSE v_bld_code := 'BLD-GN | General Wing';
    END CASE;

    DBMS_OUTPUT.PUT_LINE('Department: ' || v_department_name);
    DBMS_OUTPUT.PUT_LINE('Building Code: ' || v_bld_code);

    DBMS_OUTPUT.PUT_LINE('Budget Status: ' ||

     case
     WHEN v_budget > 600000 THEN 'Well Funded'
     WHEN v_budget >= 400000 AND v_budget <= 600000 THEN 'Adequately Funded'
     ELSE 'Underfunded'
     END 
    
    );

END;
/

-- ===========================================
-- TASK D3:  Job Title Rank
-- Student: HIRWA Joshua | ID: 28324
-- ===========================================


DECLARE
    v_fname      employees.first_name%TYPE;
    v_lname      employees.last_name%TYPE;
    v_job_title  employees.job_title%TYPE;
    v_salary     employees.salary%TYPE;
    v_rank_num   NUMBER;
    v_rank_title VARCHAR2(50);
BEGIN
    SELECT first_name, last_name, job_title, salary
    INTO v_fname, v_lname, v_job_title, v_salary
    FROM employees
    WHERE employee_id = 14;

    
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

    DBMS_OUTPUT.PUT_LINE('Employee Name: ' || v_fname || ' ' || v_lname);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_job_title);
    DBMS_OUTPUT.PUT_LINE('Rank: ' || v_rank_num || ' (' || v_rank_title || ')');
    DBMS_OUTPUT.PUT_LINE('Salary: ' || v_salary);


    IF v_rank_num <= 2 AND v_salary < 100000 THEN
        DBMS_OUTPUT.PUT_LINE('Status: Promotion eligible');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Status: Not eligible for promotion yet');
    END IF;
END;
/








-- ===========================================
-- TASK E1:  Basic LOOP - Tuition Fee Calculator
-- Student: HIRWA Joshua | ID: 28324
-- ===========================================

declare
v_course_id courses.COURSE_ID%TYPE:=101;
v_course_name courses.COURSE_NAME%TYPE;
v_credits courses.CREDITS%TYPE;
v_total_credits number:=0;
v_total_tuition_fees number:=0;
v_avg_cost number;
begin
 LOOP
    SELECT course_name , credits
    into v_course_name,v_credits
    from courses
    where course_id=v_course_id;

    v_total_credits :=v_total_credits+v_credits;
    v_total_tuition_fees :=v_total_tuition_fees+(v_credits*150000);

    DBMS_OUTPUT.PUT_LINE('Added:' || v_course_name || '(' || v_credits ||')' || '|' ||' Total: ' 
    ||v_credits||'credits | RWF ' || TO_CHAR(v_credits*150000,'FM999,999,999') );

    EXIT WHEN v_total_credits >=15;

    v_course_id:= v_course_id+1;

 END LOOP;   

v_avg_cost := v_total_tuition_fees/v_total_credits;

DBMS_OUTPUT.PUT_LINE('TOTAL CREDITS: '||v_total_credits);
DBMS_OUTPUT.PUT_LINE('TOTAL TUITION: '||TO_CHAR(v_total_tuition_fees,'FM999,999,999'));
DBMS_OUTPUT.PUT_LINE('AVERAGE PER CREDIT: ' ||TO_CHAR(v_avg_cost,'FM999,999,999'));

END;
/


-- ===========================================
-- TASK E2: WHILE Loop - Department Salary Report
-- Student: HIRWA Joshua | ID: 28324
-- ===========================================



declare
cursor select_emp_cs is
SELECT EMPLOYEE_ID,FIRST_NAME, LAST_NAME, SALARY
FROM EMPLOYEES
WHERE DEPARTMENT='Computer Science';



v_emp_first_name employees.FIRST_NAME%TYPE;
v_emp_last_name employees.LAST_NAME%TYPE;
v_salary employees.SALARY%TYPE;
v_emp_id employees.EMPLOYEE_ID%TYPE;

v_total_salary number:=0;
v_total_employees number:=0;
v_avg_salary number;
v_highest_earner NUMBER :=0;
v_Low_earner number:=0;
v_highest_paid varchar2(100);
v_max_paid number :=0;


begin
OPEN select_emp_cs;

FETCH select_emp_cs INTO v_emp_id,v_emp_first_name,v_emp_last_name,v_salary;

WHILE select_emp_cs%FOUND loop

v_total_employees:=v_total_employees+1;
v_total_salary:=v_total_salary+v_salary;

IF v_salary >75000 then 
v_highest_earner:= v_highest_earner +1;
ELSIF v_salary < 65000 then
v_low_earner:=v_low_earner+1;

END IF;

if v_salary > v_max_paid then
v_max_paid :=v_salary;
v_highest_paid := v_emp_first_name || ' ' || v_emp_last_name;
END IF;

FETCH select_emp_cs INTO v_emp_id,v_emp_first_name,v_emp_last_name,v_salary;
END LOOP;

close select_emp_cs;

if v_total_employees >0 then
v_avg_salary := ROUND(v_total_salary/v_total_employees,2);
end if;

DBMS_OUTPUT.PUT_LINE('===== Computer Science Salary Report =====');
    DBMS_OUTPUT.PUT_LINE('Total Employees: ' || v_total_employees);
    DBMS_OUTPUT.PUT_LINE('Total Salary Bill: RWF ' || TO_CHAR(v_total_salary, 'FM999,999,999,999'));
    DBMS_OUTPUT.PUT_LINE('Average Salary: RWF ' || TO_CHAR(v_avg_salary, 'FM999,999,999,999.00'));
    DBMS_OUTPUT.PUT_LINE('High Earners (>75k): ' || v_highest_earner);
    DBMS_OUTPUT.PUT_LINE('Low Earners (<65k): ' || v_Low_earner);
    DBMS_OUTPUT.PUT_LINE('Highest Paid: ' || v_highest_paid || ' - RWF ' || TO_CHAR(v_max_paid, 'FM999,999,999,999'));
    DBMS_OUTPUT.PUT_LINE('==========================================');

END;

-- ================================================
-- TASK E3:  FOR Loop - Academic Performance Table
-- Student: HIRWA Joshua | ID: 28324
-- ================================================



declare
v_first_name students.FIRST_NAME%TYPE;
v_last_name students.LAST_NAME%TYPE;
v_gpa students.GPA%TYPE;
v_status varchar2(50);
v_enroll number;
v_label_gpa varchar2(50);
v_summa number :=0;
v_magna number :=0;
v_cum number :=0;
v_sat number :=0;
v_prob number :=0;
v_load_label varchar2(50);
v_total_printed number :=0;



begin

FOR v_id in 1001..1010 LOOP
 BEGIN
    SELECT first_name, last_name, gpa
    INTO v_first_name, v_last_name, v_gpa
    FROM students
    Where student_id = v_id;

    SELECT COUNT(*) 
    INTO v_enroll
    FROM ENROLLMENTS
    WHERE student_id=v_id;

    CASE
        WHEN v_gpa >=3.9 THEN
            v_label_gpa :='Summa Cum Laude';
            v_summa := v_summa+1;
        WHEN v_gpa >= 3.7 THEN
            v_label_gpa :='Magna Cum Laude';
            v_magna := v_magna+1;
        WHEN v_gpa >= 3.5 THEN
            v_label_gpa :='Cum Laude';
            v_cum:=v_cum+1;
        WHEN v_gpa >=3.0 THEN
             v_label_gpa :='Satisfactory';
             v_sat:=v_sat+1;
         else
         v_label_gpa := 'Probation';
         v_prob:=v_prob+1;            

    END CASE;   

   CASE
    WHEN v_enroll <= 1 THEN 
     v_load_label := 'Under-enrolled';
   WHEN v_enroll >= 2 AND v_enroll <= 3 THEN 
    v_load_label := 'Normal Load';
    WHEN v_enroll >= 4 THEN 
     v_load_label := 'Full Load';
    END CASE;

DBMS_OUTPUT.PUT_LINE('ID:' || v_id || ' | ' || v_first_name || ' ' || v_last_name || 
                                 ' | GPA:' || v_gpa || ' | ' || v_label_gpa || ' | ' || v_load_label);

v_total_printed := v_total_printed + 1;

   EXCEPTION
    WHEN NO_DATA_FOUND THEN
  NULL;

END;
END LOOP;

    DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    DBMS_OUTPUT.PUT_LINE('Total Students Printed: ' || v_total_printed);
    DBMS_OUTPUT.PUT_LINE('Summa Cum Laude: ' || v_summa);
    DBMS_OUTPUT.PUT_LINE('Magna Cum Laude: ' || v_magna);
    DBMS_OUTPUT.PUT_LINE('Cum Laude: ' || v_cum);
    DBMS_OUTPUT.PUT_LINE('Satisfactory: ' || v_sat);
    DBMS_OUTPUT.PUT_LINE('Probation: ' || v_prob);





END;



-- ================================================
-- TASK F:  COMBINED CHALLENGE - Student Performance and Salary Report
-- Student: HIRWA Joshua | ID: 28324
-- ================================================
SET SERVEROUTPUT ON;

DECLARE
    v_emp               employees%ROWTYPE;
    v_years_service     NUMBER;
    v_service_status    VARCHAR2(50);
    v_pay_grade         NUMBER(1);
    v_raise_status      VARCHAR2(50);
    v_proposed_salary   NUMBER(10, 2);
    v_colleagues_count    NUMBER := 0;
    v_dept_highest_salary NUMBER(10, 2) := 0;
    v_earn_more_count     NUMBER := 0;
BEGIN
    SELECT * 
    INTO v_emp 
    FROM employees 
    WHERE employee_id = 5;

    v_years_service := MONTHS_BETWEEN(SYSDATE, v_emp.hire_date) / 12;

    IF v_years_service < 2 THEN
        v_service_status := 'Probationary';
    ELSIF v_years_service <= 5 THEN
        v_service_status := 'Confirmed';
    ELSE
        v_service_status := 'Senior Staff';
    END IF;

    v_pay_grade := CASE
        WHEN v_emp.salary <= 50000 THEN 1
        WHEN v_emp.salary <= 70000 THEN 2
        WHEN v_emp.salary <= 90000 THEN 3
        WHEN v_emp.salary <= 110000 THEN 4
        ELSE 5
    END;

    IF v_years_service > 3 AND v_emp.salary < 85000 THEN
        v_raise_status := 'Raise recommended';
        v_proposed_salary := v_emp.salary * 1.10;
    ELSE
        v_raise_status := 'No raise due';
        v_proposed_salary := v_emp.salary;
    END IF;

    FOR r_colleague IN (SELECT * FROM employees WHERE department = v_emp.department) LOOP
        IF r_colleague.employee_id <> v_emp.employee_id THEN
            v_colleagues_count := v_colleagues_count + 1;
        END IF;

        IF r_colleague.salary > v_dept_highest_salary THEN
            v_dept_highest_salary := r_colleague.salary;
        END IF;

        IF r_colleague.employee_id <> v_emp.employee_id AND r_colleague.salary > v_emp.salary THEN
            v_earn_more_count := v_earn_more_count + 1;
        END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('EMPLOYEE PROFILE REPORT');
    DBMS_OUTPUT.PUT_LINE('AUCA Staff Records System');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('Employee: ' || v_emp.first_name || ' ' || v_emp.last_name || ' (ID: ' || v_emp.employee_id || ')');
    DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
    DBMS_OUTPUT.PUT_LINE('Job Title: ' || v_emp.job_title);
    DBMS_OUTPUT.PUT_LINE('Hire Date: ' || TO_CHAR(v_emp.hire_date, 'DD-MON-YY') || ' Years of Service: ' || TO_CHAR(v_years_service, '99.9'));
    DBMS_OUTPUT.PUT_LINE('Service Status: ' || v_service_status);
    DBMS_OUTPUT.PUT_LINE('Salary: RWF ' || TO_CHAR(v_emp.salary, '999,999') || ' | Pay Grade: ' || v_pay_grade);
    DBMS_OUTPUT.PUT_LINE('Raise Status: ' || v_raise_status);
    DBMS_OUTPUT.PUT_LINE('Proposed Salary: RWF ' || TO_CHAR(v_proposed_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Dept. Colleagues: ' || v_colleagues_count);
    DBMS_OUTPUT.PUT_LINE('Dept. Highest Salary: RWF ' || TO_CHAR(v_dept_highest_salary, '999,999'));
    DBMS_OUTPUT.PUT_LINE('Colleagues Earning More: ' || v_earn_more_count);
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/



-- ================================================
-- TASK G:  SQL
-- Student: HIRWA Joshua | ID: 28324
-- ================================================


SELECT 
    COUNT(*) AS total_employees,
    SUM(salary) AS total_salary_bill,
    ROUND(AVG(salary), 2) AS average_salary,
    SUM(CASE WHEN salary > 75000 THEN 1 ELSE 0 END) AS high_earners,
    SUM(CASE WHEN salary < 65000 THEN 1 ELSE 0 END) AS low_earners,
    MAX(first_name || ' ' || last_name) KEEP (DENSE_RANK FIRST ORDER BY salary DESC) AS highest_paid_name,
    MAX(salary) AS highest_paid_salary
FROM employees
WHERE department = 'Computer Science';