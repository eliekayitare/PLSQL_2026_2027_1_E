-- SECTION A
-------------- first query


SELECT FIRST_NAME,LAST_NAME,EMAIL
FROM STUDENTS
WHERE GPA>=3.5
ORDER BY GPA DESC

-------------- second query


SELECT COURSE_NAME,COURSE_CODE,INSTRUCTOR
FROM COURSES
WHERE LOWER(TRIM(DEPARTMENT))='computer science'
AND CREDITS=4;


-------------- third query


SELECT FIRST_NAME, LAST_NAME,
CASE
WHEN GPA >=3.7 THEN
'Honors'
WHEN GPa >=3.0 THEN
'Good'
ELSE'Probation'
END AS STANDING
FROM STUDENTS;


--------------- fourthy query


SELECT FIRST_NAME, LAST_NAME,EMAIL,ENROLLMENT_DATE
FROM STUDENTS 
WHERE EMAIL LIKE '%@email.com'
AND ENROLLMENT_DATE >= DATE 
'2024-01-01'
ORDER BY ENROLLMENT_DATE;

------------- fifthy query


SELECT DEPARTMENT, AVG(SALARY) AS 
AVERAGE_SALARY
FROM EMPLOYEES
GROUP BY DEPARTMENT;


-- SEECTION B

------------- first query

SELECT C.COURSE_NAME,
COUNT(E.STUDENT_ID) AS
ENROLLMENT_COUNT
FROM COURSES C
LEFT JOIN ENROLLMENTS E
ON C.COURSE_ID=E.COURSE_ID
GROUP BY C.COURSE_NAME;


------------ second query

SELECT C.COURSE_NAME, COUNT(E.STUDENT_ID) AS ENROLLMENT_COUNT
FROM COURSES C
LEFT JOIN ENROLLMENTS E
ON C.COURSE_ID = E.COURSE_ID
GROUP BY C.COURSE_NAME
HAVING COUNT(E.STUDENT_ID) > 5

----------- third query

SELECT STUDENT_ID, AVG(SCORE) AS AVERAGE_SCORE
FROM ENROLLMENTS
WHERE SCORE IS NOT NULL
GROUP BY STUDENT_ID

------------ fourthy query

SELECT MAX(GPA) AS MAX_GPA,
MIN(GPA) AS MIN_GPA,
AVG(GPA) AS AVERAGE_GPA
FROM STUDENTS;

-- SECTION C

------------ first query


SELECT S.FIRST_NAME,
S.LAST_NAME,
C.COURSE_NAME,
E.SCORE,
E.GRADE
FROM STUDENTS S
INNER JOIN ENROLLMENTS E
ON S.STUDENT_ID=E.STUDENT_ID
INNER JOIN COURSES C
ON E.COURSE_ID = C.COURSE_ID;

----------- second quey

SELECT C.COURSE_NAME,
       C.COURSE_CODE,
       D.DEPARTMENT_NAME
FROM COURSES C
LEFT JOIN DEPARTMENTS D
    ON C.DEPARTMENT = D.DEPARTMENT_NAME;
    
    
---------- third query

SELECT E.FIRST_NAME AS EMPLOYEE_FIRST_NAME,
       E.LAST_NAME AS EMPLOYEE_LAST_NAME,
       CASE
           WHEN M.FIRST_NAME IS NULL THEN 'No Manager'
           ELSE M.FIRST_NAME || ' ' || M.LAST_NAME
       END AS MANAGER_NAME
FROM EMPLOYEES E
LEFT JOIN EMPLOYEES M
    ON E.MANAGER_ID = M.EMPLOYEE_ID;
    
    
---------- fourthy query

SELECT E.FIRST_NAME AS EMPLOYEE_FIRST_NAME,
       E.LAST_NAME AS EMPLOYEE_LAST_NAME,
       CASE
           WHEN M.FIRST_NAME IS NULL THEN 'No Manager'
           ELSE M.FIRST_NAME || ' ' || M.LAST_NAME
       END AS MANAGER_NAME
FROM EMPLOYEES E
LEFT JOIN EMPLOYEES M
    ON E.MANAGER_ID = M.EMPLOYEE_ID;
    
    
---------- fifthy query


   SELECT D.DEPARTMENT_NAME,
       D.MANAGER_ID,
       COUNT(E.EMPLOYEE_ID) AS EMPLOYEE_COUNT
FROM DEPARTMENTS D
LEFT JOIN EMPLOYEES E
    ON D.DEPARTMENT_NAME = E.DEPARTMENT
GROUP BY D.DEPARTMENT_NAME, D.MANAGER_ID;


-- SECTION D


-------- first query

select first_name|| ' '|| last_name as Students_Names
     from students 
     where student_id IN (
     select student_id from courses
     where course_code='CS202');

--------- second query


select c.course_name from courses c
    where( 
            select avg(e.score) from enrollments e
                    where e.course_id = c.course_id
            ) 
            > 
            ( SELECT AVG(score) FROM Enrollments);
            
            
---------- third query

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
    

---------- fourthy query




-- SECTION E

--------- first query

ALTER TABLE Students
ADD (
    advisor_id NUMBER,
    CONSTRAINT fk_employee FOREIGN KEY (advisor_id) REFERENCES Employees(employee_id)
);

---------Update salary column from employees table by 5% to engineering department

Update employees
    set salary = salary + salary * 0.05 where department  ='Engineering';

---------delete cmd used to remove all info in enrollments table where status is active, score is below 73 and grade c



------- second query


SELECT * from enrollments 
    where status = 'Active'
            AND grade ='C' 
            AND score < 73;
DELETE FROM Enrollments
        where status = 'Active'
            AND grade ='C'
            AND score < 73;
            
------ third query

select first_name ||' '|| last_name AS Full_name, gpa, enrollment_date from students
     where gpa >=3.7
     ORDER BY gpa DESC;
CREATE VIEW honor_roll AS
            select first_name ||' '|| last_name AS Full_name, gpa, enrollment_date from students
     where gpa >=3.7
     ORDER BY gpa DESC;
    
select * from honor_roll;



-- SECTION F( BONUS)


SELECT first_name || ' ' || last_name AS student_name,
    enrollment_date,gpa,
    RANK() OVER (
                PARTITION BY enrollment_date
                ORDER BY gpa DESC
                ) AS gpa_rank
            FROM Students
        ORDER BY enrollment_date, gpa_rank;


    
 
