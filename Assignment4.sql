--phase 0: Setup and SQL Baseline

-- SCRIPT: 01_setup_and_baseline.sql
-- Phase 0: Setup and SQL Baseline
--AUTHOR: IRANZI FIDELE | ID: 29604

SET SERVEROUTPUT ON;
SET LINESIZE 200;
-- 0.1 The Log Table and Sequence
-- Create sequence starting at 1

CREATE SEQUENCE registrar_log_seq 
    START WITH 1 
    INCREMENT BY 1;

-- Create the REGISTRAR_LOG table with the specified columns and CHECK constraint
CREATE TABLE registrar_log (
    log_id      NUMBER PRIMARY KEY,
    action      VARCHAR2(30) NOT NULL,
    student_id  NUMBER,
    course_id   NUMBER,
    details     VARCHAR2(400),
    logged_by   VARCHAR2(30) DEFAULT USER,
    logged_at   DATE DEFAULT SYSDATE,
    CONSTRAINT chk_registrar_action CHECK (
        action IN ('ENROLL', 'ENROLL_REJECTED', 'SCORE', 'SCORE_REJECTED', 'GPA_UPDATE')
    )
);

--===================================================
--0.2: SQL baseline (recap of SQL)

-- Baseline Query 1: Capacity overview for every course ordered by fill rate descending

SELECT c.course_code, c.course_name, c.max_students, 
       NVL(e_active.active_count, 0) AS active_enrollments,
       (c.max_students - NVL(e_active.active_count, 0)) AS seats_left,
       ROUND(NVL(e_active.active_count, 0) * 100.0 / c.max_students, 1) AS fill_rate_pct
FROM courses c
LEFT JOIN (
    SELECT course_id, COUNT(*) AS active_count
    FROM enrollments
    WHERE status = 'Active'
    GROUP BY course_id
) e_active ON c.course_id = e_active.course_id
ORDER BY fill_rate_pct DESC;

-- Baseline Query 2: GPA check for students whose stored GPA differs from rule R7 by more than 0.5

SELECT
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa AS stored_gpa,
    LEAST(ROUND(AVG(e.score) / 25, 2), 4.00) AS calculated_gpa
FROM students s
JOIN enrollments e
    ON s.student_id = e.student_id
WHERE e.score IS NOT NULL
GROUP BY
    s.student_id,
    s.first_name,
    s.last_name,
    s.gpa
HAVING ABS(
    s.gpa - LEAST(ROUND(AVG(e.score) / 25, 2), 4.00)
) > 0.5
ORDER BY s.student_id;

-- Baseline Query 3: Students waiting for grades with the number of ungraded courses using EXISTS

SELECT s.student_id, s.first_name, s.last_name, 
       (SELECT COUNT(*) FROM enrollments e WHERE e.student_id = s.student_id AND e.score IS NULL) AS ungraded_count
FROM students s
WHERE EXISTS (
    SELECT 1 FROM enrollments e 
    WHERE e.student_id = s.student_id AND e.score IS NULL
);


---Phase 1: Helper Functions

-- FUNCTION: fn_letter_grade
-- Purpose : Converts a score to a letter grade
-- Params  : p_score IN NUMBER
-- Returns : VARCHAR2 (A-F), or NULL when p_score is NULL
-- Rules   : R6
-- AUTHOR: IRANZI FIDELE | ID: 29604

CREATE OR REPLACE FUNCTION fn_letter_grade (p_score IN NUMBER) 
RETURN VARCHAR2 IS
BEGIN
    IF p_score IS NULL THEN RETURN NULL;
    ELSIF p_score >= 90 THEN RETURN 'A';
    ELSIF p_score >= 80 THEN RETURN 'B';
    ELSIF p_score >= 70 THEN RETURN 'C';
    ELSIF p_score >= 60 THEN RETURN 'D';
    ELSE RETURN 'F';
    END IF;
END fn_letter_grade;
/
------ Function to return the student's full name or 'Unknown student' if ID does not exist
-- FUNCTION: fn_student_name
-- Purpose : Returns the full name of a student given their ID
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : VARCHAR2 - First and last name; 'Unknown student' if ID does not exist
-- Rules   : None

