SECTION A : FILTERING,SORTING AND EXPRESSIONS

TASK A1: LIST OF STUDENTS WITH GPA OF 3.5 OR HIGHER ORDERED FROM HIGHEST TO LOWEST.

SELECT first_name AS "First Name",last_name AS "last Name",email,gpa FROM students WHERE gpa>=3.5 ORDER BY gpa DESC;

TASK A2: LIST OF COMPUTER SCIENCE  COURSES CARRYING 4 CREDITS.

SELECT course_name AS "Course Name",course_code AS "Course Code",instructor FROM courses WHERE department='Computer Science' AND credits=4;

TASK A3:USE CASE TO REPORT STUDENT NAME AND ACADEMIC STANDING BASED ON GPA.

SELECT first_name||' '||last_name AS "student's name", CASE WHEN gpa>=3.7 THEN 'Honors' WHEN gpa BETWEEN 3.0 AND 3.69 THEN 'Good' ELSE 'Probation' END AS standing FROM students;

TASK A4:LIST OF ALL STUDENTS WHOSE EMAIL DOMAIN IS EMAIL.COM AND WHO ENROLLED ON OR AFTER 1-JAN-2024.

SELECT first_name||' '||last_name AS "student's name",enrollment_date FROM students WHERE email LIKE'%@email.com' AND enrollment_date>=DATE'2024-01-01' ORDER BY enrollment_date ASC;


SECTION B: AGGREGATION AND GROUPING 

TASK B1: CALCULATING AVERAGE SALARY BY DEPARTMENT ROUNDED TO 2 DECIMAL PLACES.

SELECT department AS "Department Name",round(AVG(salary),2) AS "Average Salary" FROM employees GROUP BY department ORDER BY "Average Salary"DESC;

TASK B2: THE COURSE ENROLLMENT COUNTS INCLUDING COURSES WITH ZERO ENROLLMENTS AND COURSE NAME.

SELECT c.course_name AS"Course Name",COUNT(e.enrollment_id) AS "Enrollment Count" FROM courses c LEFT JOIN enrollments e ON c.course_id=e.course_id GROUP BY c.course_name ORDER BY "Enrollment Count"DESC;

TASKE B3: THE COURSES WITH MORE THAN 5 ENROLLMENTS USING HAVING.

SELECT c.course_name AS"Course Name",COUNT(e.enrollment_id) AS "Enrollment Count" FROM courses c LEFT JOIN enrollments e ON c.course_id=e.course_id GROUP BY c.course_name HAVING COUNT(e.enrollment_id)>5;

TASK B4: STUDENT AVERAGE SCORES FOR NON-NULL ENROLLMENTS.

SELECT s.first_name||' '||s.last_name AS "Student Name",round(AVG(e.score),1) AS "Average Score" FROM students s JOIN enrollments e ON e.student_id=s.student_id GROUP BY s.first_name,s.last_name HAVING round(AVG(e.score),1) IS NOT NULL;

TASK B5: THE AGGREGATE SUMMARY ACROSS ALL STUDENTS.

SELECT MAX(gpa) AS"Highest Gpa",MIN(gpa) AS"Lowest Gpa",AVG(gpa) AS"Average Gpa" FROM students;

SECTION C: JOINS.

TASK C1: INNER JOIN ACROSS STUDENTS,COURSES AND ENROLLMENTS.

SELECT s.first_name||' '||s.last_name AS"Student Name",c.course_name AS"Course Name",e.grade FROM enrollments e INNER JOIN students s ON e.student_id=s.student_id INNER JOIN courses c ON e.course_id=c.course_id;

TASK C2: MATCH COURSE TO DEPARTMENT BUDGET INCLUDING NON-MATCHING COURSES.

SELECT c.course_name AS"Course Name",c.department,d.budget AS"Department Budget" FROM courses c LEFT JOIN departments d ON c.department=d.department_name; 

TASK C3: SELF-JOIN ON EMPLOYEES TO SHOW EMPLOYEE NAME AND MANAGER NAME.

