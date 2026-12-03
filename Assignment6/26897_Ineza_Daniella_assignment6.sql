SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 100;
SET DEFINE OFF;
SET FEEDBACK ON;

-- ============================================================================
-- COURSE CODE & NAME: INSY 8311 – Database Development with PL/SQL
-- ASSIGNMENT 6 (PROJECT): Guarding the Registrar Data – Triggers
-- STUDENT NAME: Ineza Daniella
-- STUDENT ID: 26897
-- FILE NAME: 26897_Ineza_Daniella_assignment6.sql
-- TARGET SCHEMA: Oracle Database 21c XE (PDB: XEPDB1 / User: LECTURER)
-- ============================================================================


-- ============================================================================
-- PHASE 0: SETUP AND SQL BASELINE (10 pts)
-- ============================================================================

-- ============================================================================
-- PHASE 0.1: Idempotent Setup of ENROLLMENT_AUDIT and ENROLLMENT_AUDIT_SEQ
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Creates the audit table and sequence if they do not yet exist.
-- ============================================================================
DECLARE
    v_table_exists    NUMBER := 0;
    v_sequence_exists NUMBER := 0;
BEGIN
    SELECT COUNT(*) INTO v_table_exists
    FROM user_tables
    WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_table_exists = 0 THEN
        EXECUTE IMMEDIATE '
            CREATE TABLE enrollment_audit (
                audit_id      NUMBER PRIMARY KEY,
                enrollment_id NUMBER,
                student_id    NUMBER,
                course_id     NUMBER,
                action        CHAR(1) NOT NULL CHECK (action IN (''I'', ''U'', ''D'')),
                old_status    VARCHAR2(20),
                new_status    VARCHAR2(20),
                old_score     NUMBER(5,2),
                new_score     NUMBER(5,2),
                old_grade     VARCHAR2(2),
                new_grade     VARCHAR2(2),
                changed_by    VARCHAR2(30) DEFAULT USER,
                changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP
            )';
        DBMS_OUTPUT.PUT_LINE('Table ENROLLMENT_AUDIT created successfully.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Table ENROLLMENT_AUDIT already exists. Retaining existing table.');
    END IF;

    SELECT COUNT(*) INTO v_sequence_exists
    FROM user_sequences
    WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_sequence_exists = 0 THEN
        EXECUTE IMMEDIATE 'CREATE SEQUENCE enrollment_audit_seq START WITH 1 INCREMENT BY 1 NOCACHE';
        DBMS_OUTPUT.PUT_LINE('Sequence ENROLLMENT_AUDIT_SEQ created successfully.');
    ELSE
        DBMS_OUTPUT.PUT_LINE('Sequence ENROLLMENT_AUDIT_SEQ already exists. Retaining existing sequence.');
    END IF;
END;
/

DESC enrollment_audit;


-- ============================================================================
-- PHASE 0.2: Baseline Query 1 - Grade Mismatches (Rule R5)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Finds graded enrollments whose stored grade does not match score.
-- ============================================================================
COLUMN enrollment_id FORMAT 9999 HEADING "Enr ID"
COLUMN student_name FORMAT A24 HEADING "Student Name"
COLUMN course_code FORMAT A10 HEADING "Course"
COLUMN score FORMAT 990.0 HEADING "Score"
COLUMN stored_grade FORMAT A8 HEADING "Stored"
COLUMN correct_grade FORMAT A8 HEADING "Correct"

SELECT 
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, 'X') != CASE
        WHEN e.score >= 90 THEN 'A'
        WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C'
        WHEN e.score >= 60 THEN 'D'
        ELSE 'F'
    END
ORDER BY e.enrollment_id;


-- ============================================================================
-- PHASE 0.2: Baseline Query 2 - Course Capacity Check (Rule R4)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Checks whether any course has Active enrollments > max_students.
-- ============================================================================
COLUMN course_id FORMAT 9999 HEADING "Course ID"
COLUMN course_code FORMAT A10 HEADING "Code"
COLUMN max_students FORMAT 9999 HEADING "Max Seats"
COLUMN active_enrollments FORMAT 9999 HEADING "Active Enr"

SELECT 
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;


-- ============================================================================
-- PHASE 0.2: Baseline Query 3 - Student Formatting Check (Rule R1)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Finds students with non-lowercase email or non-proper-cased names.
-- ============================================================================
COLUMN student_id FORMAT 9999 HEADING "Student ID"
COLUMN first_name FORMAT A18 HEADING "First Name"
COLUMN last_name FORMAT A18 HEADING "Last Name"
COLUMN email FORMAT A32 HEADING "E-mail"

SELECT 
    student_id,
    first_name,
    last_name,
    email
FROM students
WHERE email != LOWER(email)
   OR first_name != INITCAP(TRIM(first_name))
   OR last_name != INITCAP(TRIM(last_name))
ORDER BY student_id;



-- ============================================================================
-- PHASE 1: TRG_SUPPORT_PKG (ERROR CODES AND MAINTENANCE MODE) (15 pts)
-- ============================================================================

-- ============================================================================
-- PHASE 1: Trigger Support Package (Specification and Body)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Defines error constants (-20101 to -20109), raise_error, and
--          private session-level maintenance mode flag.
-- ============================================================================
CREATE OR REPLACE PACKAGE trg_support_pkg AS
    c_err_invalid_student    CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full        CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score      CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change       CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use      CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low   CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode   CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low        CONSTANT PLS_INTEGER := -20109;

    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL);
    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);
    FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/
