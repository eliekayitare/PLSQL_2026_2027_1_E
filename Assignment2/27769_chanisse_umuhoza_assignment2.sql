Section A: SQL Recap



 TASK A1(a): Department Summary
 Student: Umuhoza Chanisse | ID: 27769


 This query displays every department, including departments
 that do not have any employees.
 The LEFT JOIN keeps all departments in the result.
 COUNT, SUM, and AVG are used to calculate employee statistics.
 NVL changes NULL salary results to 0 for departments without employees.
 The correlated subquery counts the courses offered by each department.
 The results are ordered by total salary bill from highest to lowest.

SELECT
    d.department_name,
    d.location,
    COUNT(e.employee_id) AS number_of_employees,
    NVL(SUM(e.salary), 0) AS total_salary_bill,
    NVL(ROUND(AVG(e.salary), 2), 0) AS average_salary,
    (
        SELECT COUNT(*)
        FROM courses c
        WHERE c.department = d.department_name
    ) AS number_of_courses
FROM departments d
LEFT JOIN employees e
    ON e.department = d.department_name
GROUP BY
    d.department_name,
    d.location
ORDER BY
    total_salary_bill DESC;





 TASK A1(b): Departments Over Budget
 Student: Umuhoza Chanisse | ID: 27769

 This query calculates the total salary bill for each department.
 GROUP BY groups employees according to their department.
 HAVING keeps only departments where the total salary bill is
 greater than the department's budget.

SELECT d.department_name,
       d.budget,
       SUM(e.salary) AS total_salary_bill,
       SUM(e.salary) - d.budget AS amount_over_budget
FROM departments d
JOIN employees e
     ON e.department = d.department_name
GROUP BY d.department_name, d.budget
HAVING SUM(e.salary) > d.budget;





Section B: Variables, %TYPE, %ROWTYPE and DBMS_OUTPUT



 TASK B1: Variables and DBMS_OUTPUT
 Student: Umuhoza Chanisse | ID: 27769


 The course_name variable stores the name of a course.
 The credits variable stores the number of course credits.
 The semester_start variable stores the semester start date.
 The heavy_course variable is TRUE when credits are 3 or more.
 DBMS_OUTPUT cannot print BOOLEAN directly, so it is converted
 to TRUE or FALSE text before being displayed.

DECLARE
    v_course_name    VARCHAR2(100) := 'Database Management Systems';
    v_credits        NUMBER(1) := 4;
    v_semester_start DATE := DATE '2024-09-01';
    v_heavy_course   BOOLEAN;
BEGIN
    IF v_credits >= 3 THEN
        v_heavy_course := TRUE;
    ELSE
        v_heavy_course := FALSE;
    END IF;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE(
        'Semester Start: ' || TO_CHAR(v_semester_start, 'DD-MON-YY')
    );

    IF v_heavy_course THEN
        DBMS_OUTPUT.PUT_LINE('Heavy Course: TRUE');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Heavy Course: FALSE');
    END IF;
END;
/





 TASK B2: SELECT INTO and %TYPE
 Student: Umuhoza Chanisse | ID: 27769


 The variables use %TYPE so their data types match
 the corresponding columns in the COURSES table.
 SELECT INTO fetches the details of course_id 110
 into the declared variables.
 If the maximum number of students is 25 or fewer,
 the block prints a limited-seats message.

DECLARE
    v_course_name  courses.course_name%TYPE;
    v_instructor   courses.instructor%TYPE;
    v_credits      courses.credits%TYPE;
    v_max_students courses.max_students%TYPE;
BEGIN
    SELECT course_name,
           instructor,
           credits,
           max_students
    INTO   v_course_name,
           v_instructor,
           v_credits,
           v_max_students
    FROM courses
    WHERE course_id = 110;

    DBMS_OUTPUT.PUT_LINE('Course: ' || v_course_name);
    DBMS_OUTPUT.PUT_LINE('Instructor: ' || v_instructor);
    DBMS_OUTPUT.PUT_LINE('Credits: ' || v_credits);
    DBMS_OUTPUT.PUT_LINE('Max Students: ' || v_max_students);

    IF v_max_students <= 25 THEN
        DBMS_OUTPUT.PUT_LINE('Limited seats available!');
    END IF;
END;
/
