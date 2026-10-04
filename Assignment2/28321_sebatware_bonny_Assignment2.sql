--===============================================================================================
-- TASK A1: SQL RECAP
-- Student: SEBATWARE BONNY | ID: 28321
--===============================================================================================

--A1: This question keeps the SQL from Assignment 1 active. Write the two queries below as plain SQL (no PL/SQL).
--(a)For every department in DEPARTMENTS, show the department name, location, number of employees, total salary bill, average salary (rounded to 2 decimal places) and the number of courses the department offers. Match EMPLOYEES.department and COURSES.department to DEPARTMENTS.department_name. Departments with no employees or no courses must still appear, showing 0. Use a LEFT JOIN for the employees and a correlated subquery for the course count, and order the result by total salary bill, highest first.

SELECT departments.department_name, departments.location , count (employees.employee_id) as Number_of_Employees, NVL(sum(employees.salary), 0) as Total_Salary_Bill ,NVL(ROUND(AVG(employees.salary), 2), 0) as Average_Salary,(SELECT COUNT(*) FROM COURSES c WHERE c.DEPARTMENT = departments.DEPARTMENT_NAME) as Total_Courses from departments
left join employees on departments.DEPARTMENT_NAME=employees.DEPARTMENT
Group by departments.department_name, departments.location
Order by total_salary_bill desc;

--(b) Using GROUP BY and HAVING, list only the departments whose total salary bill is greater than their budget, showing department name, budget, total salary bill and the amount over budget.

SELECT departments.department_name,  NVL(sum(employees.salary), 0) as Total_Salary_Bill,departments.budget, (SUM(employees.salary)-departments.budget) AS Amount_over_budget from departments
left join employees on departments.DEPARTMENT_NAME=employees.DEPARTMENT
Group by departments.department_name, departments.budget
HAVING NVL(SUM(employees.salary), 0) > departments.budget
Order by total_salary_bill desc;

--================================================================================================
--TASK B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
--Student: SEBATWARE Bonny | ID: 28321
--================================================================================================
--B1: Write an anonymous block that declares and initializes the following variables, then prints all four values in a formatted way:
-- VARCHAR2(100) variable holding the name of any course from the COURSES table;
--NUMBER(1) variable holding a number of credits between 1 and 5;
--DATE variable initialized to DATE '2024-09-01';
-- BOOLEAN variable that is TRUE if the credits are 3 or more and FALSE otherwise. DBMS_OUTPUT cannot print a BOOLEAN directly, so convert it to text before printing.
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

--B2: Using SELECT INTO and variables declared with %TYPE, fetch the course name, instructor, credits and max_students of course_id 110 (Machine Learning) and print them.
-- If the course has 25 or fewer seats (max_students), also print 'Limited seats available!'.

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

--B3:  Declare a variable of type employees%ROWTYPE 
-- fetch the full row for employee_id 22 (Amy, Full Professor) into it. 
--Print her full name, department, salary and hire year (use EXTRACT(YEAR FROM hire_date)). 
--Then calculate and print how many complete years she has worked at the university.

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

--=================================================================================================
-- TASK C: IF / ELSIF / ELSE Conditions 
-- Student: SEBATWARE Bonny | ID: 28321
--=================================================================================================

--C1:Employee Commission Checker. Fetch employee_id 1 (John Manager). Using IF/ELSIF/ELSE, print exactly one of the following messages:
-- commission_pct IS NOT NULL and salary > 80,000: 'High-value manager with commission'
-- commission_pct IS NOT NULL and salary <= 80,000: 'Manager with commission, standard tier'
-- commission_pct IS NULL and salary > 90,000: 'Senior employee, consider adding a commission incentive'
-- otherwise: 'Standard employee profile'
-- Also print the employee's total potential earnings: salary + (salary * NVL(commission_pct, 0)).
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

--C2: Course Availability Check. Fetch course_id 103 (PL/SQL Programming) and count the students enrolled in it using the ENROLLMENTS table. Then use IF/ELSIF to decide its availability:
-- enrolled < max_students * 0.5: 'Open, plenty of seats available'
-- enrolled between max_students * 0.5 and max_students * 0.8: 'Filling up, limited seats'
-- enrolled above max_students * 0.8 but below max_students: 'Almost full, enroll soon'
-- enrolled >= max_students: 'FULL, enrollment closed'
-- Print the course name, maximum capacity, current enrollment and availability status.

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

--C3 :Student Age Check. Fetch student_id 1020 (Tom Clark) and calculate his age in whole years with TRUNC(MONTHS_BETWEEN(SYSDATE, date_of_birth) / 12). 
--Use IF/ELSIF/ELSE to print 'Minor student, parental consent required' if he is under 18, 'Traditional student age' if he is 18 to 25, and 'Mature student, eligible for the evening program'
--if he is over 25. In a separate IF, add the note 'First-year cohort (2023)' if his enrollment_date is in 2023, and 'Joined in [year]' otherwise.

declare
v_student_first_name students.FIRST_NAME%TYPE;
v_student_last_name students.FIRST_NAME%TYPE;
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