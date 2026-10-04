--==========================================
--SECTION A:SQL Recap
--Student: IRADUKUNDA Pacifique 29752
--==========================================
--A1.(a) For every department in DEPARTMENTS, show the department name, location,
--number of employees, total salary bill, average salary (rounded to 2 decimal places) and the
--number of courses the department offers. Match EMPLOYEES.department and
--COURSES.department to DEPARTMENTS.department_name. Departments with no
--employees or no courses must still appear, showing 0. Use a LEFT JOIN for the employees
--and a correlated subquery for the course count, and order the result by total salary bill, highest first.

select d.department_name, d.location, count(e.employee_id) as total_employees,
nvl(sum(e.salary), 0) as total_salary_bill, round(avg(e.salary), 2) as average_salary,
(select count(*) from courses c where c.department = d.department_name) as 
number_of_courses from departments d left join employees e on e.department = d.department_name
group by d.department_name, d.location order by total_salary_bill desc;

--A1.(b) Using GROUP BY and HAVING, list only the departments whose total salary bill
--is greater than their budget, showing department name, budget, total salary bill and the amount
--over budget.

select d.department_name, d.budget, sum(e.salary) as total_salary_bill,
sum(e.salary) - d.budget as amount_over_budget from DEPARTMENTS d join employees e
on e.department = d.department_name group by department_name,d.budget having sum(e.salary)> d.budget;

--========================================================
--Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT
--Student: IRADUKUNDA Pacifique ID: 29752
--========================================================

--B1.Write an anonymous block that declares and initializes the following variables, then
--prints all four values in a formatted way:
--• a VARCHAR2(100) variable holding the name of any course from the COURSES table;
--• a NUMBER(1) variable holding a number of credits between 1 and 5;
--• a DATE variable initialized to DATE '2024-09-01';
--• a BOOLEAN variable that is TRUE if the credits are 3 or more and FALSE otherwise.
--DBMS_OUTPUT cannot print a BOOLEAN directly, so convert it to text before printing.

SET SERVEROUTPUT ON;

declare
    v_course_name VARCHAR2(100) :='Data Structures';
    v_credits NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course BOOLEAN;

begin
    -- Determine whether the course is a heavy course
    if v_credits >= 3 then
        v_heavy_course := TRUE;
   else
        v_heavy_course := FALSE;
    end if;

    -- Print the values
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY')
    );

    -- BOOLEAN must be converted to text
    if v_heavy_course then
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
   end if;
end;
/

--B2. Using SELECT INTO and variables declared with %TYPE, fetch the course name,
--instructor, credits and max_students of course_id 110 (Machine Learning) and print them. If the
--course has 25 or fewer seats (max_students), also print 'Limited seats available!'.

set serveroutput on;

declare
    v_course_name   courses.course_name%TYPE;
    v_instructor    courses.instructor%TYPE;
    v_credits       courses.credits%TYPE;
    v_max_students  courses.max_students%TYPE;

begin
    select course_name, instructor, credits, max_students
    into   v_course_name, v_instructor, v_credits, v_max_students
    from courses where course_id = 110;
    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

   if v_max_students <= 25 then
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    end if;
end;
/

--B3. Declare a variable of type employees%ROWTYPE and fetch the full row for
--employee_id 22 (Amy, Full Professor) into it. Print her full name, department, salary and hire year
--(use EXTRACT(YEAR FROM hire_date)). Then calculate and print how many complete years
--she has worked at the university.

SET SERVEROUTPUT ON;

DECLARE
    v_employee employees%ROWTYPE;
    v_years_worked NUMBER;

begin
    select * INTO v_employee from employees where employee_id = 22;

   dbms_output.put_line('Full Name: ' || v_employee.first_name || ' ' || v_employee.last_name);

    dbms_output.put_line('Department: ' || v_employee.department);

    dbms_output.put_line('Salary: ' || v_employee.salary);

    dbms_output.put_line('Hire Year: ' ||EXTRACT(YEAR FROM v_employee.hire_date));
    -- Calculate complete years worked
    v_years_worked := trunc(MONTHS_BETWEEN(SYSDATE, v_employee.hire_date) / 12);

    dbms_output.put_line('Complete Years Worked: ' || v_years_worked);
end;
/

