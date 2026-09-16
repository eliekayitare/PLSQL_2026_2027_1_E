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
    