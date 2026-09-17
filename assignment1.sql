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

    