CREATE OR REPLACE FUNCTION fn_student_name (p_student_id IN students.student_id%TYPE) 
RETURN VARCHAR2 IS
    v_name VARCHAR2(100);
BEGIN
    SELECT first_name || ' ' || last_name INTO v_name
    FROM students WHERE student_id = p_student_id;
    RETURN v_name;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN 'Unknown student';
END fn_student_name;
/
----- Function to calculate max students minus active enrollments, or NULL if course doesn't exist
-- FUNCTION: fn_seats_left
-- Purpose : Calculates remaining capacity in a course
-- Params  : p_course_id IN courses.course_id%TYPE
-- Returns : NUMBER - max_students minus Active enrollments; NULL if course missing
-- Rules   : R3

CREATE OR REPLACE FUNCTION fn_seats_left (p_course_id IN courses.course_id%TYPE) 
RETURN NUMBER IS
    v_max    courses.max_students%TYPE;
    v_active NUMBER;
BEGIN
    SELECT max_students INTO v_max FROM courses WHERE course_id = p_course_id;
    SELECT COUNT(*) INTO v_active FROM enrollments WHERE course_id = p_course_id AND status = 'Active';
    RETURN v_max - v_active;
EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN NULL;
END fn_seats_left;
/

-- Function to calculate average of graded scores to 2 decimal places, or NULL if nothing graded
-- FUNCTION: fn_student_average
-- Purpose : Computes the average of a student's graded scores rounded to 2 decimals
-- Params  : p_student_id IN students.student_id%TYPE
-- Returns : NUMBER - Average score; NULL if nothing is graded
-- Rules   : R7 (part)

CREATE OR REPLACE FUNCTION fn_student_average (p_student_id IN students.student_id%TYPE) 
RETURN NUMBER IS
    v_avg NUMBER;
BEGIN
    SELECT ROUND(AVG(score), 2) INTO v_avg
    FROM enrollments WHERE student_id = p_student_id AND score IS NOT NULL;
    RETURN v_avg;
END fn_student_average;
/

------ Function to check enrollment rules and return 'OK' or the first failing rule message
-- FUNCTION: fn_can_enroll
-- Purpose : Checks if a student is eligible to enroll in a course
-- Params  : p_student_id IN students.student_id%TYPE,
--           p_course_id  IN courses.course_id%TYPE
-- Returns : VARCHAR2 - 'OK' or the first validation error code
-- Rules   : R1, R2, R3, R4

CREATE OR REPLACE FUNCTION fn_can_enroll (
    p_student_id IN students.student_id%TYPE,
    p_course_id  IN courses.course_id%TYPE
) RETURN VARCHAR2 IS
    v_status       students.status%TYPE;
    v_dummy        NUMBER;
    v_course_code  courses.course_code%TYPE;
    v_gpa          students.gpa%TYPE;
    v_seats        NUMBER;
BEGIN
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa FROM students WHERE student_id = p_student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'STUDENT NOT FOUND';
    END;

    IF v_status != 'Active' THEN RETURN 'STUDENT NOT ACTIVE'; END IF;

    BEGIN
        SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 'COURSE NOT FOUND';
    END;

    BEGIN
        SELECT 1 INTO v_dummy FROM enrollments WHERE student_id = p_student_id AND course_id = p_course_id;
        RETURN 'ALREADY ENROLLED';
    EXCEPTION
        WHEN NO_DATA_FOUND THEN NULL;
    END;

    v_seats := fn_seats_left(p_course_id);
    IF v_seats <= 0 THEN RETURN 'COURSE FULL'; END IF;

    IF SUBSTR(v_course_code, 3, 1) = '5' AND NVL(v_gpa, 0) < 3.0 THEN
        RETURN 'GPA TOO LOW';
    END IF;

    RETURN 'OK';
END fn_can_enroll;
/
-- SELECT statement calling each helper function on real rows inside SQL

