/* =========================================================================================
   Student ID   : 20251SEN009
   Student Name : Dufitimana Arsene Johnkelly
   Branch Name  : 20251SEN009_Dufitimana_Arsene_Johnkelly_Assignment1
   Course name: : Database Management System with PL/SQL
========================================================================================= */

-- =========================================================================================
-- SECTION A: Filtering, Sorting, and Expressions.
-- =========================================================================================

/* 
 * Task A1:
 * Requirement: List the first name, last name, and email of all students with a GPA of 3.5 
 *              or higher, ordered from highest to lowest GPA.
 * Logic:
 * - Table: STUDENTS
 * - Filter: WHERE gpa >= 3.5 restricts output to high-achieving students.
 * - Sort: ORDER BY gpa DESC sorts the result set in descending order (highest GPA first).
 * - Projection: Only first_name, last_name, and email are selected as required.
 */
SELECT 
    first_name, 
    last_name, 
    email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;


/* 
 * Task A2:
 * Requirement: List all courses in the "Computer Science" department that carry 4 credits, 
 *              showing course name, course code, and instructor.
 * Logic:
 * - Table: COURSES
 * - Filter: WHERE department = 'Computer Science' AND credits = 4 enforces both criteria.
 * - Projection: course_name, course_code, and instructor.
 */
SELECT 
    course_name, 
    course_code, 
    instructor
FROM courses
WHERE department = 'Computer Science'
  AND credits = 4;


/* 
 * Task A3:
 * Requirement: Using CASE, produce a report of every student's name and a new column 
 *              'standing' that shows 'Honors' for GPA >= 3.7, 'Good' for GPA between 
 *              3.0 and 3.69, and 'Probation' for anything below 3.0.
 * Logic:
 * - Table: STUDENTS
 * - Expression: Evaluated sequentially using a conditional CASE expression:
 *     1. WHEN gpa >= 3.7 THEN 'Honors'
 *     2. WHEN gpa >= 3.0 THEN 'Good' (covers 3.0 to 3.69 because >= 3.7 is caught first)
 *     3. ELSE 'Probation' (covers all GPAs strictly below 3.0)
 * - Projection: Concatenated student name (first_name || ' ' || last_name) and standing.
 */
SELECT 
    first_name || ' ' || last_name AS student_name,
    CASE 
        WHEN gpa >= 3.7 THEN 'Honors'
        WHEN gpa >= 3.0 THEN 'Good'
        ELSE 'Probation'
    END AS standing
FROM students;


/* 
 * Task A4:
 * Requirement: List all students whose email domain is email.com and who enrolled on or 
 *              after 1-JAN-2024, showing name and enrollment date, sorted by enrollment date.
 *              (Use enrollment_date from STUDENTS, not ENROLLMENTS.)
 * Logic:
 * - Table: STUDENTS (using students.enrollment_date as explicitly instructed)
 * - Filter 1: email LIKE '%@email.com' pattern-matches addresses with domain email.com.
 * - Filter 2: enrollment_date >= DATE '2024-01-01' (ANSI standard date literal for NLS independence).
 * - Sort: ORDER BY enrollment_date ASC ensures chronological ordering.
 * - Projection: student_name (concatenated) and enrollment_date.
 */
SELECT 
    first_name || ' ' || last_name AS student_name,
    enrollment_date
FROM students
WHERE email LIKE '%@email.com'
  AND enrollment_date >= DATE '2024-01-01'
ORDER BY enrollment_date ASC;


-- =========================================================================================
-- SECTION B: Aggregation and Grouping (20 Points)
-- =========================================================================================

/* 
 * Task B1:
 * Requirement: For each department, show the department name and the average salary of 
 *              its employees, rounded to 2 decimal places. Order by average salary descending.
 * Logic:
 * - Table: EMPLOYEES
 * - Aggregation: AVG(salary) calculates average salary per department group.
 * - Rounding: ROUND(..., 2) rounds to 2 decimal places.
 * - Grouping: GROUP BY department.
 * - Sorting: ORDER BY avg_salary DESC sorts highest average salary first.
 */
SELECT 
    department,
    ROUND(AVG(salary), 2) AS avg_salary
FROM employees
GROUP BY department
ORDER BY avg_salary DESC;


/* 
 * Task B2:
 * Requirement: Show each course's course name and how many students are enrolled in it 
 *              (count of rows in ENROLLMENTS per course_id), including courses with zero 
 *              enrollments. Order by enrollment count descending.
 * Logic:
 * - Tables: COURSES c LEFT JOIN ENROLLMENTS e ON c.course_id = e.course_id
 * - Join Type: LEFT JOIN ensures courses with 0 enrollments are retained.
 * - Aggregation: COUNT(e.course_id) counts only non-null matched enrollment rows.
 * - Grouping: GROUP BY c.course_id, c.course_name.
 * - Sorting: ORDER BY student_count DESC.
 */
SELECT 
    c.course_name,
    COUNT(e.course_id) AS student_count
FROM courses c
LEFT JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
ORDER BY student_count DESC;


/* 
 * Task B3:
 * Requirement: Using HAVING, list only the courses that have more than 5 enrollments.
 * Logic:
 * - Tables: COURSES c JOIN ENROLLMENTS e ON c.course_id = e.course_id
 * - Aggregation: COUNT(e.enrollment_id) counts total enrollments per course.
 * - Grouping: GROUP BY c.course_id, c.course_name.
 * - Filter: HAVING COUNT(e.enrollment_id) > 5 filters aggregated groups.
 */
SELECT 
    c.course_name,
    COUNT(e.enrollment_id) AS enrollment_count
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
GROUP BY c.course_id, c.course_name
HAVING COUNT(e.enrollment_id) > 5;


/* 
 * Task B4:
 * Requirement: For each student, show their full name and their average score across all 
 *              their enrollments, but only include students who have at least one enrollment 
 *              with a non-NULL score. Round the average to 1 decimal place.
 * Logic:
 * - Tables: STUDENTS s JOIN ENROLLMENTS e ON s.student_id = e.student_id
 * - Filter: WHERE e.score IS NOT NULL filters out enrollments without scores.
 * - Aggregation: ROUND(AVG(e.score), 1) computes average score rounded to 1 decimal place.
 * - Grouping: GROUP BY s.student_id, s.first_name, s.last_name.
 */
SELECT 
    s.first_name || ' ' || s.last_name AS full_name,
    ROUND(AVG(e.score), 1) AS average_score
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name;


/* 
 * Task B5:
 * Requirement: Find the highest, lowest, and average GPA across all students in a single 
 *              query, each in its own labeled column.
 * Logic:
 * - Table: STUDENTS
 * - Aggregation: MAX(gpa), MIN(gpa), and AVG(gpa)
 * - Aliasing: highest_gpa, lowest_gpa, and average_gpa.
 */
SELECT 
    MAX(gpa) AS highest_gpa,
    MIN(gpa) AS lowest_gpa,
    AVG(gpa) AS average_gpa
FROM students;

