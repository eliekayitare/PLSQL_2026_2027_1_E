--=============================================================
--      SECTION A: Filtering,Sorting and Expressions
--=============================================================

--A1: FIRST NAME, LAST NAME AND EMAIL FOR ALL STUDENTS WITH A GPA OF 3.5 OR HIGHER ORDERD FROM THE HIGHEST TO LOWEST GPS
SELECT FIRST_NAME, LAST_NAME, EMAIL 
FROM STUDENTS
WHERE GPA >=3.5
ORDER BY GPA DESC;

--A2: Listing all courses in the "Computer Science" department that carry 4 credits
SELECT COURSE_NAME,COURSE_CODE,INSTRUCTOR
FROM COURSES
WHERE DEPARTMENT='Computer Science' AND CREDITS=4;

--A3: Using Case to Produce a report of every Student's name and a new Column Standing
-- Criteria: GPA >=3.7 'Honors', GPA>=3.0 AND GPA <3.7 'Good', GPA <3.0 'Probation'
SELECT FIRST_NAME || ' ' || LAST_NAME AS STUDENT_NAMES,
CASE
    WHEN GPA>=3.7 Then 'Honors'
    WHEN GPA>=3.0 AND GPA<3.7 Then  'Good'
    ELSE 'Probation'
END AS STANDING
FROM STUDENTS;

--A4: Listing Name ,enrollment date of all students whose email domain is email.com and who enrolled on or after 1-JAN-2024 sorted by enrollment date.
-- NB: Use enrollment_date from students, not Enrollments.

SELECT FIRST_NAME || ' ' || LAST_NAME AS STUDENT_NAMES,ENROLLMENT_DATE
FROM STUDENTS

WHERE  email like '%@email.com' and ENROLLMENT_DATE >= TO_DATE('01-JAN-24','DD-MON-YY')
ORDER BY ENROLLMENT_DATE;

--=============================================================================================
-- SECTION B: AGGREGATION AND GROUPING
--=============================================================================================

--B1: For each department, show the department name and average salary of its employees, rounded to 2 decimal. Order by average salary Descending.

SELECT d.DEPARTMENT_NAME,ROUND(AVG(e.SALARY),2) AS AVERAGE_SALARY FROM DEPARTMENTS d
LEFT JOIN EMPLOYEES e ON e.DEPARTMENT=d.DEPARTMENT_NAME
GROUP BY d.DEPARTMENT_NAME
ORDER BY AVERAGE_SALARY DESC;


--B2: Show each Course's name and how many students are enrolled in it. 
-- Count of rows in ENROLLMENTS Per course_id), Including courses with Zero enrollements.
-- Order by enrollment count Descending. 

SELECT c.COURSE_NAME, COUNT(e.COURSE_ID) AS Total_students   FROM ENROLLMENTS e
RIGHT JOIN COURSES c ON e.COURSE_ID=c.COURSE_ID
GROUP BY c.COURSE_NAME
ORDER BY Total_students DESC;

--B3: Using HAVING, list only the courses that have more than 5 enrollements.

SELECT c.COURSE_NAME,COUNT(en.STUDENT_ID) AS Total_Students FROM COURSES c
LEFT JOIN ENROLLMENTS en ON c.COURSE_ID = en.COURSE_ID 
GROUP BY c.COURSE_NAME
HAVING COUNT(en.STUDENT_ID) > 5;

--B4: For Each Student, Show Their Full Name and their Average Score across all thier enrollements.
-- NB: Include students who have at least one enrollment with a non-NULL score. Round the avergae to 1 Decimal.

SELECT s.FIRST_NAME || ' ' || s.LAST_NAME AS Full_names,ROUND(AVG(e.SCORE),1) AS Average_Score FROM STUDENTS s
JOIN ENROLLMENTS e ON s.STUDENT_ID=e.STUDENT_ID
GROUP BY s.STUDENT_ID, s.FIRST_NAME, s.LAST_NAME
HAVING COUNT(e.SCORE)>0;

--B5: Find the highest, lowest, and average GPA across all students in a single query, each in its own labeled column.

SELECT MAX(GPA) as Highest_Gpa, MIN(GPA) as Lowest_Gpa, AVG(GPA) as Average_Gpa
FROM STUDENTS;

--==============================================================================================
-- SECTION C: JOINS
--==============================================================================================

-- C1: List each enrollment as: student full name, course name, and grade. For all enrollments, using an inner join across the three relevant tables.

SELECT s.first_name || ' ' || s.last_name AS student_name,
       c.course_name,
       e.grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id;

--C2: List every course together with the department's budget for the department that offers it (match on courses.department to departments.department_name). Include courses even if no matching department budget is found.

SELECT c.course_name, 
       c.department, 
       d.budget
FROM courses c
LEFT JOIN departments d ON c.department = d.department_name;

--C3: Using a self-join on EMPLOYEES, list every employee's name next to their manager's name. For employees with no manager, show 'No Manager' instead of NULL.