SELECT 
    c.course_code, 
    c.course_name, 
    fn_seats_left(c.course_id) AS seats_remaining,
    fn_letter_grade(85) AS sample_grade,
    fn_student_name(1001) AS sample_student,
    fn_student_average(1001) AS sample_average
FROM courses c
WHERE ROWNUM <= 5;

 ----- Phase 2:Core Procedures

--2.1-- PROCEDURE: pr_log_action
-- Purpose: Records actions in REGISTRAR_LOG
-- Parameters:
--   p_action IN
--   p_student_id IN
--   p_course_id IN DEFAULT NULL
--   p_details IN DEFAULT NULL
-- Returns: Nothing
-- Rules: R8
-- AUTHOR: IRANZI FIDELE | ID: 29604
-- ===========================================
SET SERVEROUTPUT ON;
SET LINESIZE 200;

CREATE OR REPLACE PROCEDURE pr_log_action(
    p_action     IN registrar_log.action%TYPE,
    p_student_id IN registrar_log.student_id%TYPE,
    p_course_id  IN registrar_log.course_id%TYPE DEFAULT NULL,
    p_details    IN registrar_log.details%TYPE DEFAULT NULL
)
IS
BEGIN
    INSERT INTO registrar_log (
        log_id,
        action,
        student_id,
        course_id,
        details
    )
    VALUES (
        registrar_log_seq.NEXTVAL,
        p_action,
        p_student_id,
        p_course_id,
        p_details
    );
END pr_log_action;
/

-- ===========================================
--2.2-- PROCEDURE: pr_round_score
-- Purpose: Rounds a score to the nearest 0.5
-- Parameters: p_score IN OUT NUMBER
-- Returns: Modified score through p_score
-- Rules: R5
-- ===========================================
SET SERVEROUTPUT ON;

CREATE OR REPLACE PROCEDURE pr_round_score(
    p_score IN OUT NUMBER
)
IS
BEGIN
 p_score := ROUND(p_score * 2) / 2;

END;
/


 SET SERVEROUTPUT ON;

-- ===========================================
--2.3-- PROCEDURE: pr_enroll_student
-- Purpose: Enrolls a student in a course
-- Parameters:
-- p_student_id IN
-- p_course_id IN                        
-- p_message OUT VARCHAR2
-- Returns: Enrollment result message
-- Rules: R1, R2, R3, R4, R8

-- ===========================================

CREATE OR REPLACE PROCEDURE pr_enroll_student (
    p_student_id IN enrollments.student_id%TYPE,
    p_course_id  IN enrollments.course_id%TYPE,
    p_message    OUT VARCHAR2
) IS
    v_check_result VARCHAR2(100);
    v_student_name VARCHAR2(100);
    v_course_code  VARCHAR2(20);

BEGIN
    -- Check if enrollment is allowed using fn_can_enroll
    v_check_result := fn_can_enroll(p_student_id, p_course_id);

    IF v_check_result = 'OK' THEN
        -- Insert the new active enrollment
 INSERT INTO enrollments (
 enrollment_id,student_id,course_id,enrollment_date,status, score,grade)
            
VALUES (
 enrollment_seq.NEXTVAL,p_student_id,p_course_id,SYSDATE,'Active',NULL,NULL);
            
        -- Fetch student name and course code for the message
v_student_name := fn_student_name(p_student_id);
        
SELECT course_code INTO v_course_code 
FROM courses 
WHERE course_id = p_course_id;

        -- Log successful enrollment
 pr_log_action(
 p_action     => 'ENROLL',
 p_student_id => p_student_id,
p_course_id  => p_course_id,
p_details    => 'Enrolled successfully');
        

        -- Build success message
 p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code;

 ELSE
        -- Log rejected enrollment with reason in details
 pr_log_action(
 p_action     => 'ENROLL_REJECTED',
 p_student_id => p_student_id,
 p_course_id  => p_course_id,
p_details    => v_check_result);
        

        -- Build rejection message
p_message := 'Rejected: ' || v_check_result;
 END IF;
END pr_enroll_student;
/


