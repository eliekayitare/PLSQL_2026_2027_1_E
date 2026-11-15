-- ============================================================================
-- PACKAGE   : registrar_pkg
-- PHASE     : Phase 3 - Core Operations, Private Routines, State and Init
-- COURSE    : INSY 8311 - Database Development with PL/SQL
-- AUTHOR    : Ineza Daniella | ID: 26897
-- TARGET    : Oracle Database 21c XE (PDB: XEPDB1 / Schema: LECTURER)
-- PURPOSE   : Core operational package managing student enrollments, course
--             eligibility validation, score recording, GPA recalculations,
--             audit logging, and in-memory session performance state (Rules R1-R9).
-- ============================================================================

SET DEFINE OFF;
SET SERVEROUTPUT ON SIZE UNLIMITED;

-- ============================================================================
-- PACKAGE SPECIFICATION
-- Public Interface: Exposes only business procedures required by callers.
-- Private helper routines (can_enroll, log_action) and counters remain hidden.
-- ============================================================================
CREATE OR REPLACE PACKAGE registrar_pkg AS

    -- Procedure 1: Enroll student by Course ID (Version 1)
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_id   IN  NUMBER,
        p_message     OUT VARCHAR2
    );

    -- Procedure 2: Enroll student by Course Code (Version 2 - Overloaded)
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    );

    -- Procedure 3: Record and validate student course score
    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    );

    -- Procedure 4: Recalculate cumulative GPA based on graded enrollments
    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    );

    -- Procedure 5: Print summary of session metrics and start time
    PROCEDURE print_session_summary;

    -- Procedure 6: Reset session counters to zero
    PROCEDURE reset_session;

END registrar_pkg;
/

-- Verify spec compilation
SHOW ERRORS PACKAGE registrar_pkg;