SELECT e.first_name || ' ' || e.last_name AS employee_name, 
    CASE 
        WHEN e.manager_id IS NULL THEN 'No Manager'
        ELSE m.first_name || ' ' || m.last_name
    END AS manager_name 
FROM employees e 
LEFT JOIN employees m ON e.manager_id = m.employee_id;

--C4: List all students who have no enrollments at all (use a JOIN and filter for the missing side; do not use a subquery here).

SELECT s.FIRST_NAME || ' ' || s.LAST_NAME as STUDENT_NAME 
FROM STUDENTS s
LEFT JOIN ENROLLMENTS e ON s.STUDENT_ID= e.STUDENT_ID
WHERE e.STUDENT_ID IS NULL;

-- C5: List every department along with the name of its manager (join DEPARTMENTS.manager_id to EMPLOYEES.employee_id), and the number of employees in that department (from EMPLOYEES.department matching by name). One row per department.

SELECT d.department_name,m.first_name || ' ' || m.last_name AS manager_name,COUNT(e.employee_id) AS Total_Employees
FROM departments d
LEFT JOIN employees m ON d.manager_id = m.employee_id
LEFT JOIN employees e ON d.department_name = e.department
GROUP BY d.department_name, m.first_name, m.last_name;

--===============================================================================================
-- SECTION D: SUBQUERIES
--===============================================================================================

--D1: Using a subquery (not a join), list the names of students who are enrolled in "PL/SQL Programming" (course code CS202).

SELECT FIRST_NAME ||' ' || LAST_NAME AS Full_name from STUDENTS
WHERE STUDENT_ID IN(
SELECT STUDENT_ID FROM ENROLLMENTS 
WHERE COURSE_ID IN(
SELECT COURSE_ID FROM COURSES 
WHERE COURSE_CODE = 'CS202'));

-- D2: Using a correlated subquery, list every course whose average enrollment score is above the overall average score across all enrollments.

SELECT c.course_name
FROM courses c
WHERE (
    SELECT AVG(e.score)
    FROM enrollments e
    WHERE e.course_id = c.course_id
) > (
    SELECT AVG(score)
    FROM enrollments
);

-- D3: Find the employee(s) with the highest salary in their own department, using a correlated subquery (i.e., the employee's salary equals the max salary among employees in the same department).

SELECT e1.first_name || ' ' || e1.last_name AS employee_name, 
       e1.department, 
       e1.salary
FROM employees e1
WHERE e1.salary = (
    SELECT MAX(e2.salary)
    FROM employees e2
    WHERE e2.department = e1.department
);

-- D4: Using IN with a subquery, list the names of courses that have never had a single enrollment.

SELECT COURSE_NAME FROM COURSES
WHERE COURSE_ID NOT IN (
    SELECT COURSE_ID FROM ENROLLMENTS
);

--============================================================================================
-- SECTION E: DATA DEFINITION AND MANIPULATION
--============================================================================================

--E1: Add a new column advisor_id NUMBER to the STUDENTS table, referencing employees(employee_id). Write the ALTER TABLE statement (do not just describe it).

ALTER TABLE students 
ADD advisor_id NUMBER REFERENCES employees(employee_id);

--E2: Write an UPDATE statement that raises the salary of every employee in the "Engineering" department by 5%.
UPDATE EMPLOYEES
SET SALARY = SALARY *1.05
WHERE DEPARTMENT= 'Engineering';

--E3: Write a DELETE statement that removes all enrollments with status = 'Active' and a grade of 'C' and a score below 73. Before writing the DELETE, write the equivalent SELECT you used to confirm which rows would be affected (include both in your submission).
--PART 1:
SELECT  * FROM ENROLLMENTS
WHERE STATUS ='Active' AND GRADE='C' AND SCORE<73;

--PART 2:

DELETE   FROM ENROLLMENTS
WHERE STATUS ='Active' AND GRADE='C' AND SCORE<73;


--E4: Create a view called honor_roll that shows the full name, GPA, and enrollment date of every student with a GPA of 3.7 or above, ordered by GPA descending. Then write the single SELECT * FROM honor_roll query that would be used to check it.
--PART 1:
CREATE OR REPLACE VIEW honor_roll AS
SELECT first_name || ' ' || last_name AS full_name, 
       gpa, 
       enrollment_date
FROM students
WHERE gpa >= 3.7
ORDER BY gpa DESC;


--PART 2:
SELECT * FROM honor_roll;


--================================================================================================
-- SECTION F: BONUS
--================================================================================================

--F:Using a window function (RANK() or DENSE_RANK()), rank students by GPA within their own enrollment cohort (group by enrollment_date, treating each distinct date as a cohort). Show student name, enrollment date, GPA, and rank.
SELECT first_name || ' ' || last_name AS student_name,
       enrollment_date,
       gpa,
       RANK() OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank
FROM students;

--==============================================================================================
--                                             END
--==============================================================================================