-- ===========================================
--2.4-- PROCEDURE: pr_enroll_student
-- Purpose: Attempts to enroll a student in a course by validating business rules via fn_can_enroll
-- Parameters:
--   p_student_id IN enrollments.student_id%TYPE
--   p_course_id  IN enrollments.course_id%TYPE
--   p_message    OUT VARCHAR2
-- Returns: Success or rejection message through OUT parameter
-- Rules: R1, R2, R3, R4, R8, R9
-- ===========================================
SET SERVEROUTPUT ON;

CREATE OR REPLACE PROCEDURE pr_record_score (
    p_enrollment_id IN enrollments.enrollment_id%TYPE,
    p_score         IN enrollments.score%TYPE,
    p_message       OUT VARCHAR2
) IS
    v_old_score   enrollments.score%TYPE;
    v_new_score   enrollments.score%TYPE := p_score;
    v_new_grade   enrollments.grade%TYPE;
    v_student_id  enrollments.student_id%TYPE;
    v_course_id   enrollments.course_id%TYPE;
    v_count       NUMBER;
BEGIN
    -- 1. Check if score is within valid range (0 to 100) (R5)
    IF p_score IS NULL OR p_score < 0 OR p_score > 100 THEN
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => NULL,
            p_course_id  => NULL,
            p_details    => 'Score out of range (0-100)'
        );
        p_message := 'Rejected, score unchanged';
        RETURN;
    END IF;

    -- 2. Check if enrollment exists
    SELECT COUNT(*) 
    INTO v_count 
    FROM enrollments 
    WHERE enrollment_id = p_enrollment_id;

    IF v_count = 0 THEN
        pr_log_action(
            p_action     => 'SCORE_REJECTED',
            p_student_id => NULL,
            p_course_id  => NULL,
            p_details    => 'Enrollment ID not found'
        );
        p_message := 'Rejected, enrollment not found';
        RETURN;
    END IF;

    -- 3. Fetch existing enrollment details
    SELECT score, student_id, course_id
    INTO v_old_score, v_student_id, v_course_id
    FROM enrollments
    WHERE enrollment_id = p_enrollment_id;

    -- 4. Round the score using pr_round_score (R5)
    pr_round_score(v_new_score);

    -- 5. Determine letter grade using fn_letter_grade (R6)
    v_new_grade := fn_letter_grade(v_new_score);

    -- 6. Update the enrollment record
    UPDATE enrollments
    SET score = v_new_score,
        grade = v_new_grade
    WHERE enrollment_id = p_enrollment_id;

    -- 7. Log successful score recording (R8)
    pr_log_action(
        p_action     => 'SCORE',
        p_student_id => v_student_id,
        p_course_id  => v_course_id,
        p_details    => 'Old score: ' || NVL(TO_CHAR(v_old_score), 'None') || ', New score: ' || v_new_score || ' (' || v_new_grade || ')'
    );

    -- 8. Set success message
    p_message := 'Score saved: ' || v_new_score || ' (' || v_new_grade || ')';
END pr_record_score;
/

SET SERVEROUTPUT ON;

-- ===========================================
--2.5 PROCEDURE: pr_record_score
-- Purpose: Records or updates a score for an enrollment, validates range, rounds score, assigns grade, and logs the action
-- Parameters:
--   p_enrollment_id IN enrollments.enrollment_id%TYPE
--   p_score         IN enrollments.score%TYPE
--   p_message       OUT VARCHAR2
-- Returns: Success or rejection message through OUT parameter
-- Rules: R5, R6, R8, R9
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_recalculate_gpa (
    p_student_id IN students.student_id%TYPE,
    p_old_gpa    OUT students.gpa%TYPE,
    p_new_gpa    OUT students.gpa%TYPE
) IS
    v_avg         NUMBER;
    v_current_gpa students.gpa%TYPE;