-- ============================================================================
-- PACKAGE BODY
-- Implementation of public procedures, private routines, session state,
-- and package initialization section.
-- ============================================================================
CREATE OR REPLACE PACKAGE BODY registrar_pkg AS

    -- ========================================================================
    -- PRIVATE PACKAGE STATE (Session Variables)
    -- Preserved in PGA per user session; not accessible outside the package.
    -- ========================================================================
    g_session_start_time    TIMESTAMP;
    g_current_semester      VARCHAR2(20);
    g_enrolled_count        NUMBER := 0;
    g_enroll_rejected_count NUMBER := 0;
    g_score_saved_count     NUMBER := 0;
    g_score_rejected_count  NUMBER := 0;
    g_gpa_update_count      NUMBER := 0;

    -- ========================================================================
    -- PRIVATE ROUTINE: log_action
    -- Purpose : Inserts audit record into REGISTRAR_LOG per Rule R8.
    --           Packaged routines do not COMMIT or ROLLBACK (Rule R9).
    -- ========================================================================
    PROCEDURE log_action(
        p_action     IN VARCHAR2,
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER,
        p_details    IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO registrar_log (
            log_id,
            action,
            student_id,
            course_id,
            details,
            logged_by,
            logged_at
        ) VALUES (
            registrar_log_seq.NEXTVAL,
            p_action,
            p_student_id,
            p_course_id,
            SUBSTR(p_details, 1, 400),
            USER,
            SYSDATE
        );
    END log_action;

    -- ========================================================================
    -- PRIVATE ROUTINE: can_enroll
    -- Purpose : Validates enrollment eligibility in exact required order:
    --           1. STUDENT NOT FOUND
    --           2. STUDENT NOT ACTIVE (Rule R1)
    --           3. COURSE NOT FOUND
    --           4. ALREADY ENROLLED (Rule R2)
    --           5. COURSE FULL (Rule R3)
    --           6. GPA TOO LOW (Rule R4 - 500-level courses require GPA >= 3.0)
    -- Returns : 'OK' if eligible, or specific rejection reason.
    -- ========================================================================
    FUNCTION can_enroll(
        p_student_id IN NUMBER,
        p_course_id  IN NUMBER
    ) RETURN VARCHAR2 IS
        v_student_status  students.status%TYPE;
        v_student_gpa     students.gpa%TYPE;
        v_course_code     courses.course_code%TYPE;
        v_seats           NUMBER;
        v_already_cnt     NUMBER;
    BEGIN
        -- 1. Check student existence
        BEGIN
            SELECT status, gpa
            INTO v_student_status, v_student_gpa
            FROM students
            WHERE student_id = p_student_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'STUDENT NOT FOUND';
        END;

        -- 2. Check student status (Rule R1)
        IF v_student_status IS NULL OR v_student_status != reg_constants_pkg.c_status_active THEN
            RETURN 'STUDENT NOT ACTIVE';
        END IF;

        -- 3. Check course existence
        BEGIN
            SELECT course_code
            INTO v_course_code
            FROM courses
            WHERE course_id = p_course_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RETURN 'COURSE NOT FOUND';
        END;

        -- 4. Check already enrolled (Rule R2)
        SELECT COUNT(*)
        INTO v_already_cnt
        FROM enrollments
        WHERE student_id = p_student_id
          AND course_id = p_course_id
          AND status = reg_constants_pkg.c_status_active;

        IF v_already_cnt > 0 THEN
            RETURN 'ALREADY ENROLLED';
        END IF;

        -- 5. Check course capacity (Rule R3)
        v_seats := reg_util_pkg.seats_left(p_course_id);
        IF v_seats IS NULL OR v_seats <= 0 THEN
            RETURN 'COURSE FULL';
        END IF;

        -- 6. Check GPA requirement for 500-level courses (Rule R4)
        -- Identify 500-level courses (e.g., CS501, or numeric part >= 500)
        IF REGEXP_LIKE(v_course_code, '[5-9][0-9]{2}') THEN
            IF v_student_gpa IS NULL OR v_student_gpa < reg_constants_pkg.c_min_gpa_500 THEN
                RETURN 'GPA TOO LOW';
            END IF;
        END IF;

        -- All checks passed successfully
        RETURN 'OK';
    END can_enroll;


    -- ========================================================================
    -- PUBLIC PROCEDURE: enroll_student (Version 1 - by Course ID)
    -- Purpose : Enrolls eligible student in course using course_id.
    -- ========================================================================
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_id   IN  NUMBER,
        p_message     OUT VARCHAR2
    ) IS
        v_eligibility   VARCHAR2(100);
        v_student_name  VARCHAR2(100);
        v_course_code   courses.course_code%TYPE;
    BEGIN
        v_eligibility := can_enroll(p_student_id, p_course_id);

        IF v_eligibility = 'OK' THEN
            -- Insert active enrollment record using enrollment sequence
            INSERT INTO enrollments (
                enrollment_id,
                student_id,
                course_id,
                enrollment_date,
                status
            ) VALUES (
                enrollment_seq.NEXTVAL,
                p_student_id,
                p_course_id,
                SYSDATE,
                reg_constants_pkg.c_status_active
            );

            v_student_name := reg_util_pkg.student_name(p_student_id);
            SELECT course_code INTO v_course_code FROM courses WHERE course_id = p_course_id;

            p_message := 'Enrolled: ' || v_student_name || ' in ' || v_course_code || ' (' || g_current_semester || ')';
            log_action(reg_constants_pkg.c_action_enroll, p_student_id, p_course_id, p_message);
            g_enrolled_count := g_enrolled_count + 1;
        ELSE
            p_message := 'Rejected: ' || v_eligibility;
            log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, p_course_id, p_message);
            g_enroll_rejected_count := g_enroll_rejected_count + 1;
        END IF;
    END enroll_student;


    -- ========================================================================
    -- PUBLIC PROCEDURE: enroll_student (Version 2 - by Course Code)
    -- Purpose : Resolves course_code to course_id and delegates to Version 1.
    -- ========================================================================
    PROCEDURE enroll_student(
        p_student_id  IN  NUMBER,
        p_course_code IN  VARCHAR2,
        p_message     OUT VARCHAR2
    ) IS
        v_course_id courses.course_id%TYPE;
    BEGIN
        BEGIN
            SELECT course_id
            INTO v_course_id
            FROM courses
            WHERE UPPER(TRIM(course_code)) = UPPER(TRIM(p_course_code));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: COURSE NOT FOUND';
                log_action(reg_constants_pkg.c_action_enroll_rejected, p_student_id, NULL, p_message);
                g_enroll_rejected_count := g_enroll_rejected_count + 1;
                RETURN;
        END;

        -- Delegate to Version 1 (by Course ID) so business logic exists once
        enroll_student(p_student_id, v_course_id, p_message);
    END enroll_student;


    -- ========================================================================
    -- PUBLIC PROCEDURE: record_score
    -- Purpose : Validates score (0-100), rounds to nearest 0.5 (R5), derives
    --           letter grade (R6), updates enrollment, logs action (R8).
    -- ========================================================================
    PROCEDURE record_score(
        p_enrollment_id IN  NUMBER,
        p_score         IN  NUMBER,
        p_message       OUT VARCHAR2
    ) IS
        v_student_id    enrollments.student_id%TYPE;
        v_course_id     enrollments.course_id%TYPE;
        v_rounded_score NUMBER;
        v_letter_grade  VARCHAR2(2);
    BEGIN
        -- Verify enrollment existence
        BEGIN
            SELECT student_id, course_id
            INTO v_student_id, v_course_id
            FROM enrollments
            WHERE enrollment_id = p_enrollment_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                p_message := 'Rejected: ENROLLMENT NOT FOUND';
                log_action(reg_constants_pkg.c_action_score_rejected, NULL, NULL, p_message);
                g_score_rejected_count := g_score_rejected_count + 1;
                RETURN;
        END;

        -- Validate score boundaries (0 to 100) per Rule R5
        IF p_score IS NULL OR p_score < reg_constants_pkg.c_min_score OR p_score > reg_constants_pkg.c_max_score THEN
            p_message := 'Rejected, score unchanged';
            log_action(reg_constants_pkg.c_action_score_rejected, v_student_id, v_course_id, 
                       p_message || ': Score ' || NVL(TO_CHAR(p_score), 'NULL') || ' out of valid range (0-100)');
            g_score_rejected_count := g_score_rejected_count + 1;
            RETURN;
        END IF;

        -- Round to nearest 0.5 and compute letter grade
        v_rounded_score := reg_util_pkg.round_score(p_score);
        v_letter_grade  := reg_util_pkg.letter_grade(v_rounded_score);

        -- Update enrollment record
        UPDATE enrollments
        SET score = v_rounded_score,
            grade = v_letter_grade
        WHERE enrollment_id = p_enrollment_id;

        p_message := 'Score saved: ' || TO_CHAR(v_rounded_score, 'FM990.0') || ' (' || v_letter_grade || ')';
        log_action(reg_constants_pkg.c_action_score, v_student_id, v_course_id, p_message);
        g_score_saved_count := g_score_saved_count + 1;
    END record_score;


    -- ========================================================================
    -- PUBLIC PROCEDURE: recalculate_gpa
    -- Purpose : Recalculates student cumulative GPA = (avg score / 25),
    --           capped at 4.00, rounded to 2 decimals, only if >= 1 graded course (R7).
    -- ========================================================================
    PROCEDURE recalculate_gpa(
        p_student_id IN  NUMBER,
        p_old_gpa    OUT NUMBER,
        p_new_gpa    OUT NUMBER
    ) IS
        v_graded_count NUMBER := 0;
        v_avg_score    NUMBER;
        v_calc_gpa     NUMBER;
    BEGIN
        -- Retrieve current GPA
        SELECT gpa
        INTO p_old_gpa
        FROM students
        WHERE student_id = p_student_id;

        -- Calculate count and average of graded enrollments
        SELECT COUNT(score), AVG(score)
        INTO v_graded_count, v_avg_score
        FROM enrollments
        WHERE student_id = p_student_id
          AND score IS NOT NULL;

        -- Recalculate only if at least one course is graded (Rule R7)
        IF v_graded_count > 0 THEN
            v_calc_gpa := ROUND(v_avg_score / reg_constants_pkg.c_gpa_divisor, 2);
            IF v_calc_gpa > reg_constants_pkg.c_max_gpa THEN
                v_calc_gpa := reg_constants_pkg.c_max_gpa;
            END IF;
            p_new_gpa := v_calc_gpa;

            UPDATE students
            SET gpa = p_new_gpa
            WHERE student_id = p_student_id;

            log_action(reg_constants_pkg.c_action_gpa_update, p_student_id, NULL,
                       'GPA updated from ' || TO_CHAR(p_old_gpa, 'FM9.00') || ' to ' || TO_CHAR(p_new_gpa, 'FM9.00'));
            g_gpa_update_count := g_gpa_update_count + 1;
        ELSE
            p_new_gpa := p_old_gpa;
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            p_old_gpa := NULL;
            p_new_gpa := NULL;
    END recalculate_gpa;


    -- ========================================================================
    -- PUBLIC PROCEDURE: print_session_summary
    -- Purpose : Outputs in-memory session counters and start timestamp.
    -- ========================================================================
    PROCEDURE print_session_summary IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('REGISTRAR MODULE 2.0 - SESSION SUMMARY');
        DBMS_OUTPUT.PUT_LINE('Session Started : ' || TO_CHAR(g_session_start_time, 'YYYY-MM-DD HH24:MI:SS'));
        DBMS_OUTPUT.PUT_LINE('Enrolled        : ' || g_enrolled_count);
        DBMS_OUTPUT.PUT_LINE('Rejected        : ' || g_enroll_rejected_count);
        DBMS_OUTPUT.PUT_LINE('Scores saved    : ' || g_score_saved_count);
        DBMS_OUTPUT.PUT_LINE('Scores rejected : ' || g_score_rejected_count);
        DBMS_OUTPUT.PUT_LINE('GPA updates     : ' || g_gpa_update_count);
        DBMS_OUTPUT.PUT_LINE('Summary Line    : Enrolled ' || g_enrolled_count || 
                             ', Rejected ' || g_enroll_rejected_count || 
                             ', Scores saved ' || g_score_saved_count || 
                             ', Scores rejected ' || g_score_rejected_count || 
                             ', GPA updates ' || g_gpa_update_count);
        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------');
    END print_session_summary;


    -- ========================================================================
    -- PUBLIC PROCEDURE: reset_session
    -- Purpose : Resets in-memory activity counters back to zero.
    -- ========================================================================
    PROCEDURE reset_session IS
    BEGIN
        g_enrolled_count        := 0;
        g_enroll_rejected_count := 0;
        g_score_saved_count     := 0;
        g_score_rejected_count  := 0;
        g_gpa_update_count      := 0;
        DBMS_OUTPUT.PUT_LINE('All session counters have been reset to 0.');
    END reset_session;


    -- ========================================================================
    -- PACKAGE INITIALIZATION SECTION
    -- Runs once per session upon first reference to package.
    -- ========================================================================
BEGIN
    g_session_start_time := SYSTIMESTAMP;
    
    BEGIN
        SELECT semester
        INTO g_current_semester
        FROM courses
        WHERE ROWNUM = 1;
    EXCEPTION
        WHEN OTHERS THEN
            g_current_semester := 'Fall 2024';
    END;

    DBMS_OUTPUT.PUT_LINE('registrar_pkg loaded for ' || g_current_semester);

END registrar_pkg;
/

-- Verify body compilation
SHOW ERRORS PACKAGE BODY registrar_pkg;

COLUMN object_name FORMAT A20
COLUMN object_type FORMAT A15
COLUMN status FORMAT A10
SELECT object_name, object_type, status
FROM user_objects
WHERE object_name = 'REGISTRAR_PKG';
