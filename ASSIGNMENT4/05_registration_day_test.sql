--PHASE – Phase 4: Integration Testing

 Code: 
SELECT COUNT(*) AS total_enrollments
FROM enrollments;  

SELECT student_id, status, gpa
FROM students
WHERE student_id IN (1049, 1001, 1010);
SELECT course_id, course_code, max_students
FROM courses
WHERE course_id IN (103, 115);

SELECT student_id, course_id, status, enrollment_id
FROM enrollments
WHERE student_id IN (1010, 1001, 1016, 1049, 1020, 1030)
   OR course_id = 115
ORDER BY student_id, course_id;

SELECT r.student_id, r.course_id,
       e.enrollment_id, e.status
FROM (
    SELECT 1010 student_id, 103 course_id FROM dual
    UNION ALL SELECT 1001, 101 FROM dual
    UNION ALL SELECT 1016, 110 FROM dual
    UNION ALL SELECT 1049, 104 FROM dual
    UNION ALL SELECT 1020, 115 FROM dual
    UNION ALL SELECT 9999, 101 FROM dual
    UNION ALL SELECT 1030, 999 FROM dual
) r
LEFT JOIN enrollments e
    ON e.student_id = r.student_id
   AND e.course_id = r.course_id
ORDER BY r.student_id;

SELECT student_id, status, gpa
FROM students
WHERE student_id IN (1016, 1020, 1030);

SELECT course_id, course_code, max_students
FROM courses
WHERE course_id IN (110, 115); 


SELECT
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments,
    c.max_students - COUNT(e.enrollment_id) AS seats_left
FROM courses c
LEFT JOIN enrollments e
    ON c.course_id = e.course_id
   AND e.status = 'Active'
WHERE c.course_id = 115
GROUP BY c.course_code, c.max_students; 

COMMIT;
BEGIN
    UPDATE students
    SET status = 'Suspended'
    WHERE student_id = 1049;

    UPDATE courses
    SET max_students = 3
    WHERE course_id = 115;

    DBMS_OUTPUT.PUT_LINE('Test data prepared successfully');
END;
/ 

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);

    CURSOR c_requests IS
        SELECT 1010 AS student_id, 103 AS course_id FROM dual
        UNION ALL SELECT 1001, 101 FROM dual
        UNION ALL SELECT 1016, 110 FROM dual
        UNION ALL SELECT 1049, 104 FROM dual
        UNION ALL SELECT 1020, 115 FROM dual
        UNION ALL SELECT 9999, 101 FROM dual
        UNION ALL SELECT 1030, 999 FROM dual;
BEGIN
    FOR r IN c_requests LOOP

        pr_enroll_student(
            r.student_id,
            r.course_id,
            v_message
        );

        DBMS_OUTPUT.PUT_LINE(
            'Student ' || r.student_id ||
            ', Course ' || r.course_id ||
            ': ' || v_message
        );

    END LOOP;
END;
/ 

SELECT enrollment_id, student_id, course_id
FROM enrollments
WHERE student_id = 1016
  AND course_id = 110;

SELECT log_id, action, student_id, course_id, details
FROM registrar_log
WHERE student_id = 1016
  AND course_id = 110
ORDER BY log_id DESC; 

BEGIN
    DELETE FROM registrar_log
    WHERE log_id = 60;

    DELETE FROM enrollments
    WHERE enrollment_id = 402;

    DBMS_OUTPUT.PUT_LINE('Incorrect test records removed');
END;
/

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(401, 87.3, v_message);

    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/ 

 SELECT enrollment_id, student_id, course_id, score
FROM enrollments
WHERE enrollment_id IN (3, 5, 9999, 401); 

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(401, 105, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/ 

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(9999, 80, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/ 

SELECT enrollment_id, student_id, course_id
FROM enrollments
WHERE score IS NULL
  AND status = 'Active'
  AND student_id <> 1010
FETCH FIRST 5 ROWS ONLY;  

SET SERVEROUTPUT ON;

DECLARE
    v_message VARCHAR2(200);
BEGIN
    pr_record_score(323, 91.2, v_message);
    DBMS_OUTPUT.PUT_LINE(v_message);
END;
/ 

SET SERVEROUTPUT ON;

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE('Student: 1001');
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/ 

SET SERVEROUTPUT ON;

DECLARE
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);

    DBMS_OUTPUT.PUT_LINE('Student: 1010');
    DBMS_OUTPUT.PUT_LINE('Old GPA: ' || v_old_gpa);
    DBMS_OUTPUT.PUT_LINE('New GPA: ' || v_new_gpa);
END;
/

SET SERVEROUTPUT ON;

BEGIN
    pr_course_report('Computer Science');
END;
/
SELECT action, COUNT(*) AS total
FROM registrar_log
WHERE log_id >= 61
GROUP BY action
ORDER BY action; 

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('FUNCTION', 'PROCEDURE')
ORDER BY object_type, object_name; 


ROLLBACK; 

SELECT COUNT(*) AS total_enrollments
FROM enrollments;

SELECT student_id, status, gpa
FROM students
WHERE student_id IN (1001, 1010, 1049);

SELECT course_id, max_students
FROM courses
WHERE course_id = 115;
/*
 PHASE 4: REGISTRATION DAY TEST

 This phase is created to test the Registrar Module
 using different registration and scoring situations.

 First, it prepares test data by changing a student's
 status and reducing the maximum number of students
 allowed in a course.

 Next, it tests student registration by checking
 successful enrollment and different rejection reasons,
 such as an inactive student, an existing enrollment,
 a full course, a missing student and a missing course.

 It also tests recording scores by entering valid and
 invalid scores and checking how the scores are rounded
 and how letter grades are assigned.

 After that, it recalculates the GPA for selected students
 and displays the course report for the Computer Science
 department.

 Finally, it checks the activity records in REGISTRAR_LOG
 and verifies that the required functions and procedures
 are valid in the database.

 A ROLLBACK is performed at the end to undo the temporary
 test changes and restore the original data.

 This phase helps to confirm that the functions and
 procedures work together according to the assignment
 requirements.
*/