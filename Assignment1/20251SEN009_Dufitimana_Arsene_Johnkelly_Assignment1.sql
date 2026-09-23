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
