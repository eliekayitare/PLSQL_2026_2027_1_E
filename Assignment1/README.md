NAMES: HIRWA IMANZI Kelly
ID: 29567
Database Development with PL/SQL assignment README file

Section A: Filtering, Sorting, and Expressions
 A1:High GPA Students
. For the first time I ran this command SELECT first_name, last_name, email 
FROM students 
WHERE gpa >= 3.5 
ORDER BY gpa DESC;
 And I got 25 students who have GPA>= 3.5 and then I used this command SELECT first_name, last_name, email, gpa
FROM   students
WHERE  gpa >= 3.5
ORDER BY gpa DESC; to see every student's GPA and the result is that 5 of them have gpa of 3.9, 5 others have gpa of 3.8, 7 have 3.7 and 4 have 3.6 and 4 have exactly 3.5 gpa which mean out of 25 students 21 have gpa> 3.5 

A2:4-Credit CS Courses
For this I ran SELECT course_name, course_code, instructor 
FROM courses 
WHERE department = 'Computer Science' AND credits = 4;
 And 3 columns were given; course_name, course_code and instructor with 5 courses with their respective instructors and course_codes 

A3:Academic Standing Classification
For this I ran this command SELECT first_name, last_name, 
       CASE 
           WHEN gpa >= 3.7 THEN 'Honors' 
           WHEN gpa >= 3.0 AND gpa < 3.7 THEN 'Good' 
           ELSE 'Probation' 
       END AS standing 
FROM students;
And I got 50 students with 3 columns ; first_name, last_name, and standing and 17 out of 50 students were honors 25 had good and 8 had probation

A4:2024 Enrollments by Email Domain
Filtered for LIKE '%@email.com' and dates >= TO_DATE('2024-01-01'), ordered ascending. Using this command 
SELECT first_name, last_name, enrollment_date 
FROM students 
WHERE email LIKE '%@email.com' 
  AND enrollment_date >= TO_DATE('2024-01-01', 'YYYY-MM-DD') 
ORDER BY enrollment_date ASC;
And it gave out 25 students and 13 of them enrolled on 15 JAN 2024, and 12 enrolled 01 SEP 2024