SHOW ERRORS PACKAGE trg_support_pkg;

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS

    g_maintenance_mode BOOLEAN := FALSE;

    FUNCTION error_text(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student    THEN RETURN 'Invalid student data';
            WHEN c_err_student_not_active THEN RETURN 'Student is not Active';
            WHEN c_err_course_full        THEN RETURN 'Course is full';
            WHEN c_err_invalid_score      THEN RETURN 'Invalid score';
            WHEN c_err_grade_change       THEN RETURN 'Grade cannot be changed directly without changing score';
            WHEN c_err_course_in_use      THEN RETURN 'Course cannot be deleted while enrollments exist';
            WHEN c_err_capacity_too_low   THEN RETURN 'Course capacity too low for current Active enrollments';
            WHEN c_err_maintenance_mode   THEN RETURN 'Maintenance mode is active';
            WHEN c_err_gpa_too_low        THEN RETURN 'GPA too low for 500-level course';
            ELSE RETURN 'Registrar business rule violation';
        END CASE;
    END error_text;

    PROCEDURE raise_error(p_code IN PLS_INTEGER, p_detail IN VARCHAR2 DEFAULT NULL) IS
        v_msg VARCHAR2(2048);
    BEGIN
        v_msg := error_text(p_code);
        IF p_detail IS NOT NULL AND TRIM(p_detail) IS NOT NULL THEN
            v_msg := v_msg || ': ' || TRIM(p_detail);
        END IF;
        RAISE_APPLICATION_ERROR(p_code, SUBSTR(v_msg, 1, 2048));
    END raise_error;

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance_mode := NVL(p_on, FALSE);
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;

END trg_support_pkg;
/
SHOW ERRORS PACKAGE BODY trg_support_pkg;


-- ============================================================================
-- PHASE 1 Verification Block: Testing raise_error and Assignment 5 reg_util_pkg
-- Student Name: Ineza Daniella | Student ID: 26897
-- ============================================================================
DECLARE
    v_rounded NUMBER;
    v_grade   VARCHAR2(2);
BEGIN
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 1 SQLCODE = ' || SQLCODE ||
                                 ' (Matches? ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_course_full THEN 'YES' ELSE 'NO' END || ')');
            DBMS_OUTPUT.PUT_LINE('Test 1 SQLERRM = ' || SQLERRM);
    END;

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'Student 1016 GPA is 2.70, minimum is 3.00');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 2 SQLCODE = ' || SQLCODE ||
                                 ' (Matches? ' || CASE WHEN SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN 'YES' ELSE 'NO' END || ')');
            DBMS_OUTPUT.PUT_LINE('Test 2 SQLERRM = ' || SQLERRM);
    END;

    v_rounded := reg_util_pkg.round_score(87.3);
    v_grade   := reg_util_pkg.letter_grade(v_rounded);
    DBMS_OUTPUT.PUT_LINE('reg_util_pkg.round_score(87.3) = ' || TO_CHAR(v_rounded, 'FM990.0'));
    DBMS_OUTPUT.PUT_LINE('reg_util_pkg.letter_grade(87.5) = ' || v_grade);
END;
/



-- ============================================================================
-- PHASE 2: ROW-LEVEL VALIDATION TRIGGERS (BEFORE) (25 pts)
-- ============================================================================

-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : Normalizes names/email, defaults status, validates email & status.
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Ineza Daniella | ID: 26897
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_pos  PLS_INTEGER;
    v_dot_pos PLS_INTEGER;
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    v_at_pos  := INSTR(NVL(:NEW.email, ''), '@');
    v_dot_pos := CASE WHEN v_at_pos > 1 THEN INSTR(:NEW.email, '.', v_at_pos + 2) ELSE 0 END;

    IF :NEW.email IS NULL OR v_at_pos <= 1 OR v_dot_pos = 0 OR v_dot_pos = LENGTH(:NEW.email) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid e-mail format: ' || NVL(:NEW.email, 'NULL')
        );
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status "' || :NEW.status || '"; must be Active, Inactive, Suspended, or Graduated'
        );
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_students_validate;


-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : Defaults date/status, checks Active student & 500-level GPA >= 3.0.
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Ineza Daniella | ID: 26897
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_student_found  BOOLEAN := FALSE;
    v_course_found   BOOLEAN := FALSE;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;

    BEGIN
        SELECT status, gpa INTO v_student_status, v_student_gpa
        FROM students WHERE student_id = :NEW.student_id;
        v_student_found := TRUE;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN v_student_found := FALSE;
    END;

    IF v_student_found AND NVL(v_student_status, 'NULL') != reg_constants_pkg.c_status_active THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' has status ' || NVL(v_student_status, 'NULL')
        );
    END IF;

    BEGIN
        SELECT course_code INTO v_course_code
        FROM courses WHERE course_id = :NEW.course_id;
        v_course_found := TRUE;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN v_course_found := FALSE;
    END;

    IF v_course_found AND REGEXP_LIKE(v_course_code, '[5-9][0-9]{2}') THEN
        IF v_student_gpa IS NULL OR v_student_gpa < reg_constants_pkg.c_min_gpa_500 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Course ' || v_course_code || ' requires GPA >= ' ||
                TO_CHAR(reg_constants_pkg.c_min_gpa_500, 'FM9.00') ||
                '; student ' || :NEW.student_id || ' has GPA ' ||
                NVL(TO_CHAR(v_student_gpa, 'FM9.00'), 'NULL')
            );
        END IF;
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_enrollments_before_insert;


