-- ============================================================================
-- PHASE 4: report_pkg.audit_report - Audit Trail Reporting
-- Student: Leon Christian | ID: 26478
-- Assignment 6: Guarding the Registrar Data – Triggers
-- ============================================================================

SET SERVEROUTPUT ON;

-- ===========================================
-- RECREATE PACKAGE SPECIFICATION: report_pkg
-- Adds audit_report procedure to existing interface.
-- ===========================================
CREATE OR REPLACE PACKAGE report_pkg IS
    -- Calculate tuition for given credits (R10)
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER;
    
    -- Calculate total tuition for a student (R10)
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER;
    
    -- Print detailed transcript for one student
    PROCEDURE student_transcript(p_student_id IN NUMBER);
    
    -- Print department course performance report
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
    
    -- NEW: Print audit trail for enrollments since p_since
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/

-- ===========================================
-- RECREATE PACKAGE BODY: report_pkg
-- Implements all public routines including audit_report.
-- ===========================================
CREATE OR REPLACE PACKAGE BODY report_pkg IS

    -- ===========================================
    -- FUNCTION: tuition_for_credits
    -- Purpose: Applies constant rate to credit count (R10).
    -- ===========================================
    FUNCTION tuition_for_credits(p_credits IN NUMBER) RETURN NUMBER IS
    BEGIN
        IF p_credits IS NULL THEN
            RETURN 0;
        END IF;
        RETURN p_credits * reg_constants_pkg.c_tuition_per_credit;
    END tuition_for_credits;

    -- ===========================================
    -- FUNCTION: tuition_for_student
    -- Purpose: Sums Active enrollment credits then calls tuition_for_credits (R10).
    -- ===========================================
    FUNCTION tuition_for_student(p_student_id IN NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER;
    BEGIN
        SELECT SUM(c.credits) INTO v_total_credits
        FROM enrollments e
        JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id 
          AND e.status = reg_constants_pkg.c_status_active;
        
        RETURN tuition_for_credits(NVL(v_total_credits, 0));
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN 0;
    END tuition_for_student;

    -- ===========================================
    -- PROCEDURE: student_transcript
    -- Purpose: Prints one line per enrollment + GPA/tuition summary.
    -- Uses cursor FOR loop over student's enrollments.
    -- ===========================================
    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_name VARCHAR2(61);
        v_gpa NUMBER;
        v_total_credits NUMBER := 0;
        v_tuition NUMBER;
    BEGIN
        v_name := reg_util_pkg.student_name(p_student_id);
        
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('STUDENT TRANSCRIPT: ' || v_name || ' (ID: ' || p_student_id || ')');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('Course', 12) || RPAD('Name', 35) || RPAD('Cr', 4) || RPAD('Score', 8) || 'Grade');
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
        
        FOR r_enr IN (
            SELECT c.course_code, c.course_name, c.credits, e.score, e.grade
            FROM enrollments e
            JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id
            ORDER BY c.course_code
        ) LOOP
            v_total_credits := v_total_credits + r_enr.credits;
            DBMS_OUTPUT.PUT_LINE(
                RPAD(r_enr.course_code, 12) || 
                RPAD(r_enr.course_name, 35) || 
                RPAD(TO_CHAR(r_enr.credits), 4) || 
                RPAD(NVL(TO_CHAR(r_enr.score), 'Not graded'), 8) || 
                NVL(r_enr.grade, '-')
            );
        END LOOP;
        
        -- Get current GPA and calculate tuition
        SELECT gpa INTO v_gpa FROM students WHERE student_id = p_student_id;
        v_tuition := tuition_for_student(p_student_id);
        
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Total Credits: ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Current GPA: ' || v_gpa);
        DBMS_OUTPUT.PUT_LINE('Tuition Due: ' || reg_util_pkg.format_rwf(v_tuition));
        DBMS_OUTPUT.PUT_LINE('========================================');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Student ID ' || p_student_id || ' not found.');
    END student_transcript;

    -- ===========================================
    -- PROCEDURE: course_report
    -- Purpose: Explicit outer cursor + parameterized inner cursor FOR loop.
    -- Prints seats left and grade distribution per course.
    -- ===========================================
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_courses IS
            SELECT course_id, course_code, course_name, instructor, max_students
            FROM courses
            WHERE p_department IS NULL OR department = p_department
            ORDER BY course_code;
            
        CURSOR c_enrollments(p_cid NUMBER) IS
            SELECT score FROM enrollments WHERE course_id = p_cid;
            
        r_course       c_courses%ROWTYPE;
        v_seats_left   NUMBER;
        v_graded       NUMBER;
        v_total_score  NUMBER;
        v_avg_score    NUMBER;
        v_label        VARCHAR2(20);
        v_a_count      NUMBER;
        v_b_count      NUMBER;
        v_c_count      NUMBER;
        v_d_count      NUMBER;
        v_f_count      NUMBER;
        v_dept_total   NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('COURSE PERFORMANCE REPORT');
        IF p_department IS NOT NULL THEN
            DBMS_OUTPUT.PUT_LINE('Department: ' || p_department);
        ELSE
            DBMS_OUTPUT.PUT_LINE('Department: ALL DEPARTMENTS');
        END IF;
        DBMS_OUTPUT.PUT_LINE('========================================');
        
        OPEN c_courses;
        LOOP
            FETCH c_courses INTO r_course;
            EXIT WHEN c_courses%NOTFOUND;
            
            -- Reset counters
            v_seats_left := reg_util_pkg.seats_left(r_course.course_id);
            v_graded := 0;
            v_total_score := 0;
            v_a_count := 0;
            v_b_count := 0;
            v_c_count := 0;
            v_d_count := 0;
            v_f_count := 0;
            
            -- Process enrollments
            FOR r_enr IN c_enrollments(r_course.course_id) LOOP
                IF r_enr.score IS NOT NULL THEN
                    v_graded := v_graded + 1;
                    v_total_score := v_total_score + r_enr.score;
                    
                    CASE reg_util_pkg.letter_grade(r_enr.score)
                        WHEN 'A' THEN v_a_count := v_a_count + 1;
                        WHEN 'B' THEN v_b_count := v_b_count + 1;
                        WHEN 'C' THEN v_c_count := v_c_count + 1;
                        WHEN 'D' THEN v_d_count := v_d_count + 1;
                        WHEN 'F' THEN v_f_count := v_f_count + 1;
                    END CASE;
                END IF;
            END LOOP;
            
            -- Calculate average and label
            IF v_graded > 0 THEN
                v_avg_score := ROUND(v_total_score / v_graded, 1);
                v_label := CASE
                    WHEN v_avg_score >= 85 THEN 'Strong'
                    WHEN v_avg_score >= 75 THEN 'Satisfactory'
                    ELSE 'Needs Attention'
                END;
            ELSE
                v_avg_score := 0;
                v_label := 'No results yet';
            END IF;
            
            -- Print course details
            DBMS_OUTPUT.PUT_LINE('----------------------------------------');
            DBMS_OUTPUT.PUT_LINE(r_course.course_code || ': ' || r_course.course_name);
            DBMS_OUTPUT.PUT_LINE('Instructor: ' || r_course.instructor);
            DBMS_OUTPUT.PUT_LINE('Seats Left: ' || v_seats_left || '/' || r_course.max_students);
            DBMS_OUTPUT.PUT_LINE('Graded: ' || v_graded || ' | Avg Score: ' || v_avg_score || ' | Label: ' || v_label);
            DBMS_OUTPUT.PUT_LINE('Distribution - A:' || v_a_count || ' B:' || v_b_count || ' C:' || v_c_count || ' D:' || v_d_count || ' F:' || v_f_count);
            
            v_dept_total := v_dept_total + v_graded;
        END LOOP;
        CLOSE c_courses;
        
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('TOTAL GRADED ENROLLMENTS: ' || v_dept_total);
        DBMS_OUTPUT.PUT_LINE('========================================');
    END course_report;

    -- ===========================================
    -- PROCEDURE: audit_report (NEW)
    -- Purpose: Prints audit trail for enrollments since p_since.
    -- Uses explicit outer cursor over distinct enrollments,
    -- inner cursor FOR loop over their audit rows.
    -- Counts I/U/D actions and prints summary.
    -- ===========================================
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        -- Outer cursor: distinct enrollments with audit activity since p_since
        CURSOR c_enrolled IS
            SELECT DISTINCT enrollment_id, student_id, course_id
            FROM enrollment_audit
            WHERE changed_at >= p_since
            ORDER BY enrollment_id;
            
        -- Inner cursor: audit rows for one enrollment, ordered by time
        CURSOR c_audit_rows(p_eid NUMBER) IS
            SELECT action, old_status, new_status, old_score, new_score, 
                   old_grade, new_grade, changed_by, changed_at
            FROM enrollment_audit
            WHERE enrollment_id = p_eid
            ORDER BY changed_at;
            
        r_enr      c_enrolled%ROWTYPE;
        r_audit    c_audit_rows%ROWTYPE;
        v_student_name VARCHAR2(61);
        v_course_code  VARCHAR2(10);
        v_inserts      NUMBER := 0;
        v_updates      NUMBER := 0;
        v_deletes      NUMBER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT');
        DBMS_OUTPUT.PUT_LINE('Since: ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('========================================');
        
        OPEN c_enrolled;
        LOOP
            FETCH c_enrolled INTO r_enr;
            EXIT WHEN c_enrolled%NOTFOUND;
            
            -- Get student name and course code for header
            v_student_name := reg_util_pkg.student_name(r_enr.student_id);
            BEGIN
                SELECT course_code INTO v_course_code 
                FROM courses WHERE course_id = r_enr.course_id;
            EXCEPTION
                WHEN NO_DATA_FOUND THEN
                    v_course_code := 'UNKNOWN';
            END;
            
            DBMS_OUTPUT.PUT_LINE('');
            DBMS_OUTPUT.PUT_LINE('Enrollment ' || r_enr.enrollment_id || ' | ' || 
                                 v_student_name || ' | ' || v_course_code);
            DBMS_OUTPUT.PUT_LINE('----------------------------------------');
            
            -- Process each audit row for this enrollment
            FOR r_audit IN c_audit_rows(r_enr.enrollment_id) LOOP
                -- Build change description based on action type
                DECLARE
                    v_change_desc VARCHAR2(200) := '';
                BEGIN
                    IF r_audit.action = 'I' THEN
                        v_change_desc := 'INSERT: status=' || NVL(r_audit.new_status, 'NULL') || 
                                         ', score=' || NVL(TO_CHAR(r_audit.new_score), 'NULL') || 
                                         ', grade=' || NVL(r_audit.new_grade, 'NULL');
                        v_inserts := v_inserts + 1;
                        
                    ELSIF r_audit.action = 'U' THEN
                        v_change_desc := 'UPDATE: ';
                        IF r_audit.old_score != r_audit.new_score OR 
                           (r_audit.old_score IS NULL AND r_audit.new_score IS NOT NULL) OR
                           (r_audit.old_score IS NOT NULL AND r_audit.new_score IS NULL) THEN
                            v_change_desc := v_change_desc || 'score ' || 
                                             NVL(TO_CHAR(r_audit.old_score), 'NULL') || ' -> ' || 
                                             NVL(TO_CHAR(r_audit.new_score), 'NULL') || ' | ';
                        END IF;
                        IF r_audit.old_grade != r_audit.new_grade OR 
                           (r_audit.old_grade IS NULL AND r_audit.new_grade IS NOT NULL) OR
                           (r_audit.old_grade IS NOT NULL AND r_audit.new_grade IS NULL) THEN
                            v_change_desc := v_change_desc || 'grade ' || 
                                             NVL(r_audit.old_grade, 'NULL') || ' -> ' || 
                                             NVL(r_audit.new_grade, 'NULL') || ' | ';
                        END IF;
                        IF r_audit.old_status != r_audit.new_status OR 
                           (r_audit.old_status IS NULL AND r_audit.new_status IS NOT NULL) OR
                           (r_audit.old_status IS NOT NULL AND r_audit.new_status IS NULL) THEN
                            v_change_desc := v_change_desc || 'status ' || 
                                             NVL(r_audit.old_status, 'NULL') || ' -> ' || 
                                             NVL(r_audit.new_status, 'NULL') || ' | ';
                        END IF;
                        -- Remove trailing ' | ' if present
                        IF SUBSTR(v_change_desc, -3) = ' | ' THEN
                            v_change_desc := SUBSTR(v_change_desc, 1, LENGTH(v_change_desc) - 3);
                        END IF;
                        v_updates := v_updates + 1;
                        
                    ELSIF r_audit.action = 'D' THEN
                        v_change_desc := 'DELETE: status=' || NVL(r_audit.old_status, 'NULL') || 
                                         ', score=' || NVL(TO_CHAR(r_audit.old_score), 'NULL') || 
                                         ', grade=' || NVL(r_audit.old_grade, 'NULL');
                        v_deletes := v_deletes + 1;
                    END IF;
                    
                    -- Print audit line
                    DBMS_OUTPUT.PUT_LINE(
                        RPAD(r_audit.action, 4) || ' | ' || v_change_desc || 
                        ' | by ' || r_audit.changed_by || 
                        ' at ' || TO_CHAR(r_audit.changed_at, 'HH24:MI:SS')
                    );
                END;
            END LOOP;
        END LOOP;
        CLOSE c_enrolled;
        
        -- Print summary counts
        DBMS_OUTPUT.PUT_LINE('');
        DBMS_OUTPUT.PUT_LINE('========================================');
        DBMS_OUTPUT.PUT_LINE('SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Inserts: ' || v_inserts);
        DBMS_OUTPUT.PUT_LINE('Updates: ' || v_updates);
        DBMS_OUTPUT.PUT_LINE('Deletes: ' || v_deletes);
        DBMS_OUTPUT.PUT_LINE('Total audit rows: ' || (v_inserts + v_updates + v_deletes));
        DBMS_OUTPUT.PUT_LINE('========================================');
    END audit_report;

END report_pkg;
/

-- ===========================================
-- VERIFICATION TEST BLOCK
-- Tests audit_report against Phase 3 test data.
-- Must be run AFTER Phase 3 tests but BEFORE rollback.
-- For final submission, this will be called from Go-Live test.
-- ===========================================
DECLARE
BEGIN
    DBMS_OUTPUT.PUT_LINE('=== Testing report_pkg.audit_report ===');
    
    -- Call audit_report for last hour (covers Phase 3 test changes)
    report_pkg.audit_report(SYSTIMESTAMP - INTERVAL '1' HOUR);
    
    DBMS_OUTPUT.PUT_LINE('Test completed.');
END;
/