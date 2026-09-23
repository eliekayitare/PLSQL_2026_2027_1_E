=====ASSIGNMENT 1=====
NAMES:HIRWA JOSHUA
STUDENT ID: 28324
-- ============================================
--SECTION A:FILTERING,SORTING AND EXPRESSIONS 
--=============================================  

-- A1:STUDENTS WITH GPA >= 3.5,showing first_name,Last_name,Email ordered from highest to lowest GPA.
select first_name,last_name,email,gpa from students where gpa >= 3.5 order by gpa desc;

-- A2: Courses in the "Computer Science" department with 4 credits,
-- showing course name, course code, and instructor.
select course_name,course_code,instructor from courses where department = 'Computer Science' and credits = 4;

-- A3: Using CASE to classify each student's standing based on GPA:
-- 'Honors' for GPA >= 3.7, 'Good' for 3.0-3.69, 'Probation' below 3.0.
select first_name,last_name,gpa,
case 
    when gpa >= 3.7 then 'Honors'
    when gpa >= 3.0 then 'Good'
    else 'Probation'
end as standing
FROM students;

-- A4: Students whose email domain is email.com and who enrolled on or
-- after 1-JAN-2024, using enrollment_date from STUDENTS (not ENROLLMENTS),
-- showing name and enrollment date, sorted by enrollment date.
select first_name,last_name,enrollment_date from students where email like '%@email.com' and enrollment_date >= '2024-01-01' 
order by enrollment_date;
