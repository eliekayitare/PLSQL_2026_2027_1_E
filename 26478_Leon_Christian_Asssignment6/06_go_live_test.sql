-- ============================================================================
-- PHASE 5: Go-Live Test (Plain SQL Attacks)
-- Student: Leon Christian | ID: 26478
-- Assignment 6: Guarding the Registrar Data – Triggers
-- ============================================================================

SET SERVEROUTPUT ON;

DECLARE
    v_new_student_id NUMBER;
    v_new_enroll_id  NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('ASSIGNMENT 6 GO-LIVE TEST');
    DBMS_OUTPUT.PUT_LINE('Testing triggers with PLAIN SQL statements');
    DBMS_OUTPUT.PUT_LINE('========================================');
    
    -- ==========================================
    -- G1: Fix all grade mismatches at once
    -- Expected: 71 rows updated; Phase 0 mismatch query returns 0
    -- ==========================================
    BEGIN
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        DBMS_OUTPUT.PUT_LINE('G1 PASS: ' || SQL%ROWCOUNT || ' rows updated (grades recalculated)');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G1 FAIL: ' || SQLERRM);
    END;
    
    -- ==========================================
    -- G2: Insert student with messy data
    -- Expected: Stored as Jane / Doe / jane.doe@email.com / Active
    -- ==========================================
    SELECT NVL(MAX(student_id), 0) + 1 INTO v_new_student_id FROM students;

    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_student_id, 'jane', ' DOE ', 'Jane.Doe@Email.com');
        
        DECLARE
            v_fn students.first_name%TYPE;
            v_ln students.last_name%TYPE;
            v_em students.email%TYPE;
            v_st students.status%TYPE;
        BEGIN
            SELECT first_name, last_name, email, status 
            INTO v_fn, v_ln, v_em, v_st
            FROM students WHERE student_id = v_new_student_id;
            
            IF v_fn = 'Jane' AND v_ln = 'Doe' AND v_em = 'jane.doe@email.com' AND v_st = 'Active' THEN
                DBMS_OUTPUT.PUT_LINE('G2 PASS: Data cleaned correctly by trg_students_validate');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G2 FAIL: Got fn=' || v_fn || ', ln=' || v_ln || ', em=' || v_em || ', st=' || v_st);
            END IF;
        END;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G2 FAIL: ' || SQLERRM);
    END;
    
    -- ==========================================
    -- G3: Insert student with invalid email
    -- Expected: -20101
    -- ==========================================
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_new_student_id + 1, 'Test', 'User', 'invalid-email-no-at-sign');
        DBMS_OUTPUT.PUT_LINE('G3 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G3 PASS: Invalid email rejected (-20101)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G3 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- ==========================================
    -- G4: Update student with invalid status
    -- Expected: -20101
    -- ==========================================
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
            DBMS_OUTPUT.PUT_LINE('G4 PASS: Invalid status rejected (-20101)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G4 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- ==========================================
    -- G5: Insert enrollment without date/status
    -- Expected: Auto-filled with SYSDATE and 'Active'
    -- ==========================================
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1010, 103);
        
        SELECT MAX(enrollment_id) INTO v_new_enroll_id FROM enrollments;
        
        DECLARE
            v_date enrollments.enrollment_date%TYPE;
            v_stat enrollments.status%TYPE;
        BEGIN
            SELECT enrollment_date, status INTO v_date, v_stat
            FROM enrollments WHERE enrollment_id = v_new_enroll_id;
            
            IF v_date IS NOT NULL AND v_stat = 'Active' THEN
                DBMS_OUTPUT.PUT_LINE('G5 PASS: Defaults applied by trg_enrollments_before_insert');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G5 FAIL: Got date=' || v_date || ', status=' || v_stat);
            END IF;
        END;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G5 FAIL: ' || SQLERRM);
    END;
    
    -- ==========================================
    -- G6: Enroll low-GPA student in 500-level course
    -- Expected: -20109
    -- ==========================================
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G6 PASS: GPA too low for 500-level (-20109)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G6 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- ==========================================
    -- G7: Suspend student -> cascade drop enrollments
    -- Expected: 1 enrollment set to Dropped
    -- ==========================================
    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
        
        DECLARE
            v_dropped NUMBER;
        BEGIN
            SELECT COUNT(*) INTO v_dropped 
            FROM enrollments 
            WHERE student_id = 1049 AND status = 'Dropped';
            
            IF v_dropped >= 1 THEN
                DBMS_OUTPUT.PUT_LINE('G7 PASS: Cascade trigger fired (' || v_dropped || ' dropped)');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G7 FAIL: Expected >=1 dropped, got ' || v_dropped);
            END IF;
        END;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G7 FAIL: ' || SQLERRM);
    END;
    
    -- ==========================================
    -- G8: Enroll suspended student
    -- Expected: -20102
    -- ==========================================
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
            DBMS_OUTPUT.PUT_LINE('G8 PASS: Student not active (-20102)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G8 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- ==========================================
    -- G9: Reduce course capacity to match current enrollments
    -- Expected: Allowed (3 Active enrollments)
    -- ==========================================
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G9 PASS: Capacity reduced to match enrollments');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G9 FAIL: ' || SQLERRM);
    END;
    
    -- ==========================================
    -- G10: Try to over-enroll full course
    -- Expected: -20103
    -- ==========================================
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_full THEN
            DBMS_OUTPUT.PUT_LINE('G10 PASS: Course full (-20103)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G10 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- ==========================================
    -- G11: Reduce capacity below current enrollments
    -- Expected: -20107
    -- ==========================================
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
            DBMS_OUTPUT.PUT_LINE('G11 PASS: Capacity too low (-20107)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G11 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- ==========================================
    -- G12: Record valid score via plain SQL
    -- Expected: Rounded to 87.5, grade B
    -- ==========================================
    BEGIN
        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_new_enroll_id;
        
        DECLARE
            v_sc enrollments.score%TYPE;
            v_gr enrollments.grade%TYPE;
        BEGIN
            SELECT score, grade INTO v_sc, v_gr 
            FROM enrollments WHERE enrollment_id = v_new_enroll_id;
            
            IF v_sc = 87.5 AND v_gr = 'B' THEN
                DBMS_OUTPUT.PUT_LINE('G12 PASS: Score rounded and grade derived');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G12 FAIL: Got score=' || v_sc || ', grade=' || v_gr);
            END IF;
        END;
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('G12 FAIL: ' || SQLERRM);
    END;
    
    -- ==========================================
    -- G13: Invalid score via plain SQL
    -- Expected: -20104
    -- ==========================================
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
            DBMS_OUTPUT.PUT_LINE('G13 PASS: Invalid score rejected (-20104)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G13 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- ==========================================
    -- G14: Grade-only change via plain SQL
    -- Expected: -20105
    -- ==========================================
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
            DBMS_OUTPUT.PUT_LINE('G14 PASS: Grade-only change rejected (-20105)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G14 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- ==========================================
    -- G15: Delete course with enrollments
    -- Expected: -20106
    -- ==========================================
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15 FAIL: Should have been rejected');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
            DBMS_OUTPUT.PUT_LINE('G15 PASS: Course in use (-20106)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G15 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    -- ==========================================
    -- G16: Maintenance mode blocks changes
    -- Expected: -20108
    -- ==========================================
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        
        DELETE FROM enrollments WHERE enrollment_id = 75;
        
        DBMS_OUTPUT.PUT_LINE('G16 FAIL: Should have been blocked');
    EXCEPTION WHEN OTHERS THEN
        IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
            DBMS_OUTPUT.PUT_LINE('G16 PASS: Maintenance mode blocked delete (-20108)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G16 FAIL: Wrong error: ' || SQLERRM);
        END IF;
    END;
    
    trg_support_pkg.set_maintenance_mode(FALSE);
    
    -- ==========================================
    -- G17: Audit report before rollback
    -- ==========================================
    DBMS_OUTPUT.PUT_LINE('');
    report_pkg.audit_report(SYSTIMESTAMP - INTERVAL '1' HOUR);
    
    -- ==========================================
    -- ROLLBACK all test changes
    -- ==========================================
    ROLLBACK;
    
    -- ==========================================
    -- G18: Verify cleanup
    -- ==========================================
    DECLARE
        v_enroll_count NUMBER;
        v_student_count NUMBER;
        v_course_max   courses.max_students%TYPE;
        v_audit_count  NUMBER;
    BEGIN
        SELECT COUNT(*) INTO v_enroll_count FROM enrollments;
        SELECT COUNT(*) INTO v_student_count FROM students;
        SELECT max_students INTO v_course_max FROM courses WHERE course_id = 115;
        SELECT COUNT(*) INTO v_audit_count FROM enrollment_audit;
        
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('--- Post-Rollback Verification ---');
        DBMS_OUTPUT.PUT_LINE('Enrollments: ' || v_enroll_count || ' (Expected: 75)');
        DBMS_OUTPUT.PUT_LINE('Students: ' || v_student_count || ' (Expected: 50)');
        DBMS_OUTPUT.PUT_LINE('Course 115 max_students: ' || v_course_max || ' (Expected: 35)');
        DBMS_OUTPUT.PUT_LINE('Audit rows: ' || v_audit_count || ' (Expected: 0)');
        
        IF v_enroll_count = 75 AND v_student_count = 50 
           AND v_course_max = 35 AND v_audit_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('✅ CLEANUP SUCCESSFUL - Database restored to original state');
        ELSE
            DBMS_OUTPUT.PUT_LINE('❌ CLEANUP FAILED - Manual intervention required');
        END IF;
    END;
    
    DBMS_OUTPUT.PUT_LINE('');
    DBMS_OUTPUT.PUT_LINE('========================================');
    DBMS_OUTPUT.PUT_LINE('GO-LIVE TEST COMPLETED');
    DBMS_OUTPUT.PUT_LINE('========================================');
END;
/