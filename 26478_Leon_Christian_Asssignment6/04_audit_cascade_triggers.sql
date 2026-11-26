-- ============================================================================
-- PHASE 3: Audit, Cascade & Statement-Level Triggers
-- Student: Leon Christian | ID: 26478
-- Assignment 6: Guarding the Registrar Data – Triggers
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- TRIGGER: trg_enrollments_audit
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R7
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action CHAR(1);
BEGIN
    IF INSERTING THEN
        v_action := 'I';
    ELSIF UPDATING THEN
        v_action := 'U';
    ELSIF DELETING THEN
        v_action := 'D';
    END IF;
    
    INSERT INTO enrollment_audit (
        audit_id, enrollment_id, student_id, course_id, action,
        old_status, new_status, old_score, new_score, old_grade, new_grade,
        changed_by, changed_at
    ) VALUES (
        enrollment_audit_seq.NEXTVAL,
        COALESCE(:NEW.enrollment_id, :OLD.enrollment_id),
        COALESCE(:NEW.student_id, :OLD.student_id),
        COALESCE(:NEW.course_id, :OLD.course_id),
        v_action,
        :OLD.status, :NEW.status,
        :OLD.score, :NEW.score,
        :OLD.grade, :NEW.grade,
        USER, SYSTIMESTAMP
    );
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER: trg_students_status_cascade
-- Table : STUDENTS
-- Timing : AFTER | Level: ROW
-- Events : UPDATE OF status
-- Rules : R8
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status != 'Active')
DECLARE
    v_dropped_count NUMBER;
BEGIN
    UPDATE enrollments 
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id 
      AND status = reg_constants_pkg.c_status_active;
    
    v_dropped_count := SQL%ROWCOUNT;
    
    IF v_dropped_count > 0 THEN
        DBMS_OUTPUT.PUT_LINE('Cascade: ' || v_dropped_count || 
            ' enrollment(s) for student ' || :NEW.student_id || 
            ' set to Dropped due to status change to ' || :NEW.status);
    END IF;
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER: trg_enrollments_capacity
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules : R4
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
    v_over_by     NUMBER;
BEGIN
    -- Find any course where Active enrollments exceed max_students
    FOR r_violation IN (
        SELECT c.course_code, COUNT(e.enrollment_id) - c.max_students AS over_by
        FROM courses c
        JOIN enrollments e ON c.course_id = e.course_id
        WHERE e.status = reg_constants_pkg.c_status_active
        GROUP BY c.course_code, c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    ) LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r_violation.course_code || ' has ' || r_violation.over_by || 
            ' more active enrollment(s) than capacity allows'
        );
    END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER: trg_enrollments_maintenance
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R10
-- Author : Leon Christian | ID: 26478
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
DECLARE
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'System is in maintenance mode. No changes to enrollments allowed.'
        );
    END IF;
END trg_enrollments_maintenance;
/

-- ===========================================
-- VERIFICATION TEST BLOCK
-- Tests each trigger with valid and invalid scenarios.
-- All tests run in a single transaction ending with ROLLBACK.
-- ===========================================
DECLARE
    v_new_student_id NUMBER;
    v_new_enroll_id  NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Testing Phase 3 Triggers ===');
    
    -- The supplied schema has no STUDENTS_SEQ; allocate a test ID from current
    -- data instead of depending on a sequence that may not exist.
    SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_student_id FROM students;

    -- Test T1: Audit trigger fires on INSERT
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_student_id, 'Test', 'User', 'test.user@email.com');
        
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, v_new_student_id, 101);
        
        SELECT MAX(enrollment_id) INTO v_new_enroll_id FROM enrollments;
        
        DECLARE
            v_audit_count NUMBER;
        BEGIN
            SELECT COUNT(*) INTO v_audit_count 
            FROM enrollment_audit 
            WHERE enrollment_id = v_new_enroll_id AND action = 'I';
            
            IF v_audit_count = 1 THEN
                DBMS_OUTPUT.PUT_LINE('T1 PASS: Audit row created for INSERT');
            ELSE
                DBMS_OUTPUT.PUT_LINE('T1 FAIL: Expected 1 audit row, got ' || v_audit_count);
            END IF;
        END;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('T1 FAIL: ' || SQLERRM);
    END;
    
    -- Test T2: Audit trigger fires on UPDATE
    BEGIN
        UPDATE enrollments SET score = 85 WHERE enrollment_id = v_new_enroll_id;
        
        DECLARE
            v_audit_count NUMBER;
        BEGIN
            SELECT COUNT(*) INTO v_audit_count 
            FROM enrollment_audit 
            WHERE enrollment_id = v_new_enroll_id AND action = 'U';
            
            IF v_audit_count = 1 THEN
                DBMS_OUTPUT.PUT_LINE('T2 PASS: Audit row created for UPDATE');
            ELSE
                DBMS_OUTPUT.PUT_LINE('T2 FAIL: Expected 1 audit row, got ' || v_audit_count);
            END IF;
        END;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('T2 FAIL: ' || SQLERRM);
    END;
    
    -- Test T3: Audit trigger fires on DELETE
    BEGIN
        DELETE FROM enrollments WHERE enrollment_id = v_new_enroll_id;
        
        DECLARE
            v_audit_count NUMBER;
        BEGIN
            SELECT COUNT(*) INTO v_audit_count 
            FROM enrollment_audit 
            WHERE enrollment_id = v_new_enroll_id AND action = 'D';
            
            IF v_audit_count = 1 THEN
                DBMS_OUTPUT.PUT_LINE('T3 PASS: Audit row created for DELETE');
            ELSE
                DBMS_OUTPUT.PUT_LINE('T3 FAIL: Expected 1 audit row, got ' || v_audit_count);
            END IF;
        END;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('T3 FAIL: ' || SQLERRM);
    END;
    
    -- Test T4: Cascade trigger fires when student status changes
    BEGIN
        -- First ensure student has an active enrollment
        INSERT INTO enrollments (enrollment_id, student_id, course_id, status)
        VALUES (enrollment_seq.NEXTVAL, v_new_student_id, 102, 'Active');
        
        UPDATE students SET status = 'Graduated' WHERE student_id = v_new_student_id;
        
        DECLARE
            v_dropped_count NUMBER;
        BEGIN
            SELECT COUNT(*) INTO v_dropped_count 
            FROM enrollments 
            WHERE student_id = v_new_student_id AND status = 'Dropped';
            
            IF v_dropped_count >= 1 THEN
                DBMS_OUTPUT.PUT_LINE('T4 PASS: Enrollment(s) cascaded to Dropped');
            ELSE
                DBMS_OUTPUT.PUT_LINE('T4 FAIL: Expected >=1 dropped enrollment, got ' || v_dropped_count);
            END IF;
        END;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('T4 FAIL: ' || SQLERRM);
    END;
    
    -- Test T5: Maintenance mode blocks changes
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1001, 101);
        
        DBMS_OUTPUT.PUT_LINE('T5 FAIL: Should have been blocked by maintenance mode');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
            DBMS_OUTPUT.PUT_LINE('T5 PASS: Maintenance mode blocked insert (-20108)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('T5 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- Turn off maintenance mode
    trg_support_pkg.set_maintenance_mode(FALSE);
    
    -- Rollback all test changes
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('All test changes rolled back successfully.');
END;
/