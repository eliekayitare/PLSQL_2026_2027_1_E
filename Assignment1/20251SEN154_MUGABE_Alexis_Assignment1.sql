                                             --SECTION A





--List the first name, last name, and email of all students with a GPA of 3.5 or higher, ordered from highest to lowest GPA.
SELECT first_name, last_name, email FROM students WHERE gpa >= 3.5 ORDER BY gpa DESC;

--List all courses in the "Computer Science" department that carry 4 credits, showing course name, course code, and instructor. 
SELECT course_name, course_code, instructor FROM courses WHERE department = 'Computer Science' AND credits = 4;

--Using CASE, produce a report of every student's name and a new column standing that shows 'Honors' for GPA ≥ 3.7, 'Good' for GPA between 3.0 and 3.69, and 'Probation' for anything below 3.0. 
SELECT first_name || ' ' || last_name AS student_name,
CASE 
    WHEN gpa >= 3.7 THEN 'Honors'
    WHEN gpa >= 3.0 THEN 'Good'
    ELSE 'Probation'
    END AS standing
FROM students;

--List all students whose email domain is email.com and who enrolled on or after 1JAN-2024, showing name and enrollment date, sorted by enrollment date. (Use enrollment_date from STUDENTS, not ENROLLMENTS.) 
SELECT first_name || ' ' || last_name AS student_name, enrollment_date FROM students WHERE email LIKE '%@email.com' AND enrollment_date >= DATE '2024-01-01' ORDER BY enrollment_date ASC;

                                                      --SECTION B


                                                      

                                                      --SECTION C
