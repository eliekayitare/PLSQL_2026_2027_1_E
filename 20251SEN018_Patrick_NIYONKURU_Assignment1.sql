A1: List of all students with GPA of 3.5 or higher.

SELECT first_name,last_name,email FROM STUDENTS WHERE gpa >= 3.5 ORDER BY gpa DESC;

A2: List of all courses in the 'computer science' department that carry 4 credits

SELECT course_name,course_code,instructor FROM COURSES WHERE department = 'Computer Science' AND credits = 4;

A3: Using case ,produce a report of every student's name and new column standing that shows 'Honors' for GPA>=3.7,'Good' for GPA between 3.0 and 3.69,and 'probation' for anything below 3.0

SELECT first_name||' '||last_name AS "student's name", CASE WHEN gpa >= 3.7 THEN 'Honors' WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'Good' ELSE 'Probation' END AS standing FROM STUDENTS;


A4: List of all students whose email domain is email.com and who enrolled on or after 1-JAN-2024.
SELECT first_name||' '||last_name AS student_name,enrollment_date FROM STUDENTS WHERE email LIKE'%@email.com' AND enrollment_date >=DATE '2024-01-01' ORDER BY enrollment_date;


SECTION B: Aggregation and grouping

B1: Show the department name and average salary of its employees,rounded to 2decimal places.

SELECT department AS department_name,round(avg(salary),2) AS avg_salary FROM EMPLOYEES GROUP BY department ORDER BY avg_salary DESC;

B2: Show each course's course name and number of students enrolled in it including courses with zero enrollment

SELECT c.course_name,COUNT(e.enrollment_id) AS enrollment_count FROM COURSES c LEFT JOIN ENROLLMENTS e ON c.course_id = e.course_id GROUP BY c.course_name ORDER BY enrollment_count DESC;

B3: COURSES THAT HAVE MORE THAN 5 ENROLLMENTS

SELECT c.course_name,COUNT(e.enrollment_id) AS enrollment_count FROM COURSES c LEFT JOIN ENROLLMENTS e ON c.course_id = e.course_id GROUP BY c.course_name HAVING COUNT(e.enrollment_id)>5;

B4: STUDENTS AND THEIR AVERAGE SCORE WITH ATLEAST ONE ENROLLMENT 

SELECT s.first_name ||' '||s.last_name AS "student's full name",round(avg(e.score),1) AS average_score FROM STUDENTS s JOIN ENROLLMENTS e ON s.student_id = e.student_id GROUP BY s.first_name,s.last_name HAVING round(avg(e.score),1)is NOT NULL;
 
 B5: THE HIGHEST,LOWEST AND AVERAGE GPA ACROSS ALL STUDENTS
 
 SELECT MAX(gpa) AS "Highest",MIN(gpa) AS "Lowest",avg(gpa) AS "Average gpa" FROM STUDENTS;
 
 SECTION C : JOINS
 
 C1: LIST EACH ENROLLMENT
 
 SELECT S.first_name||' '||s.last_name AS "Student's full name",c.course_name AS "course name",e.grade AS "grade" FROM STUDENTS s INNER JOIN ENROLLMENTS e ON s.student_id = e.student_id INNER JOIN COURSES c ON c.course_id = e.course_id;
 
 C2: LIST COURSE AND DEPARTMENT'S BUDGET 
 
 SELECT c.course_name,d.budget AS "department's budget",c.department FROM COURSES c LEFT JOIN DEPARTMENTS d ON c.department = d.department_name;
 
 C3:LIST EMPLOYEES NAME AND MANAGERS NAME
 
 SELECT e.first_name||' '||e.last_name AS employee_name,NVL(s.first_name||' '||s.last_name,'No manager')AS manager_name FROM EMPLOYEES e LEFT JOIN EMPLOYEES s ON e.manager_id = s.employee_id;
 
C4: LIST ALL STUDENTS WHO HAVE NO ENROLLMENTS AT ALL

SELECT s.first_name||' '||s.last_name AS student_name FROM STUDENTS s LEFT JOIN ENROLLMENTS e ON s.student_id = e.student_id WHERE e.student_id is NULL;

C5: LIST EVERY DEPARTMENT ALONG WITH THE NAME OF ITS MANAGER AND THE NUMBER OF EMPLOYEES IN THAT DEPARTMENT 

SELECT d.department_name,s.first_name||' '||s.last_name AS manager_name,COUNT(e.employee_id) AS total_employee FROM departments d LEFT JOIN employees s ON d.manager_id=s.employee_id LEFT JOIN employees e ON d.department_name=e.department GROUP BY s.first_name,s.last_name,d.department_name;

SECTION D: Subqueries.

D1: LIST THE NAMES OF STUDENTS WHO ARE ENROLLED IN "PL/SQL PROGRAMMING 
SELECT first_name||' '||last_name AS student_name FROM STUDENTS WHERE student_id IN(SELECT student_id FROM ENROLLMENTS WHERE course_id=(SELECT course_id FROM COURSES WHERE course_code='CS202'));

D2:LIST COURSES WHOSE AVERAGE ENROLLMENT SCORE IS ABOVE THE AVERAGE SCORE ACROSS ALL ENROLLMENTS

SELECT course_name FROM COURSES WHERE course_id IN(SELECT course_id FROM ENROLLMENTS GROUP BY course_id HAVING avg(score)>(SELECT avg(score) FROM ENROLLMENTS));

D3:EMPLOYEES WITH THE HIGHEST SALARY IN THEIR OWN DEPARTMENT

SELECT a.first_name||' '||a.last_name AS employee_name,a.salary FROM employees a WHERE salary=(SELECT MAX(salary) FROM EMPLOYEES p WHERE p.department=a.department);

D4: COURSES WITH NO ENROLLMENT
SELECT course_name FROM COURSES WHERE course_id IN(SELECT course_id FROM ENROLLMENTS WHERE enrollment_id IS NULL);

SECTION E:DATA DEFINITION & MANIPULATION

E1:ADDING COLUMN 

ALTER TABLE STUDENTS ADD advisor_id NUMBER REFERENCES employees(employee_id);

E2:UPDATE THE SALARY OF EVERY EMPLOYEE ADD 5% IN ENGINEERING

UPDATE EMPLOYEES SET salary = (salary+salary*0.5) WHERE department='Engineering';

E3: USING DELETE COMMAND

SELECT * FROM ENROLLMENTS WHERE status = 'Active' AND grade= 'C' AND score < 73;
DELETE FROM ENROLLMENTS WHERE status='Active' AND grade='C' AND score<73;

E4: CREATING  VIEW 
CREATE VIEW honor_roll AS SELECT first_name||' '||last_name AS full_name,gpa,enrollment_date FROM STUDENTS WHERE gpa>=3.7 ORDER BY gpa DESC;
SELECT * FROM Honor_roll;

SECTION F: BONUS 

SELECT first_name||' '||last_name AS student_name,enrollment_date,gpa,DENSE_RANK()OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank FROM STUDENTS;




