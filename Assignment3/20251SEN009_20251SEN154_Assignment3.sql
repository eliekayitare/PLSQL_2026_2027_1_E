/* =========================================================================================
   ADVENTIST UNIVERSITY OF CENTRAL AFRICA (AUCA)
   Department of Information Technology
   Course Code & Name: INSY 8311 – Database Development with PL/SQL
   Assignment 3      : Cursors and Advanced Data Processing (Group Assignment)
   
   Student 1 Name    : Dufitimana Arsene Johnkelly
   Student 1 ID      : 20251SEN009
   
   Student 2 Name    : Alexis MUGABE
   Student 2 ID      : 20251SEN154
   
   Branch Name       : 20251SEN009_20251SEN154_Assignment3
========================================================================================= */

SET SERVEROUTPUT ON;

-- =========================================================================================
-- SECTION A: RECAP OF PREVIOUS CHAPTERS
-- =========================================================================================

-- ===========================================
-- TASK A1: Top Academic Performers (SQL Query)
-- ===========================================
/*
 * Purpose & Logic:
 * - Query lists students with at least one graded enrollment (score IS NOT NULL).
 * - Aggregates graded courses, calculates the average score (rounded to 1 decimal place),
 *   and identifies the highest score achieved.
 * - Filters to retain only students with an average score of 85 or above using HAVING.
 * - Applies RANK() window analytic function over average score in descending order.
 * - Orders results by rank and full name.
 * - Returns exactly 28 students from the schema.
 */
SELECT 
    s.first_name || ' ' || s.last_name AS full_name,
    COUNT(e.score) AS graded_courses,
    ROUND(AVG(e.score), 1) AS average_score,
    MAX(e.score) AS highest_score,
    RANK() OVER (ORDER BY AVG(e.score) DESC) AS rank
FROM students s
JOIN enrollments e ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY s.student_id, s.first_name, s.last_name
HAVING AVG(e.score) >= 85
ORDER BY rank, full_name;