-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Purpose : Blocks direct grade changes, validates/rounds score, derives grade.
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Ineza Daniella | ID: 26897
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Enrollment ' || :OLD.enrollment_id || ' grade cannot be altered directly'
        );
    END IF;

    IF INSERTING AND :NEW.score IS NULL AND :NEW.grade IS NOT NULL THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Cannot supply grade "' || :NEW.grade || '" without a valid score'
        );
    END IF;

    IF :NEW.score IS NOT NULL THEN
        IF :NEW.score < reg_constants_pkg.c_min_score OR :NEW.score > reg_constants_pkg.c_max_score THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score || ' must be between ' ||
                reg_constants_pkg.c_min_score || ' and ' || reg_constants_pkg.c_max_score
            );
        END IF;

        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    ELSE
        :NEW.grade := reg_util_pkg.letter_grade(NULL);
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_enrollments_score;


-- ===========================================
-- TRIGGER : trg_courses_protect
-- Purpose : Blocks deleting courses with enrollments or lowering max_students
--           below Active enrollments.
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Ineza Daniella | ID: 26897
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_cnt NUMBER := 0;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*) INTO v_enrollment_cnt
        FROM enrollments WHERE course_id = :OLD.course_id;

        IF v_enrollment_cnt > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code || ' still has ' || v_enrollment_cnt || ' enrollment(s)'
            );
        END IF;
    ELSIF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*) INTO v_enrollment_cnt
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = reg_constants_pkg.c_status_active;

        IF :NEW.max_students IS NULL OR :NEW.max_students < v_enrollment_cnt THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code || ' has ' || v_enrollment_cnt ||
                ' Active enrollments; cannot set max_students to ' || NVL(TO_CHAR(:NEW.max_students), 'NULL')
            );
        END IF;
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_courses_protect;



-- ============================================================================
-- PHASE 3: AUDIT, CASCADE AND STATEMENT-LEVEL TRIGGERS (25 pts)
-- ============================================================================

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Purpose : Audits every INSERT, UPDATE, and DELETE on ENROLLMENTS.
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Ineza Daniella | ID: 26897
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action     CHAR(1);
    v_old_status enrollment_audit.old_status%TYPE;
    v_new_status enrollment_audit.new_status%TYPE;
    v_old_score  enrollment_audit.old_score%TYPE;
    v_new_score  enrollment_audit.new_score%TYPE;
    v_old_grade  enrollment_audit.old_grade%TYPE;
    v_new_grade  enrollment_audit.new_grade%TYPE;
BEGIN
    IF INSERTING THEN
        v_action     := 'I';
        v_old_status := NULL;
        v_old_score  := NULL;
        v_old_grade  := NULL;
        v_new_status := :NEW.status;
        v_new_score  := :NEW.score;
        v_new_grade  := :NEW.grade;
    ELSIF UPDATING THEN
        v_action     := 'U';
        v_old_status := :OLD.status;
        v_old_score  := :OLD.score;
        v_old_grade  := :OLD.grade;
        v_new_status := :NEW.status;
        v_new_score  := :NEW.score;
        v_new_grade  := :NEW.grade;
    ELSIF DELETING THEN
        v_action     := 'D';
        v_old_status := :OLD.status;
        v_old_score  := :OLD.score;
        v_old_grade  := :OLD.grade;
        v_new_status := NULL;
        v_new_score  := NULL;
        v_new_grade  := NULL;
    END IF;

    INSERT INTO enrollment_audit (
        audit_id, enrollment_id, student_id, course_id, action,
        old_status, new_status, old_score, new_score, old_grade, new_grade,
        changed_by, changed_at
    ) VALUES (
        enrollment_audit_seq.NEXTVAL,
        NVL(:NEW.enrollment_id, :OLD.enrollment_id),
        NVL(:NEW.student_id, :OLD.student_id),
        NVL(:NEW.course_id, :OLD.course_id),
        v_action,
        v_old_status, v_new_status, v_old_score, v_new_score, v_old_grade, v_new_grade,
        USER, SYSTIMESTAMP
    );
END;
/
SHOW ERRORS TRIGGER trg_enrollments_audit;


-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Purpose : Drops Active enrollments when a student leaves Active status.
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN clause)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Ineza Daniella | ID: 26897
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NVL(NEW.status, 'X') != 'Active')
BEGIN
    UPDATE enrollments
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id
      AND status = reg_constants_pkg.c_status_active;

    DBMS_OUTPUT.PUT_LINE(
        'Cascade complete: ' || SQL%ROWCOUNT ||
        ' Active enrollment(s) set to Dropped for student ' || :NEW.student_id
    );
END;
/
SHOW ERRORS TRIGGER trg_students_status_cascade;


-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Purpose : Enforces course max_students at statement level (avoids ORA-04091).
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Ineza Daniella | ID: 26897
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    FOR rec IN (
        SELECT c.course_code, c.max_students, COUNT(e.enrollment_id) AS active_count
        FROM courses c
        JOIN enrollments e ON c.course_id = e.course_id
        WHERE e.status = reg_constants_pkg.c_status_active
        GROUP BY c.course_id, c.course_code, c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
        ORDER BY c.course_id
    ) LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            rec.course_code || ' has ' || rec.active_count || ' of ' || rec.max_students || ' seats taken'
        );
    END LOOP;