BEGIN
    -- Get current stored GPA
    SELECT gpa INTO v_current_gpa FROM students WHERE student_id = p_student_id;
    p_old_gpa := v_current_gpa; -- Assigned directly to OUT parameter p_old_gpa

    -- Get student average from helper function
    v_avg := fn_student_average(p_student_id);

    IF v_avg IS NULL THEN
        -- If student has no graded course, return current GPA and nothing changes
        p_new_gpa := v_current_gpa;
        RETURN;
    END IF;

    -- Compute new GPA (R7: average/25, rounded to 2 decimals, max 4.00)
    p_new_gpa := LEAST(ROUND(v_avg / 25, 2), 4.00);

    -- If GPA changes, update STUDENTS and log 'GPA_UPDATE'
    IF NVL(p_old_gpa, -1) <> NVL(p_new_gpa, -1) THEN
        UPDATE students
        SET gpa = p_new_gpa
        WHERE student_id = p_student_id;

        pr_log_action(
            p_action     => 'GPA_UPDATE',
            p_student_id => p_student_id,
            p_course_id  => NULL,
            p_details    => 'Old GPA: ' || NVL(TO_CHAR(p_old_gpa), 'None') || ', New GPA: ' || p_new_gpa
        );
    END IF;
END pr_recalculate_gpa;
/

------PHASE 3:Batch Processing and Reports with Cursors
-- ===========================================
-- 3.1--PROCEDURE: pr_recalculate_all_gpas
-- Purpose: Batch recalculates GPAs for all active students with at least a minimum number of graded courses
-- Parameters:
--   p_min_graded IN NUMBER DEFAULT 1
--   p_changed    OUT NUMBER
--   p_unchanged  OUT NUMBER
-- Returns: Count of changed and unchanged GPAs through OUT parameters
-- Rules: R7, R8, R9
-- ===========================================
 SET SERVEROUTPUT ON;
 
CREATE OR REPLACE PROCEDURE pr_recalculate_all_gpas (
    p_min_graded IN NUMBER DEFAULT 1,
    p_changed    OUT NUMBER,
    p_unchanged  OUT NUMBER
) IS
    v_old_gpa    students.gpa%TYPE;
    v_new_gpa    students.gpa%TYPE;
    v_graded_cnt NUMBER;
BEGIN
    -- Initialize output counters
    p_changed := 0;
    p_unchanged := 0;

    -- Cursor FOR loop over all Active students
    FOR r_student IN (
        SELECT student_id 
        FROM students 
        WHERE status = 'Active'
    ) LOOP
        -- Count how many graded courses this student has
 SELECT COUNT(*)
 INTO v_graded_cnt
 FROM enrollments
WHERE student_id = r_student.student_id
AND score IS NOT NULL;

        -- Check if student meets the minimum graded courses threshold
 IF v_graded_cnt >= p_min_graded THEN
            -- Recalculate GPA using pr_recalculate_gpa
pr_recalculate_gpa(
 p_student_id => r_student.student_id,
 p_old_gpa    => v_old_gpa,
 p_new_gpa    => v_new_gpa);
            

            -- Compare old and new GPA to tally results
 IF NVL(v_old_gpa, -1) <> NVL(v_new_gpa, -1) THEN
p_changed := p_changed + 1;
ELSE
 p_unchanged := p_unchanged + 1;
 END IF;
 END IF;
END LOOP;

END pr_recalculate_all_gpas;
/

-- ===========================================
-- TEST THE PROCEDURE (Called twice as required)
-- ===========================================

DECLARE
    v_chg  NUMBER;
    v_unch NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- Test 1: Default (p_min_graded => 1) ---');
 pr_recalculate_all_gpas(
 p_changed   => v_chg,
 p_unchanged => v_unch
    );
 DBMS_OUTPUT.PUT_LINE('Changed: ' || v_chg || ', Unchanged: ' || v_unch);

DBMS_OUTPUT.PUT_LINE('--- Test 2: Named Notation (p_min_graded => 3) ---');
pr_recalculate_all_gpas(
p_min_graded => 3,p_changed    => v_chg,p_unchanged  => v_unch );
        
        
   
DBMS_OUTPUT.PUT_LINE('Changed: ' || v_chg || ', Unchanged: ' || v_unch);
END;
/

-- ===========================================
-- CHECK LOG RESULTS FOR GPA UPDATES
-- ===========================================

