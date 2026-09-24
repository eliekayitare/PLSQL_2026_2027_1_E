-- Pulling a global snapshot of the GPA distribution across the entire student body in a single sweep without arbitrary grouping
SELECT MAX(gpa) AS highest_gpa, 
       MIN(gpa) AS lowest_gpa, 
       ROUND(AVG(gpa), 2) AS average_gpa
FROM students;









