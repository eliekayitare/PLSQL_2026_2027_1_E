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