END;
/
SHOW ERRORS TRIGGER trg_enrollments_capacity;


-- ============================================================================
-- PHASE 3.3 README Question 1 Demo (Mutating Table Error ORA-04091)
-- Student Name: Ineza Daniella | Student ID: 26897
-- NOTE: In SQL Developer, highlight and run the commented block below to observe
--       ORA-04091 on INSERT ... SELECT when capacity check is in a ROW trigger,
--       then keep it commented out so the clean triggers remain active.
-- ============================================================================
/*
CREATE OR REPLACE TRIGGER trg_test_mutating
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_cnt NUMBER;
    v_max NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_cnt FROM enrollments WHERE course_id = :NEW.course_id AND status = 'Active';
    SELECT max_students INTO v_max FROM courses WHERE course_id = :NEW.course_id;
    IF v_cnt >= v_max THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'Course full');
    END IF;
END;
/
INSERT INTO enrollments (enrollment_id, student_id, course_id)
SELECT enrollment_seq.NEXTVAL, 1010, 103 FROM DUAL;
DROP TRIGGER trg_test_mutating;
*/


-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Purpose : Blocks all DML on ENROLLMENTS while maintenance mode is active.
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Ineza Daniella | ID: 26897
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Changes to ENROLLMENTS are blocked while maintenance mode is ON'
        );
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_enrollments_maintenance;



-- ============================================================================
-- PHASE 4: AUDIT REPORT IN REPORT_PKG (10 pts)
-- ============================================================================

-- ============================================================================
-- PHASE 4.1: Re-creating report_pkg with audit_report Procedure
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Adds audit_report(p_since) using explicit outer cursor + inner cursor.
-- ============================================================================
CREATE OR REPLACE PACKAGE report_pkg AS
    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER;
    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER;
    PROCEDURE student_transcript(p_student_id IN NUMBER);
    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL);
    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP));
END report_pkg;
/
SHOW ERRORS PACKAGE report_pkg;