SELECT e.first_name||' '||e.last_name AS"Employee's Name",NVL(m.first_name||' '||m.last_name,'No Manager') AS"Manager's Name" FROM employees e LEFT JOIN employees m ON e.manager_id=m.employee_id;

TASK C4: STUDENTS WITH ZERO ENROLLMENTS USING AN OUTER JOIN FILTER.

SELECT s.first_name||' '||s.last_name AS"Student Name" FROM students s LEFT JOIN enrollments e ON s.student_id=e.student_id WHERE e.enrollment_id IS NULL;

TASK C5: DEPARTMENT MANAGERS AND TOTAL DEPARTMENT EMPLOYEE COUNT.

SELECT d.department_name,m.first_name||' '||m.last_name AS"Manager Name",COUNT(e.employee_id) AS "Total employees" FROM departments d LEFT JOIN employees m ON d.manager_id=m.employee_id LEFT JOIN employees e ON d.department_name=e.department GROUP BY d.department_name,m.first_name,m.last_name;

SECTION D: SUBQUERIES.

TASK D1: NAMES OF STUDENTS ENROLLED IN CS202 USING SUBQUERIES.

SELECT first_name||' '||last_name AS "Student Name" FROM students WHERE student_id IN (SELECT student_id FROM enrollments WHERE course_id IN (SELECT course_id FROM courses WHERE course_code='CS202'));

TASK D2: COURSES WITH AN AVERAGE SCORE ABOVE THE OVERALL ENROLLMENT AVERAGE SCORE.

SELECT course_name AS"Course Name" FROM courses WHERE course_id IN (SELECT course_id FROM enrollments GROUP BY course_id HAVING AVG(score)>(SELECT AVG(score) AS"score" FROM enrollments));

TASK D3: EMPLOYEES WITH THE HIGHEST SALARY IN THEIR DEPARTMENT USING CORRELATED SUBQUERY.

SELECT e.first_name||' '||e.last_name AS"Employee Name",e.salary FROM employees e WHERE e.salary = (SELECT MAX(salary) FROM employees d WHERE d.department=e.department); 

TASK D4: UNENROLLED COURSES USING IN WITH SUBQUERY.

SELECT course_name AS"Course Name" FROM courses WHERE course_id IN (SELECT course_id FROM enrollments WHERE enrollment_id IS NULL);

SECTION E: DATA DEFINITION AND MANIPULATION.

TASK E1: ADD ADVISOR_ID COLUMN WITH FOREIGN KEY REFERENCE.

ALTER TABLE students ADD advisor_id NUMBER REFERENCES employees(employee_id);

TASK E2: INCREASE SALARY BY 5% FOR ALL ENGINEERING DEPARTMENT EMPLOYEES.

UPDATE employees SET salary=salary+((5/100)*salary) WHERE department='Engineering';

TASK E3: VERIFICATION QUERY PRIOR TO DELETION.

SELECT * FROM enrollments WHERE status='Active' AND grade='C' AND score < 73;

E3: EXECUTION OF DELETE STATEMENT 

DELETE FROM enrollments WHERE status='Active' AND grade='C' AND score<73;

TASK E4: CREATE HONOR_ROLL VIEW FOR STUDENTS WITH GPA>=3.7

CREATE VIEW honor_roll AS SELECT first_name||' '||last_name AS"Student Name",gpa,enrollment_date AS"Enrollment Date" FROM students WHERE gpa >= 3.7 ORDER BY gpa DESC;

E4: VERIFICATION QUERY FOR HONOR_ROLL VIEW

SELECT * FROM honor_roll;

SECTION F: BONUS (UP TO 5 PTS EXTRA CREDIT)

TASK F1: RANK STUDENTS BY GPA WITHIN THEIR ENROLLMENT DATE COHORT USING DENSE_RANK()

SELECT first_name||' '||last_name AS"Student Name",enrollment_date AS"Enrollment Date",gpa,DENSE_RANK()OVER (PARTITION BY enrollment_date ORDER BY gpa DESC) AS cohort_rank FROM students;