SELECT *
FROM registrar_log
WHERE action = 'GPA_UPDATE'
ORDER BY log_id DESC;


SET SERVEROUTPUT ON;
SET LINESIZE 200;

-- ===========================================
--3.2 PROCEDURE: pr_course_report
-- Purpose: Generates a course report for a specific department or all departments
-- Parameters:
--   p_department IN VARCHAR2 DEFAULT NULL
-- Returns: Printed report via DBMS_OUTPUT
-- Rules: R3, R6, R8, R9
-- ===========================================

CREATE OR REPLACE PROCEDURE pr_course_report (
    p_department IN VARCHAR2 DEFAULT NULL
) IS
    -- Explicit outer cursor over courses and departments
    CURSOR c_courses IS
        SELECT course_id, course_code, course_name, instructor, department
        FROM courses
        WHERE p_department IS NULL OR department = p_department
        ORDER BY department, course_code;

    -- Inner parameterized cursor over each course's enrollments
    CURSOR c_enrollments (cp_course_id NUMBER) IS
        SELECT score, grade
        FROM enrollments
        WHERE course_id = cp_course_id;

r_course             c_courses%ROWTYPE;
 v_seats_left   NUMBER;
v_graded_count  NUMBER;
v_score_sum   NUMBER;
v_avg_score NUMBER;
v_cnt_a  NUMBER;
v_cnt_b NUMBER;
v_cnt_c  NUMBER;
v_cnt_d  NUMBER;
v_cnt_f NUMBER;
v_dept_total_courses NUMBER;
 v_current_dept       VARCHAR2(100) := ' ';
BEGIN
DBMS_OUTPUT.PUT_LINE('================================================================================');
DBMS_OUTPUT.PUT_LINE('                              AUCA COURSE REPORT                                ');
DBMS_OUTPUT.PUT_LINE('================================================================================');

IF p_department IS NULL THEN

 DBMS_OUTPUT.PUT_LINE('Department Filter: ALL DEPARTMENTS');
ELSE

DBMS_OUTPUT.PUT_LINE('Department Filter: ' || p_department);
END IF;

DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');

    -- Open explicit outer cursor
 OPEN c_courses;
LOOP
FETCH c_courses INTO r_course;
EXIT WHEN c_courses%NOTFOUND;

        -- Print department header if it changes
 IF NVL(r_course.department, 'GENERAL') <> v_current_dept THEN
IF v_current_dept <> ' ' THEN

 DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
 DBMS_OUTPUT.PUT_LINE('Department Total Courses: ' || v_dept_total_courses);
 DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
 END IF;
v_current_dept := NVL(r_course.department, 'GENERAL');
 v_dept_total_courses := 0;
DBMS_OUTPUT.PUT_LINE('DEPARTMENT: ' || v_current_dept);
DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
END IF;

v_dept_total_courses := v_dept_total_courses + 1;

        -- Initialize metrics for the current course
v_graded_count := 0;
v_score_sum    := 0;
v_cnt_a   := 0;
v_cnt_b   := 0;
v_cnt_c   := 0;
v_cnt_d   := 0;
v_cnt_f  := 0;

        -- Get seats left using helper function fn_seats_left
 v_seats_left := fn_seats_left(r_course.course_id);

        -- Loop through inner cursor for enrollments
 FOR r_enr IN c_enrollments(r_course.course_id) LOOP
 IF r_enr.score IS NOT NULL THEN
v_graded_count := v_graded_count + 1;
v_score_sum := v_score_sum + r_enr.score;

                -- Grade distribution counted with a CASE inside the inner loop
CASE r_enr.grade
WHEN 'A' THEN v_cnt_a := v_cnt_a + 1;
WHEN 'B' THEN v_cnt_b := v_cnt_b + 1;
WHEN 'C' THEN v_cnt_c := v_cnt_c + 1;
 WHEN 'D' THEN v_cnt_d := v_cnt_d + 1;
 WHEN 'F' THEN v_cnt_f := v_cnt_f + 1;
 ELSE NULL;