CREATE OR REPLACE PACKAGE BODY report_pkg AS

    FUNCTION tuition_for_credits(p_credits NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_credits, 0) * reg_constants_pkg.c_tuition_rate_per_credit;
    END tuition_for_credits;

    FUNCTION tuition_for_student(p_student_id NUMBER) RETURN NUMBER IS
        v_total_credits NUMBER;
    BEGIN
        SELECT NVL(SUM(c.credits), 0) INTO v_total_credits
        FROM enrollments e JOIN courses c ON e.course_id = c.course_id
        WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active;

        RETURN tuition_for_credits(v_total_credits);
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN 0;
    END tuition_for_student;

    PROCEDURE student_transcript(p_student_id IN NUMBER) IS
        v_full_name     VARCHAR2(100);
        v_gpa           students.gpa%TYPE;
        v_total_credits NUMBER := 0;
        v_tuition_amt   NUMBER;

        CURSOR c_transcript IS
            SELECT c.course_code, c.course_name, c.credits, e.score, e.grade
            FROM enrollments e JOIN courses c ON e.course_id = c.course_id
            WHERE e.student_id = p_student_id AND e.status = reg_constants_pkg.c_status_active
            ORDER BY c.course_code;
    BEGIN
        SELECT first_name || ' ' || last_name, gpa INTO v_full_name, v_gpa FROM students WHERE student_id = p_student_id;

        DBMS_OUTPUT.PUT_LINE('================================================================');
        DBMS_OUTPUT.PUT_LINE('AUCA STUDENT ACADEMIC TRANSCRIPT');
        DBMS_OUTPUT.PUT_LINE('Student ID   : ' || p_student_id);
        DBMS_OUTPUT.PUT_LINE('Student Name : ' || v_full_name);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE(RPAD('CODE', 10) || RPAD('COURSE NAME', 30) || LPAD('CREDITS', 8) || LPAD('SCORE', 12) || LPAD('GRADE', 8));
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------');

        FOR rec IN c_transcript LOOP
            v_total_credits := v_total_credits + NVL(rec.credits, 0);
            DBMS_OUTPUT.PUT_LINE(
                RPAD(rec.course_code, 10) || RPAD(SUBSTR(rec.course_name, 1, 28), 30) ||
                LPAD(TO_CHAR(rec.credits), 8) ||
                LPAD(CASE WHEN rec.score IS NOT NULL THEN TO_CHAR(rec.score, 'FM990.0') ELSE 'Not graded' END, 12) ||
                LPAD(NVL(rec.grade, '-'), 8)
            );
        END LOOP;

        v_tuition_amt := tuition_for_credits(v_total_credits);
        DBMS_OUTPUT.PUT_LINE('----------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Cumulative GPA : ' || NVL(TO_CHAR(v_gpa, 'FM9.00'), 'N/A'));
        DBMS_OUTPUT.PUT_LINE('Total Credits  : ' || v_total_credits);
        DBMS_OUTPUT.PUT_LINE('Total Tuition  : ' || reg_util_pkg.format_rwf(v_tuition_amt));
        DBMS_OUTPUT.PUT_LINE('================================================================');
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            DBMS_OUTPUT.PUT_LINE('Error: Student ID ' || p_student_id || ' does not exist.');
    END student_transcript;

    PROCEDURE course_report(p_department IN VARCHAR2 DEFAULT NULL) IS
        CURSOR c_dept_courses IS
            SELECT course_id, course_code, course_name, department FROM courses
            WHERE p_department IS NULL OR department = p_department ORDER BY course_code;

        CURSOR c_course_scores(cp_course_id NUMBER) IS
            SELECT score FROM enrollments WHERE course_id = cp_course_id;

        v_course_rec   c_dept_courses%ROWTYPE;
        v_seats        NUMBER;
        v_count_a      NUMBER;
        v_count_b      NUMBER;
        v_count_c      NUMBER;
        v_count_d      NUMBER;
        v_count_f      NUMBER;
        v_count_ungr   NUMBER;
        v_letter_grd   VARCHAR2(2);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================================================================================');
        DBMS_OUTPUT.PUT_LINE('COURSE PERFORMANCE & GRADE DISTRIBUTION REPORT');
        DBMS_OUTPUT.PUT_LINE('Department Filter: ' || NVL(p_department, 'ALL DEPARTMENTS'));
        DBMS_OUTPUT.PUT_LINE('================================================================================================');
        DBMS_OUTPUT.PUT_LINE(RPAD('CODE', 9) || RPAD('COURSE NAME', 30) || LPAD('SEATS', 6) ||
                             LPAD('A', 6) || LPAD('B', 6) || LPAD('C', 6) || LPAD('D', 6) || LPAD('F', 6) || LPAD('UNGRADED', 10));
        DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------------------------------');

        OPEN c_dept_courses;
        LOOP
            FETCH c_dept_courses INTO v_course_rec;
            EXIT WHEN c_dept_courses%NOTFOUND;

            v_seats := reg_util_pkg.seats_left(v_course_rec.course_id);
            v_count_a := 0; v_count_b := 0; v_count_c := 0; v_count_d := 0; v_count_f := 0; v_count_ungr := 0;

            FOR s_rec IN c_course_scores(v_course_rec.course_id) LOOP
                IF s_rec.score IS NULL THEN
                    v_count_ungr := v_count_ungr + 1;
                ELSE
                    v_letter_grd := reg_util_pkg.letter_grade(s_rec.score);
                    IF v_letter_grd = 'A' THEN v_count_a := v_count_a + 1;
                    ELSIF v_letter_grd = 'B' THEN v_count_b := v_count_b + 1;
                    ELSIF v_letter_grd = 'C' THEN v_count_c := v_count_c + 1;
                    ELSIF v_letter_grd = 'D' THEN v_count_d := v_count_d + 1;
                    ELSE v_count_f := v_count_f + 1; END IF;
                END IF;
            END LOOP;

            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_course_rec.course_code, 9) || RPAD(SUBSTR(v_course_rec.course_name, 1, 28), 30) ||
                LPAD(NVL(TO_CHAR(v_seats), 'N/A'), 6) || LPAD(TO_CHAR(v_count_a), 6) || LPAD(TO_CHAR(v_count_b), 6) ||
                LPAD(TO_CHAR(v_count_c), 6) || LPAD(TO_CHAR(v_count_d), 6) || LPAD(TO_CHAR(v_count_f), 6) ||
                LPAD(TO_CHAR(v_count_ungr), 10)
            );
        END LOOP;
        CLOSE c_dept_courses;
        DBMS_OUTPUT.PUT_LINE('================================================================================================');
    END course_report;

    PROCEDURE audit_report(p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)) IS
        CURSOR c_audited_enrollments IS
            SELECT DISTINCT
                a.enrollment_id,
                reg_util_pkg.student_name(a.student_id) AS student_name,
                NVL(c.course_code, 'UNKNOWN') AS course_code
            FROM enrollment_audit a
            LEFT JOIN courses c ON a.course_id = c.course_id
            WHERE a.changed_at >= p_since
            ORDER BY a.enrollment_id;

        CURSOR c_audit_entries(p_enrollment_id NUMBER) IS
            SELECT action, old_status, new_status, old_score, new_score, old_grade, new_grade, changed_by, changed_at
            FROM enrollment_audit
            WHERE enrollment_id = p_enrollment_id
              AND changed_at >= p_since
            ORDER BY audit_id;

        v_enr_rec  c_audited_enrollments%ROWTYPE;
        v_inserts  NUMBER := 0;
        v_updates  NUMBER := 0;
        v_deletes  NUMBER := 0;
        v_detail   VARCHAR2(400);
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================================================================');
        DBMS_OUTPUT.PUT_LINE('ENROLLMENT AUDIT REPORT (Since: ' || TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') || ')');
        DBMS_OUTPUT.PUT_LINE('================================================================================');

        OPEN c_audited_enrollments;
        LOOP
            FETCH c_audited_enrollments INTO v_enr_rec;
            EXIT WHEN c_audited_enrollments%NOTFOUND;

            DBMS_OUTPUT.PUT_LINE('Enrollment ' || v_enr_rec.enrollment_id || ' | ' || v_enr_rec.student_name || ' | ' || v_enr_rec.course_code);

            FOR rec IN c_audit_entries(v_enr_rec.enrollment_id) LOOP
                CASE rec.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                END CASE;

                IF rec.action = 'I' THEN
                    v_detail := 'status ' || NVL(rec.new_status, 'NULL') ||
                                ' | score ' || NVL(TO_CHAR(rec.new_score, 'FM990.0'), 'NULL') ||
                                ' | grade ' || NVL(rec.new_grade, 'NULL');
                ELSIF rec.action = 'D' THEN
                    v_detail := 'status ' || NVL(rec.old_status, 'NULL') ||
                                ' | score ' || NVL(TO_CHAR(rec.old_score, 'FM990.0'), 'NULL') ||
                                ' | grade ' || NVL(rec.old_grade, 'NULL');
                ELSE
                    v_detail := '';
                    IF NVL(rec.old_status, 'NULL') != NVL(rec.new_status, 'NULL') THEN
                        v_detail := 'status ' || NVL(rec.old_status, 'NULL') || ' -> ' || NVL(rec.new_status, 'NULL');
                    END IF;
                    IF rec.old_score IS NOT NULL OR rec.new_score IS NOT NULL THEN
                        IF v_detail IS NOT NULL THEN v_detail := v_detail || ' | '; END IF;
                        v_detail := v_detail || 'score ' || NVL(TO_CHAR(rec.old_score, 'FM990.0'), 'NULL') || ' -> ' || NVL(TO_CHAR(rec.new_score, 'FM990.0'), 'NULL');
                    END IF;
                    IF rec.old_grade IS NOT NULL OR rec.new_grade IS NOT NULL THEN
                        IF v_detail IS NOT NULL THEN v_detail := v_detail || ' | '; END IF;
                        v_detail := v_detail || 'grade ' || NVL(rec.old_grade, 'NULL') || ' -> ' || NVL(rec.new_grade, 'NULL');
                    END IF;
                    IF v_detail IS NULL THEN
                        v_detail := 'status ' || NVL(rec.old_status, 'NULL') || ' -> ' || NVL(rec.new_status, 'NULL');
                    END IF;
                END IF;

                DBMS_OUTPUT.PUT_LINE('  ' || rec.action || ' | ' || v_detail || ' | by ' || rec.changed_by || ' at ' || TO_CHAR(rec.changed_at, 'HH24:MI:SS'));
            END LOOP;
        END LOOP;
        CLOSE c_audited_enrollments;

        DBMS_OUTPUT.PUT_LINE('--------------------------------------------------------------------------------');
        DBMS_OUTPUT.PUT_LINE('Audit Summary: Inserts = ' || v_inserts || ', Updates = ' || v_updates || ', Deletes = ' || v_deletes || ' (Total = ' || (v_inserts + v_updates + v_deletes) || ')');
        DBMS_OUTPUT.PUT_LINE('================================================================================');
    END audit_report;

