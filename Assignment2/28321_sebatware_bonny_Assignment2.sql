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