END CASE;
END IF;
 END LOOP;

        -- Calculate average score
 IF v_graded_count > 0 THEN
v_avg_score := ROUND(v_score_sum / v_graded_count, 2);
ELSE
v_avg_score := NULL;
 END IF;

        -- Print course details
 DBMS_OUTPUT.PUT_LINE(
 RPAD(r_course.course_code, 10) || 
 RPAD(SUBSTR(r_course.course_name, 1, 25), 27) || 
' | Inst: ' || RPAD(NVL(r_course.instructor, 'TBA'), 12) ||
 ' | Seats Left: ' || RPAD(NVL(TO_CHAR(v_seats_left), 'N/A'), 4) ||
  ' | Graded: ' || RPAD(TO_CHAR(v_graded_count), 3) ||
 ' | Avg: ' || RPAD(NVL(TO_CHAR(v_avg_score), 'N/A'), 6)
        );
DBMS_OUTPUT.PUT_LINE(

  '   -> Grade Distribution [A: ' || v_cnt_a || 
  ', B: ' || v_cnt_b || 
   ', C: ' || v_cnt_c || 
   ', D: ' || v_cnt_d || 
    ', F: ' || v_cnt_f || ']'
        );

    END LOOP;

    -- Close explicit outer cursor
    CLOSE c_courses;

    IF v_current_dept <> ' ' THEN
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Department Total Courses: ' || v_dept_total_courses);
    END IF;
    DBMS_OUTPUT.PUT_LINE('================================================================================');

END pr_course_report;
/

-- ===========================================
-- TEST THE PROCEDURE
-- ===========================================

BEGIN
    DBMS_OUTPUT.PUT_LINE('*** TEST 1: Computer Science (Positional Notation) ***');
    pr_course_report('Computer Science');
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '*** TEST 2: English (Named Notation) ***');
    pr_course_report(p_department => 'English');
END;
/

BEGIN
    DBMS_OUTPUT.PUT_LINE(CHR(10) || '*** TEST 3: All Departments (No Argument) ***');
    pr_course_report();
END;
/

------Phase 4: Registration Day Integration
 ---SCRIPT: 05_registration_day_test.sql
-- Phase 4: Registration Day Integration Test
-- AUTHOR: IRANZI FIDELE | ID: 29604
 
SET SERVEROUTPUT ON;
SET LINESIZE 200;
-- Run this script using F5 (Run Script) in SQL Developer.

VARIABLE v_start_log_id NUMBER;
VARIABLE v_enrollment_before NUMBER;

DECLARE
    v_msg       VARCHAR2(200);
    v_enr_id    NUMBER;
    v_old       NUMBER;
    v_new       NUMBER;
    v_count     NUMBER;
    v_invalid   NUMBER := 0;
    v_before    NUMBER;
    v_log_start NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('============================================================');
    DBMS_OUTPUT.PUT_LINE('       AUCA REGISTRATION DAY INTEGRATION TEST');
    DBMS_OUTPUT.PUT_LINE('============================================================');

    -- STEP 0: Save the starting values for verification
    SELECT NVL(MAX(log_id), 0)
    INTO v_log_start
    FROM registrar_log;

    SELECT COUNT(*)
    INTO v_before
    FROM enrollments;

    :v_start_log_id := v_log_start;
    :v_enrollment_before := v_before;

    DBMS_OUTPUT.PUT_LINE('Starting enrollment count: ' || v_before);
    DBMS_OUTPUT.PUT_LINE('Starting log ID: ' || v_log_start);

    -- STEP 1: Prepare test conditions
   BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('STEP 1: Test conditions prepared.');
    COMMIT;
END; 
/


    -- STEP 2: Process seven enrollment requests
   
SET SERVEROUTPUT ON;
DECLARE
    v_msg VARCHAR2(200);
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- STEP 2: ENROLLMENT REQUESTS ---');
    FOR r IN (
SELECT 1010 AS student_id, 103 AS course_id FROM dual UNION ALL
SELECT 1001, 101 FROM dual UNION ALL
SELECT 1016, 110 FROM dual UNION ALL
SELECT 1049, 104 FROM dual UNION ALL
SELECT 1020, 115 FROM dual UNION ALL
SELECT 9999, 101 FROM dual UNION ALL
SELECT 1030, 999 FROM dual
    )
    LOOP
