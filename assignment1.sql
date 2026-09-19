------------first query
select first_name,last_name, email,gpa from students where gpa>=3.5 ORDER BY gpa DESC;


-------second query

select course_name, Course_code, instructor from courses 
where department = 'Computer Science' AND credits =4;

-------third query

select first_name||' '|| last_name AS Student_Names,
CASE
    WHEN gpa >= 3.7 THEN 'HONOR'
    WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'GOOD'
    ELSE 'PROBATION'
    END AS Student_Status
from Students;

-------fourth query
SELECT FIRST_NAME||''|| LAST_NAME AS StudentName, enrollment_date
from Students
WHERE 
    email LIKE '%@email.com'
    AND enrollment_date >= TO_DATE('01-JAN-2024', 'DD-MON-YYYY')
ORDER BY 
    enrollment_date ASC;
    
------Question 2 about Aggregation and Grouping

----- first query

select department, ROUND(avg(salary),2) AS AverageSalary from employees
GROUP BY Department
ORDER BY Averagesalary DESC


----- second query

select c.course_name, COUNT(e.course_id) AS StudentEnrolled from Courses c
    LEFT JOIN 
        enrollments e ON c.course_id = e.course_id
    GROUP BY  
        c.course_id, c.course_name
    ORDER BY 
        StudentEnrolled DESC

----- Third query about HAVING FUNCTION

select c.course_name, COUNT(e.course_id) AS StudentEnrolled  from Courses c
    JOIN 
        enrollments e ON c.course_id = e.course_id
    GROUP BY  
         c.course_name
    HAVING  
        COUNT(e.course_id) > 5


----- FOURT Query 
SELECT 
    s.first_name ||' '|| s.last_name AS Full_name, 
    ROUND(AVG(e.score), 1) AS AverageScore
FROM Students s
JOIN Enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY 
    s.student_id,
    s.first_name ||' '|| s.last_name;
    

------------firth query about aggregate function 
select max(gpa) as Highest_GPA, min(gpa) as Lowest_GPA, avg(gpa) AS Average_GPA
from Students;



------question 3/ section C about joins
--- first query to join three tables: Students, enrollments and course to show up student's names, course's name and grade

select s.first_name ||' '|| s.last_name AS Full_name, c.course_name, e.grade from Students s
INNER JOIN Enrollments e ON s.student_id = e.student_id
INNER JOIN Courses c ON e.course_id = c.course_id
GROUP BY s.student_id, s.first_name ||' '|| s.last_name, c.course_name, e.grade;

--- second query to join two tables: Departments and courses to show up courses with badget
select c.course_name, c.department, d.budget from courses c
RIGHT JOIN departments d ON c.department = d.department_name
GROUP BY c.course_name, c.department, d.budget;

--- third query to self-join to report employee-names with their managers and replace null to "no manager"

select e.first_name || ' ' || e.last_name AS Employee_names, 
    NVL(m.first_name, 'No Manager') AS manager_name
    from employees e
    LEFT JOIN employees m ON e.manager_id = m.employee_id
    ORDER BY e.employee_id;

--- fourth query to join and filter to report student have no enrollment


SELECT s.first_name||' '|| s.last_name As STUDENT_NAME, s.student_id,
    FROM Students s
    LEFT JOIN Enrollments e ON s.student_id = e.student_id
    WHERE e.student_id IS NULL;

--- firth query to join departments table to employees table 

select  d.department_name, m.first_name AS manager_name,
        COUNT(e.employee_id) AS employee_number
        FROM Departments d
        LEFT JOIN Employees m ON d.manager_id = m.employee_id
        LEFT JOIN Employees e ON d.department_name = e.department
        GROUP BY d.department_name, m.first_name
        ORDER BY d.department_name;
-------------- section d about sebqueries ----------
--- subquery that display the names of students enrolled in pl/sql programming
select first_name|| ' '|| last_name as Students_Names
     from students 
     where student_id IN (
     select student_id from courses
     where course_code='CS202'
);

-- subquery returns every course whose average enrollment score is above the overall average score across all enrollments. 

select c.course_name from courses c
    where( 
            select avg(e.score) from enrollments e
                    where e.course_id = c.course_id
            ) 
            > 
            ( SELECT AVG(score) FROM Enrollments);
    
----subquery that returns employees with salary equals the max salary among employees in the same department

SELECT e.first_name, e.department, e.salary
    FROM employees e
    WHERE e.salary = (
    SELECT MAX(e1.salary)
    FROM employees e1
    WHERE e1.department = e.department
);

---- subquery display course's name have no single enrollment

select course_name from courses 
    where 
    course_id NOT IN (SELECT course_id from Enrollments );

----- sub question E on data definition and manupilation 
---------add column adviser_id to students table referenced to employee_id

ALTER TABLE Students
ADD (
    advisor_id NUMBER,
    CONSTRAINT fk_employee FOREIGN KEY (advisor_id) REFERENCES Employees(employee_id)
);

---------Update salary column from employees table by 5% to engineering department

Update employees
    set salary = salary + salary * 0.05 where department  ='Engineering';

---------delete cmd used to remove all info in enrollments table where status is active, score is below 73 and grade c

SELECT * from enrollments 
    where status = 'Active'
            AND grade ='C' 
            AND score < 73;
DELETE FROM Enrollments
        where status = 'Active'
            AND grade ='C'
            AND score < 73;
            
            
----creating VIEW and use it

select first_name ||' '|| last_name AS Full_name, gpa, enrollment_date from students
     where gpa >=3.7
     ORDER BY gpa DESC;
CREATE VIEW honor_roll AS
            select first_name ||' '|| last_name AS Full_name, gpa, enrollment_date from students
     where gpa >=3.7
     ORDER BY gpa DESC;
    
select * from honor_roll;

-----EXTRA question, writting query by using RANK() or DENSE_RANK()) function

SELECT first_name || ' ' || last_name AS student_name,
    enrollment_date,gpa,
    RANK() OVER (
                PARTITION BY enrollment_date
                ORDER BY gpa DESC
                ) AS gpa_rank
            FROM Students
        ORDER BY enrollment_date, gpa_rank;


    