END report_pkg;
/
SHOW ERRORS PACKAGE BODY report_pkg;



-- ============================================================================
-- PHASE 5: GO-LIVE TEST AND TRIGGER MANAGEMENT (15 pts)
-- ============================================================================

-- ============================================================================
-- PHASE 5.1: Go-Live Plain SQL Test Suite (Tests G1 through G17)
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Verifies all rules R1-R11 hold against plain SQL DML statements.
-- ============================================================================
DECLARE
    v_test_start      TIMESTAMP := SYSTIMESTAMP;
    v_rows_updated    NUMBER;
    v_mismatch_cnt    NUMBER;
    v_new_student_id  students.student_id%TYPE;
    v_first_name      students.first_name%TYPE;
    v_last_name       students.last_name%TYPE;
    v_email           students.email%TYPE;
    v_stu_status      students.status%TYPE;
    v_g5_enroll_id    enrollments.enrollment_id%TYPE;
    v_enr_date        enrollments.enrollment_date%TYPE;
    v_enr_status      enrollments.status%TYPE;
    v_dropped_cnt     NUMBER;
    v_c115_max        courses.max_students%TYPE;
    v_c115_1020_cnt   NUMBER;
    v_g12_score       enrollments.score%TYPE;
    v_g12_grade       enrollments.grade%TYPE;
    v_ins_cnt         NUMBER := 0;
    v_upd_cnt         NUMBER := 0;
    v_del_cnt         NUMBER := 0;