pr_enroll_student(r.student_id, r.course_id, v_msg);
DBMS_OUTPUT.PUT_LINE('Student ' || r.student_id || ', Course ' || r.course_id || ': ' || v_msg);
    END LOOP;
END;
/

    -- STEP 3: Record scores
  SET SERVEROUTPUT ON;
DECLARE
v_msg    VARCHAR2(200);
v_enr_id NUMBER;
BEGIN
DBMS_OUTPUT.PUT_LINE('--- STEP 3: RECORD SCORES ---');

    -- T8: Score for student 1010 in course 103
    BEGIN
 SELECT enrollment_id
 INTO v_enr_id
FROM enrollments
 WHERE student_id = 1010
 AND course_id = 103;

pr_record_score(v_enr_id, 87.3, v_msg);
DBMS_OUTPUT.PUT_LINE('T8: ' || v_msg);

EXCEPTION
 WHEN NO_DATA_FOUND THEN
 DBMS_OUTPUT.PUT_LINE('T8: Enrollment not found.');
 END;

    -- T9: Score for enrollment 3
 pr_record_score(3, 91.2, v_msg);
DBMS_OUTPUT.PUT_LINE('T9: ' || v_msg);

    -- T10: Invalid score for enrollment 5
pr_record_score(5, 105, v_msg);
DBMS_OUTPUT.PUT_LINE('T10: ' || v_msg);

    -- T11: Enrollment does not exist
 pr_record_score(9999, 80, v_msg);
DBMS_OUTPUT.PUT_LINE('T11: ' || v_msg);
END;
/

    -- STEP 4: Recalculate GPA

DECLARE
v_old NUMBER;
v_new NUMBER;
BEGIN
 DBMS_OUTPUT.PUT_LINE('--- STEP 4: RECALCULATE GPA ---');

 pr_recalculate_gpa(1001, v_old, v_new);
DBMS_OUTPUT.PUT_LINE('T12 Student 1001 GPA: ' || v_old || ' -> ' || v_new);

pr_recalculate_gpa(1010, v_old, v_new);
DBMS_OUTPUT.PUT_LINE('T13 Student 1010 GPA: ' || v_old || ' -> ' || v_new);
END;
/
    -- STEP 5: Generate Computer Science course report
SET SERVEROUTPUT ON;
BEGIN
DBMS_OUTPUT.PUT_LINE('--- STEP 5: COURSE REPORT ---');
 pr_course_report('Computer Science');
END;
/
  -- STEP 6: Verify log counts

SET SERVEROUTPUT ON;
DECLARE
    v_log_start NUMBER := 0;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- STEP 6: LOG VERIFICATION (T14) ---');
    
 FOR r IN (
 SELECT action, COUNT(*) AS total
FROM registrar_log
GROUP BY action
ORDER BY action
    )
 LOOP
 DBMS_OUTPUT.PUT_LINE(r.action || ': ' || r.total);
END LOOP;
END;
/
    
    -- STEP 7: Roll back all test data changes (T15)
SET SERVEROUTPUT ON;
DECLARE
    v_cnt_before NUMBER;
    v_cnt_after  NUMBER;
BEGIN
DBMS_OUTPUT.PUT_LINE('--- STEP 7: ROLLBACK VERIFICATION (T15) ---');
    
SELECT COUNT(*) INTO v_cnt_before FROM enrollments;

    -- Roll back all test data changes
 ROLLBACK;

 SELECT COUNT(*) INTO v_cnt_after FROM enrollments;

 DBMS_OUTPUT.PUT_LINE('Enrollments before rollback: ' || v_cnt_before);
DBMS_OUTPUT.PUT_LINE('Enrollments after rollback: ' || v_cnt_after);
END;
/



 
 

 
 
 
 
 
 
 
 
 
