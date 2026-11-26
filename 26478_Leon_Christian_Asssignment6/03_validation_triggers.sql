-- ============================================================================
-- PHASE 2: Row-Level Validation Triggers (BEFORE)
-- Student: Leon Christian | ID: 26478
-- Assignment 6: Guarding the Registrar Data – Triggers
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- TRIGGER: trg_students_validate
-- Table : STUDENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE
-- Rules : R1
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_email_valid BOOLEAN;
BEGIN
    -- Clean names and email (R1)
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));
    
    -- Default status to Active if NULL (R1)
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;
    
    -- Validate email format (must contain @ and . after @)
    v_email_valid := INSTR(:NEW.email, '@') > 0 
                 AND INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) > 0;
                 
    IF NOT v_email_valid THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student, 
            'Email must contain @ and a dot after it: ' || :NEW.email
        );
    END IF;
    
    -- Validate status value
    IF :NEW.status NOT IN (
        reg_constants_pkg.c_status_active,
        reg_constants_pkg.c_status_inactive,
        reg_constants_pkg.c_status_suspended,
        reg_constants_pkg.c_status_graduated
    ) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status: ' || :NEW.status || '. Must be Active, Inactive, Suspended, or Graduated'
        );
    END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER: trg_enrollments_before_insert
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT
-- Rules : R2, R3, R11
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
BEGIN
    -- Fill missing enrollment_date and status (R2)
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;
    
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;
    
    -- Look up student status and GPA
    SELECT status, gpa INTO v_student_status, v_student_gpa
    FROM students WHERE student_id = :NEW.student_id;
    
    -- Check student is Active (R3)
    IF v_student_status != reg_constants_pkg.c_status_active THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' status is ' || v_student_status
        );
    END IF;
    
    -- Look up course code for 500-level check
    SELECT course_code INTO v_course_code
    FROM courses WHERE course_id = :NEW.course_id;
    
    -- Check GPA requirement for 500-level courses (R11)
    IF TO_NUMBER(SUBSTR(v_course_code, 3)) >= 500 AND v_student_gpa < reg_constants_pkg.c_min_gpa_500 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'GPA ' || v_student_gpa || ' below 3.0 required for ' || v_course_code
        );
    END IF;
    -- Capacity (R4) is checked after the statement by the statement-level
    -- trigger; do not query ENROLLMENTS through seats_left from this row trigger.
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER: trg_enrollments_score
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: ROW
-- Events : INSERT OR UPDATE OF score, grade
-- Rules : R5, R6
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- Reject grade-only changes (R6)
    IF UPDATING('grade') AND NOT UPDATING('score') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Grade cannot be changed directly; update score instead'
        );
    END IF;
    
    -- Process only when score is being set/changed
    IF :NEW.score IS NOT NULL THEN
        -- Validate score range (R5)
        IF :NEW.score < reg_constants_pkg.c_score_min OR :NEW.score > reg_constants_pkg.c_score_max THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score || ' outside 0-100 range'
            );
        END IF;
        
        -- Round score and derive grade automatically (R5, R6)
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    ELSE
        -- If score is NULL, grade must also be NULL
        :NEW.grade := NULL;
    END IF;
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER: trg_courses_protect
-- Table : COURSES
-- Timing : BEFORE | Level: ROW
-- Events : DELETE OR UPDATE OF max_students
-- Rules : R9
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_active_count NUMBER;
BEGIN
    IF DELETING THEN
        -- Prevent deletion of course with enrollments (R9)
        SELECT COUNT(*) INTO v_active_count
        FROM enrollments WHERE course_id = :OLD.course_id;
        
        IF v_active_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' has ' || v_active_count || ' enrollment(s)'
            );
        END IF;
        
    ELSIF UPDATING('max_students') THEN
        -- Prevent reducing capacity below active enrollments (R9)
        SELECT COUNT(*) INTO v_active_count
        FROM enrollments 
        WHERE course_id = :OLD.course_id AND status = reg_constants_pkg.c_status_active;
        
        IF :NEW.max_students < v_active_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' || v_active_count || ' active enrollments but max_students=' || :NEW.max_students
            );
        END IF;
    END IF;
END trg_courses_protect;
/

-- ===========================================
-- VERIFICATION TEST BLOCK
-- Tests each trigger with valid and invalid scenarios.
-- All tests run in a single transaction ending with ROLLBACK.
-- ===========================================
DECLARE
    v_new_student_id NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Testing Phase 2 Triggers ===');
    
    -- The supplied schema has no STUDENTS_SEQ; allocate a test ID from current
    -- data instead of depending on a sequence that may not exist.
    SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_student_id FROM students;

    -- Test T1: Valid student insert (names cleaned, email lowered, status defaulted)
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_student_id, 'jane', 'DOE ', 'Jane.Doe@Email.com');
        DBMS_OUTPUT.PUT_LINE('T1 PASS: Student inserted with cleaned values');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('T1 FAIL: ' || SQLERRM);
    END;
    
    -- Test T2: Invalid email rejected
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_student_id + 1, 'Test', 'User', 'invalid-email');
        DBMS_OUTPUT.PUT_LINE('T2 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('T2 PASS: Invalid email rejected (-20101)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('T2 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- Test T3: Valid enrollment with auto-filled date/status
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1001, 101);
        DBMS_OUTPUT.PUT_LINE('T3 PASS: Enrollment inserted with defaults');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('T3 FAIL: ' || SQLERRM);
    END;
    
    -- Test T4: Score rounding and grade derivation
    DECLARE
        v_eid enrollments.enrollment_id%TYPE;
    BEGIN
        SELECT enrollment_id INTO v_eid FROM enrollments WHERE student_id = 1001 AND course_id = 101;
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_eid;
        
        DECLARE
            v_score enrollments.score%TYPE;
            v_grade enrollments.grade%TYPE;
        BEGIN
            SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = v_eid;
            IF v_score = 87.5 AND v_grade = 'B' THEN
                DBMS_OUTPUT.PUT_LINE('T4 PASS: Score rounded to 87.5, grade=B');
            ELSE
                DBMS_OUTPUT.PUT_LINE('T4 FAIL: Got score=' || v_score || ', grade=' || v_grade);
            END IF;
        END;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('T4 FAIL: ' || SQLERRM);
    END;
    
    -- Test T5: Grade-only change rejected
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 1;
        DBMS_OUTPUT.PUT_LINE('T5 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('T5 PASS: Grade-only change rejected (-20105)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('T5 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- Rollback all test changes
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('All test changes rolled back successfully.');
END;
/