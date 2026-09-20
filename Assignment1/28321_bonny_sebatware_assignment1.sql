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



