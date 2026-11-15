SET SERVEROUTPUT ON;

-- ===========================================
-- PHASE 4: Registration Day Integration Test
-- Author : RWANGABWOBA IGIRANEZA MARIE PAUL | ID: 28210
-- ===========================================

DECLARE
    v_msg VARCHAR2(200);
    v_old_gpa NUMBER;
    v_new_gpa NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- STEP 0: SETUP TEST DATA ---');
    -- Insert Students if they don't exist
    INSERT INTO students (student_id, first_name, last_name, email, status, gpa)
    SELECT 1001, 'Alice', 'Johnson', 'a@a.com', 'Active', 3.8 FROM dual WHERE NOT EXISTS (SELECT 1 FROM students WHERE student_id = 1001);
    INSERT INTO students (student_id, first_name, last_name, email, status, gpa)
    SELECT 1010, 'Jack', 'Anderson', 'b@b.com', 'Active', 2.8 FROM dual WHERE NOT EXISTS (SELECT 1 FROM students WHERE student_id = 1010);
    INSERT INTO students (student_id, first_name, last_name, email, status, gpa)
    SELECT 1016, 'Paul', 'Thompson', 'c@c.com', 'Active', 2.7 FROM dual WHERE NOT EXISTS (SELECT 1 FROM students WHERE student_id = 1016);
    INSERT INTO students (student_id, first_name, last_name, email, status, gpa)
    SELECT 1020, 'Tom', 'Clark', 'd@d.com', 'Active', 3.1 FROM dual WHERE NOT EXISTS (SELECT 1 FROM students WHERE student_id = 1020);
    INSERT INTO students (student_id, first_name, last_name, email, status, gpa)
    SELECT 1030, 'Dan', 'Hill', 'e@e.com', 'Active', 3.2 FROM dual WHERE NOT EXISTS (SELECT 1 FROM students WHERE student_id = 1030);
    INSERT INTO students (student_id, first_name, last_name, email, status, gpa)
    SELECT 1049, 'Willow', 'Sanchez', 'f@f.com', 'Active', 3.7 FROM dual WHERE NOT EXISTS (SELECT 1 FROM students WHERE student_id = 1049);

    -- Insert Courses if they don't exist
    INSERT INTO courses (course_id, course_name, course_code, credits, max_students, department)
    SELECT 101, 'Intro to Prog', 'CS101', 3, 35, 'Computer Science' FROM dual WHERE NOT EXISTS (SELECT 1 FROM courses WHERE course_id = 101);
    INSERT INTO courses (course_id, course_name, course_code, credits, max_students, department)
    SELECT 103, 'PL/SQL Prog', 'CS202', 3, 25, 'Computer Science' FROM dual WHERE NOT EXISTS (SELECT 1 FROM courses WHERE course_id = 103);
    INSERT INTO courses (course_id, course_name, course_code, credits, max_students, department)
    SELECT 110, 'Machine Learning', 'CS501', 4, 20, 'Computer Science' FROM dual WHERE NOT EXISTS (SELECT 1 FROM courses WHERE course_id = 110);
    INSERT INTO courses (course_id, course_name, course_code, credits, max_students, department)
    SELECT 115, 'English Comp', 'ENG101', 3, 35, 'English' FROM dual WHERE NOT EXISTS (SELECT 1 FROM courses WHERE course_id = 115);
    INSERT INTO courses (course_id, course_name, course_code, credits, max_students, department)
    SELECT 104, 'Data Structures', 'CS301', 4, 30, 'Computer Science' FROM dual WHERE NOT EXISTS (SELECT 1 FROM courses WHERE course_id = 104);

    -- Pre-existing Enrollments for Tests (T2, T5, T9, T10)
    INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    SELECT enrollment_seq.NEXTVAL, 1001, 101, SYSDATE, 'Active' FROM dual WHERE NOT EXISTS (SELECT 1 FROM enrollments WHERE student_id = 1001 AND course_id = 101);
    
    -- T5 needs 115 to be full (we set max to 3, so need 3 active enrollments)
    INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    SELECT enrollment_seq.NEXTVAL, 1001, 115, SYSDATE, 'Active' FROM dual WHERE NOT EXISTS (SELECT 1 FROM enrollments WHERE student_id = 1001 AND course_id = 115);
    INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    SELECT enrollment_seq.NEXTVAL, 1016, 115, SYSDATE, 'Active' FROM dual WHERE NOT EXISTS (SELECT 1 FROM enrollments WHERE student_id = 1016 AND course_id = 115);
    INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    SELECT enrollment_seq.NEXTVAL, 1030, 115, SYSDATE, 'Active' FROM dual WHERE NOT EXISTS (SELECT 1 FROM enrollments WHERE student_id = 1030 AND course_id = 115);

    -- Enr 3 and 5 for specific score tests
    INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    SELECT 3, 1001, 103, SYSDATE, 'Active' FROM dual WHERE NOT EXISTS (SELECT 1 FROM enrollments WHERE enrollment_id = 3);
    INSERT INTO enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    SELECT 5, 1010, 104, SYSDATE, 'Active' FROM dual WHERE NOT EXISTS (SELECT 1 FROM enrollments WHERE enrollment_id = 5);

    DBMS_OUTPUT.PUT_LINE('Test data verified.');
    DBMS_OUTPUT.PUT_LINE(' ');


    DBMS_OUTPUT.PUT_LINE('--- STEP 1: TEST CONDITIONS ---');
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('Student 1049 suspended. Course 115 max capacity set to 3.');
    
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('--- STEP 2: ENROLLMENT REQUESTS ---');
    FOR req IN (
        SELECT 1010 AS s_id, 103 AS c_id FROM dual UNION ALL
        SELECT 1001, 101 FROM dual UNION ALL
        SELECT 1016, 110 FROM dual UNION ALL
        SELECT 1049, 104 FROM dual UNION ALL
        SELECT 1020, 115 FROM dual UNION ALL
        SELECT 9999, 101 FROM dual UNION ALL
        SELECT 1030, 999 FROM dual
    ) LOOP
        pr_enroll_student(req.s_id, req.c_id, v_msg);
        DBMS_OUTPUT.PUT_LINE('Request: ' || req.s_id || ' in ' || req.c_id || ' -> ' || v_msg);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('--- STEP 3: SCORES ---');
    
    -- Score 87.3 for student 1010 in 103
    DECLARE
        v_new_enr_id NUMBER;
    BEGIN
        SELECT MAX(enrollment_id) INTO v_new_enr_id 
        FROM enrollments 
        WHERE student_id = 1010 AND course_id = 103;
        
        IF v_new_enr_id IS NOT NULL THEN
            pr_record_score(v_new_enr_id, 87.3, v_msg);
            DBMS_OUTPUT.PUT_LINE('Score 87.3 for 1010 in 103 -> ' || v_msg);
        END IF;
    END;

    -- Score 91.2 for enrollment 3
    pr_record_score(3, 91.2, v_msg);
    DBMS_OUTPUT.PUT_LINE('Score 91.2 for enr 3 -> ' || v_msg);

    -- Score 105 for enrollment 5
    pr_record_score(5, 105, v_msg);
    DBMS_OUTPUT.PUT_LINE('Score 105 for enr 5 -> ' || v_msg);

    -- Score 80 for enrollment 9999
    pr_record_score(9999, 80, v_msg);
    DBMS_OUTPUT.PUT_LINE('Score 80 for enr 9999 -> ' || v_msg);

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('--- STEP 4: GPA RECALCULATION ---');
    
    -- Recalculate GPA for 1001
    pr_recalculate_gpa(1001, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('GPA for 1001: ' || v_old_gpa || ' -> ' || v_new_gpa);
    
    -- Recalculate GPA for 1010
    pr_recalculate_gpa(1010, v_old_gpa, v_new_gpa);
    DBMS_OUTPUT.PUT_LINE('GPA for 1010: ' || v_old_gpa || ' -> ' || v_new_gpa);

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('--- STEP 5: COURSE REPORT ---');
    pr_course_report('Computer Science');

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('--- STEP 6: VERIFICATION ---');
    FOR log_rec IN (SELECT action, COUNT(*) AS cnt FROM registrar_log GROUP BY action) LOOP
        DBMS_OUTPUT.PUT_LINE('Log: ' || log_rec.action || ' -> ' || log_rec.cnt);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('--- STEP 7: CLEAN UP ---');
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Rollback complete. Database restored to baseline.');
END;
/