BEGIN
    trg_support_pkg.set_maintenance_mode(FALSE);

    -- G1: UPDATE enrollments SET score = score WHERE score IS NOT NULL
    BEGIN
        UPDATE enrollments SET score = score WHERE score IS NOT NULL;
        v_rows_updated := SQL%ROWCOUNT;

        SELECT COUNT(*) INTO v_mismatch_cnt FROM enrollments e
        WHERE e.score IS NOT NULL
          AND NVL(e.grade, 'X') != CASE
                WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
                WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D' ELSE 'F' END;

        IF v_rows_updated = 71 AND v_mismatch_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1  [PASS] : ' || v_rows_updated || ' rows updated; grade mismatches = ' || v_mismatch_cnt);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1  [FAIL] : updated=' || v_rows_updated || ', mismatches=' || v_mismatch_cnt);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G1  [FAIL] : ' || SQLERRM);
    END;

    -- G2: INSERT student with untrimmed/mixed-case names & email, no status
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (student_seq.NEXTVAL, '  jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT student_id, first_name, last_name, email, status
        INTO v_new_student_id, v_first_name, v_last_name, v_email, v_stu_status
        FROM students WHERE email = 'jane.doe@email.com';

        IF v_first_name = 'Jane' AND v_last_name = 'Doe' AND v_email = 'jane.doe@email.com' AND v_stu_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2  [PASS] : Stored student ' || v_new_student_id || ' as ' ||
                                 v_first_name || ' / ' || v_last_name || ' / ' || v_email || ' / ' || v_stu_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2  [FAIL] : Unexpected formatting');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G2  [FAIL] : ' || SQLERRM);
    END;

    -- G3: INSERT student with invalid e-mail 'jane.doe-at-email' -> -20101
    BEGIN
        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (student_seq.NEXTVAL, 'Jane', 'Doe', 'jane.doe-at-email');
        DBMS_OUTPUT.PUT_LINE('G3  [FAIL] : Expected -20101');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3  [PASS] : Caught ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3  [FAIL] : ' || SQLERRM);
            END IF;
    END;

    -- G4: UPDATE student 1001 SET status = 'Expelled' -> -20101
    BEGIN
        UPDATE students SET status = 'Expelled' WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4  [FAIL] : Expected -20101');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4  [PASS] : Caught ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4  [FAIL] : ' || SQLERRM);
            END IF;
    END;

    -- G5: INSERT enrollment: student 1010, course 103, no date or status
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1010, 103);

        SELECT enrollment_id, enrollment_date, status
        INTO v_g5_enroll_id, v_enr_date, v_enr_status
        FROM enrollments WHERE student_id = 1010 AND course_id = 103;

        IF TRUNC(v_enr_date) = TRUNC(SYSDATE) AND v_enr_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5  [PASS] : Inserted enrollment ' || v_g5_enroll_id ||
                                 ' with date ' || TO_CHAR(v_enr_date, 'YYYY-MM-DD') || ' and status ' || v_enr_status);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5  [FAIL] : Unexpected values');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G5  [FAIL] : ' || SQLERRM);
    END;

    -- G6: INSERT enrollment: student 1016, course 110 (CS501) -> -20109
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('G6  [FAIL] : Expected -20109');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6  [PASS] : Caught ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6  [FAIL] : ' || SQLERRM);
            END IF;
    END;

    -- G7: UPDATE student 1049 SET status = 'Suspended' -> 1 enrollment Dropped
    BEGIN
        UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
        SELECT COUNT(*) INTO v_dropped_cnt FROM enrollments WHERE student_id = 1049 AND status = 'Dropped';
        IF v_dropped_cnt = 1 THEN
            DBMS_OUTPUT.PUT_LINE('G7  [PASS] : ' || v_dropped_cnt || ' enrollment set to Dropped for student 1049');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G7  [FAIL] : Dropped count=' || v_dropped_cnt);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G7  [FAIL] : ' || SQLERRM);
    END;

    -- G8: INSERT enrollment: student 1049, course 105 -> -20102
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1049, 105);
        DBMS_OUTPUT.PUT_LINE('G8  [FAIL] : Expected -20102');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8  [PASS] : Caught ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8  [FAIL] : ' || SQLERRM);
            END IF;
    END;

    -- G9: UPDATE course 115 SET max_students = 3 -> Allowed
    BEGIN
        UPDATE courses SET max_students = 3 WHERE course_id = 115;
        SELECT max_students INTO v_c115_max FROM courses WHERE course_id = 115;
        IF v_c115_max = 3 THEN
            DBMS_OUTPUT.PUT_LINE('G9  [PASS] : Course 115 max_students updated to ' || v_c115_max || ' (3 Active enrollments)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G9  [FAIL] : max_students=' || v_c115_max);
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G9  [FAIL] : ' || SQLERRM);
    END;

    -- G10: INSERT enrollment: student 1020, course 115 -> -20103; insert undone
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('G10 [FAIL] : Expected -20103');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                SELECT COUNT(*) INTO v_c115_1020_cnt FROM enrollments WHERE student_id = 1020 AND course_id = 115;
                DBMS_OUTPUT.PUT_LINE('G10 [PASS] : Caught ' || SQLCODE || ' (' || SQLERRM || '); student 1020 in course 115 count = ' || v_c115_1020_cnt);
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10 [FAIL] : ' || SQLERRM);
            END IF;
    END;

    -- G11: UPDATE course 115 SET max_students = 2 -> -20107
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('G11 [FAIL] : Expected -20107');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11 [PASS] : Caught ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11 [FAIL] : ' || SQLERRM);
            END IF;
    END;

    -- G12: UPDATE the G5 enrollment SET score = 87.3 -> 87.5, grade B
    BEGIN
        SELECT enrollment_id INTO v_g5_enroll_id FROM enrollments
        WHERE student_id = 1010 AND course_id = 103 AND status = 'Active';

        UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_g5_enroll_id;
        SELECT score, grade INTO v_g12_score, v_g12_grade FROM enrollments WHERE enrollment_id = v_g5_enroll_id;

        IF v_g12_score = 87.5 AND v_g12_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12 [PASS] : Enrollment ' || v_g5_enroll_id || ' stored as score ' || TO_CHAR(v_g12_score, 'FM990.0') || ', grade ' || v_g12_grade);
        ELSE
            DBMS_OUTPUT.PUT_LINE('G12 [FAIL] : Unexpected score/grade');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('G12 [FAIL] : ' || SQLERRM);
    END;

    -- G13: UPDATE enrollment 5 SET score = 105 -> -20104
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13 [FAIL] : Expected -20104');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13 [PASS] : Caught ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13 [FAIL] : ' || SQLERRM);
            END IF;
    END;

    -- G14: UPDATE enrollment 5 SET grade = 'A' -> -20105
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14 [FAIL] : Expected -20105');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14 [PASS] : Caught ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14 [FAIL] : ' || SQLERRM);
            END IF;
    END;

    -- G15: DELETE course 101 -> -20106
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('G15 [FAIL] : Expected -20106');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15 [PASS] : Caught ' || SQLCODE || ' (' || SQLERRM || ')');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15 [FAIL] : ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode ON, DELETE enrollment 75 -> -20108, then OFF
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        DELETE FROM enrollments WHERE enrollment_id = 75;
        trg_support_pkg.set_maintenance_mode(FALSE);
        DBMS_OUTPUT.PUT_LINE('G16 [FAIL] : Expected -20108');
    EXCEPTION
        WHEN OTHERS THEN
            trg_support_pkg.set_maintenance_mode(FALSE);
            IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                DBMS_OUTPUT.PUT_LINE('G16 [PASS] : Caught ' || SQLCODE || ' (' || SQLERRM || '); maintenance mode restored OFF');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G16 [FAIL] : ' || SQLERRM);
            END IF;
    END;

    -- G17: Count ENROLLMENT_AUDIT rows by action (I=1, U=73, D=0)
    SELECT
        COUNT(CASE WHEN action = 'I' THEN 1 END),
        COUNT(CASE WHEN action = 'U' THEN 1 END),
        COUNT(CASE WHEN action = 'D' THEN 1 END)
    INTO v_ins_cnt, v_upd_cnt, v_del_cnt
    FROM enrollment_audit WHERE changed_at >= v_test_start;

    IF v_ins_cnt = 1 AND v_upd_cnt = 73 AND v_del_cnt = 0 THEN
        DBMS_OUTPUT.PUT_LINE('G17 [PASS] : ENROLLMENT_AUDIT counts -> I = ' || v_ins_cnt || ', U = ' || v_upd_cnt || ', D = ' || v_del_cnt);
    ELSE
        DBMS_OUTPUT.PUT_LINE('G17 [FAIL] : I=' || v_ins_cnt || ', U=' || v_upd_cnt || ', D=' || v_del_cnt);
    END IF;

    -- Print audit_report before ROLLBACK
    report_pkg.audit_report(v_test_start);
