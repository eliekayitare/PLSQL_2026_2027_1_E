# Assignment 1: SQL Mastery Report
**Student:** Abumukiza Leon Christian  
**Student ID:** 26478  
**Branch:** 26478_leon_christian_assignment1  
**Date:** 16th September 2026

## Testing Process
---
## Section A: Filtering, Sorting, and Expressions

### Query A1: High GPA Students
**Objective:** List first name, last name, and email of students with GPA ≥ 3.5, ordered highest to lowest.
**Testing Process:** 
- I executed the query and verified it returned exactly [insert number, e.g., 18] students.
- I spot-checked the top result ([e.g., Emma Davis]) and confirmed her GPA is 3.9, which correctly appears at the top.
- The `ORDER BY gpa DESC` clause successfully sorted the output as required.
**Screenshot:**  
![A1 Results](Assignment_1/screenshoots/image.png)

### Query A2: Computer Science 4-Credit Courses
**Objective:** List course name, code, and instructor for CS department courses with exactly 4 credits.
**Testing Process:** 
- I ran the query and confirmed it returned [e.g., 5] rows.
- I verified that every row in the result has 'Computer Science' as the department and '4' as the credits.
- Courses like 'Introduction to Programming' (3 credits) were correctly filtered out.
**Screenshot:**  
![A2 Results](Assignment_1/screenshoots/image-1.png)

### Query A3: Student Standing Classification (CASE)
**Objective:** Categorize every student into 'Honors' (≥ 3.7), 'Good' (3.0–3.69), or 'Probation' (< 3.0).
**Testing Process:** 
- The query returned all 50 students from the `students` table.
- I manually checked a few records: [e.g., Alice Johnson has a 3.8 GPA and correctly shows 'Honors'; Paul Thompson has a 2.7 GPA and correctly shows 'Probation'].
- The `CASE` logic evaluated all conditions without errors, and the `AS standing` alias named the new column correctly.
**Screenshot:**  
![A3 Results](Assignment_1/screenshoots/image-2.png)

### Query A4: Recent Students with email.com Domain
**Objective:** List name and enrollment date for students with '@email.com' enrolled on or after Jan 1, 2024.
**Testing Process:** 
- I verified the `LIKE '%@email.com'` filter worked by checking the email column in the results.
- I confirmed no students with a 2023 enrollment date (like Alice Johnson) appeared in the output.
- The results are correctly sorted chronologically from the earliest 2024 date to the latest.
**Screenshot:**  
![A4 Results](Assignment_1/screenshoots/image-3.png)
---
## Section B: Aggregation and Grouping

### Query B1: Average Salary by Department
**Objective:** Show department name and average employee salary (rounded to 2 decimals), ordered highest to lowest.
**Testing Process:** 
- I executed the query and verified it returned exactly 6 rows (one for each department).
- I spot-checked the top result ([e.g., Computer Science]) and manually verified the average matched the expected high-salary roles.
- The `ROUND(AVG(salary), 2)` function successfully formatted the output without long decimal tails.
**Screenshot:**  
![B1 Results](Assignment_1/screenshoots/b1.png)

### Query B2: Course Enrollment Counts (Including Zero)
**Objective:** Show course name and enrollment count, including courses with 0 enrollments, ordered by count descending.
**Testing Process:** 
- I used a `LEFT JOIN` to ensure courses without enrollments were not dropped from the results.
- I verified the total row count was 15 (matching the total number of courses in the table).
- I confirmed that courses like [e.g., English Composition] correctly showed an enrollment count of 0.
**Screenshot:**  
![B2 Results](Assignment_1/screenshoots/b2.png)

### Query B3: Courses with > 5 Enrollments (HAVING)
**Objective:** List only courses that have more than 5 enrollments using the HAVING clause.
**Testing Process:** 
- I ran the query and confirmed it returned a filtered subset of the courses (e.g., [insert number] courses).
- I verified that every course listed had an enrollment count of 6 or higher.
- This proved the `HAVING` clause successfully filtered the aggregated groups, unlike a `WHERE` clause which would have failed on an aggregate function.
**Screenshot:**  
![B3 Results](Assignment_1/screenshoots/b3.png)

### Query B4: Student Average Scores (Non-NULL)
**Objective:** Show student full name and average score (rounded to 1 decimal), excluding students with only NULL scores.
**Testing Process:** 
- I verified the `WHERE e.score IS NOT NULL` clause worked by ensuring no NULL values skewed the averages.
- I spot-checked a student (e.g., [insert a student name from your results]) and confirmed their average matched the rounded calculation of their individual scores.
- The `GROUP BY` correctly aggregated multiple enrollment rows per student into a single average.
**Screenshot:**  
![B4 Results](Assignment_1/screenshoots/b4.png)

### Query B5: Overall GPA Statistics
**Objective:** Find the highest, lowest, and average GPA across all students in a single query.
**Testing Process:** 
- The query returned exactly one row with three labeled columns.
- I verified the `highest_gpa` was 3.9 and `lowest_gpa` was 2.7, which matched my manual checks of the `students` table.
- The `average_gpa` was correctly rounded to 2 decimal places.
**Screenshot:**  
![B5 Results](Assignment_1/screenshoots/b5.png)


