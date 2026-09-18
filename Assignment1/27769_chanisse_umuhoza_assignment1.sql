SECTION A: FILTERING, SORTING, AND EXPRESSIONS


A1: List students with a GPA of 3.5 or higher.
The WHERE clause filters students whose GPA is at least 3.5.
The ORDER BY clause sorts the students from the highest GPA
to the lowest GPA.

SELECT first_name,
       last_name,
       email
FROM students
WHERE gpa >= 3.5
ORDER BY gpa DESC;