END;
/


-- ============================================================================
-- PHASE 5.1 (Test G18): Rollback and Baseline State Verification
-- Student Name: Ineza Daniella | Student ID: 26897
-- ============================================================================
ROLLBACK;

COLUMN enrollments_cnt FORMAT 9999 HEADING "Enrollments (Exp: 75)"
SELECT COUNT(*) AS enrollments_cnt FROM enrollments;

COLUMN students_cnt FORMAT 9999 HEADING "Students (Exp: 50)"
SELECT COUNT(*) AS students_cnt FROM students;

COLUMN course_id FORMAT 9999
COLUMN course_code FORMAT A10
COLUMN max_students FORMAT 9999 HEADING "Course 115 Max (Exp: 35)"
SELECT course_id, course_code, max_students FROM courses WHERE course_id = 115;

COLUMN audit_rows FORMAT 9999 HEADING "Audit Rows (Exp: 0)"
SELECT COUNT(*) AS audit_rows FROM enrollment_audit;


-- ============================================================================
-- PHASE 5.2: DBA Trigger Management and Post-Verification Baselines
-- Student Name: Ineza Daniella | Student ID: 26897
-- Purpose: Lists triggers, tests disabling/enabling trg_enrollments_audit,
--          checks validity of all triggers/packages, and re-runs baselines.
-- ============================================================================
COLUMN trigger_name FORMAT A32 HEADING "Trigger Name"
COLUMN table_name FORMAT A15 HEADING "Table"
COLUMN trigger_type FORMAT A20 HEADING "Trigger Type"
COLUMN triggering_event FORMAT A30 HEADING "Triggering Event"
COLUMN status FORMAT A10 HEADING "Status"

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM user_triggers
ORDER BY table_name, trigger_name;

ALTER TRIGGER trg_enrollments_audit DISABLE;

UPDATE enrollments SET score = score WHERE enrollment_id = 1;

COLUMN audit_rows_written FORMAT 9999 HEADING "Audit Rows Written (Exp: 0)"
SELECT COUNT(*) AS audit_rows_written FROM enrollment_audit;

ROLLBACK;

ALTER TRIGGER trg_enrollments_audit ENABLE;

COLUMN object_name FORMAT A32 HEADING "Object Name"
COLUMN object_type FORMAT A16 HEADING "Object Type"
COLUMN status FORMAT A10 HEADING "Status"

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type IN ('PACKAGE', 'PACKAGE BODY', 'TRIGGER')
ORDER BY object_type, object_name;

SELECT trigger_name, status FROM user_triggers ORDER BY trigger_name;

-- Re-run Phase 0 Baselines
SELECT 
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D' ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s ON e.student_id = s.student_id
JOIN courses c ON e.course_id = c.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, 'X') != CASE
        WHEN e.score >= 90 THEN 'A' WHEN e.score >= 80 THEN 'B'
        WHEN e.score >= 70 THEN 'C' WHEN e.score >= 60 THEN 'D' ELSE 'F' END
ORDER BY e.enrollment_id;

SELECT c.course_id, c.course_code, c.max_students, COUNT(e.enrollment_id) AS active_enrollments
FROM courses c JOIN enrollments e ON c.course_id = e.course_id
WHERE e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;

SELECT student_id, first_name, last_name, email
FROM students
WHERE email != LOWER(email)
   OR first_name != INITCAP(TRIM(first_name))
   OR last_name != INITCAP(TRIM(last_name))
ORDER BY student_id;

PROMPT ============================================================================
PROMPT MASTER SCRIPT 26897_Ineza_Daniella_assignment6.sql COMPLETED SUCCESSFULLY!
PROMPT ============================================================================
