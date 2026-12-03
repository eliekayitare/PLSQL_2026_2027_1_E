-- ===========================================
-- FILE    : 03_validation_triggers.sql
-- Purpose : Phase 2 - BEFORE row-level validation triggers
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
SET SERVEROUTPUT ON
SET ECHO ON

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at NUMBER;   -- position of '@' in the e-mail
BEGIN
    -- clean the values by assigning to :NEW
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    -- a missing status becomes 'Active'
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;

    -- e-mail (when given) needs an '@' and a '.' somewhere after it
    IF :NEW.email IS NOT NULL THEN
        v_at := INSTR(:NEW.email, '@');
        IF v_at = 0 OR INSTR(:NEW.email, '.', v_at) = 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                'e-mail ''' || :NEW.email || ''' is not valid');
        END IF;
    END IF;

    -- status must be one of the four allowed values
    IF :NEW.status NOT IN (reg_constants_pkg.c_status_active,
                           trg_support_pkg.c_status_inactive,
                           trg_support_pkg.c_status_suspended,
                           trg_support_pkg.c_status_graduated) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
            'status ''' || :NEW.status || ''' is not allowed');
    END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
-- Reads STUDENTS and COURSES only, never ENROLLMENTS, so there is
-- no mutating-table problem.
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
    v_level  NUMBER;
BEGIN
    -- R2: defaults when the values are not supplied
    -- (the column defaults already cover an omitted column;
    --  this also covers an explicit NULL)
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;
    IF :NEW.status IS NULL THEN
        :NEW.status := reg_constants_pkg.c_status_active;
    END IF;

    -- look up the student and the course
    -- (an unknown ID is left to the foreign keys: we just stop here)
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa
        FROM   students
        WHERE  student_id = :NEW.student_id;

        SELECT course_code INTO v_code
        FROM   courses
        WHERE  course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;   -- foreign key will reject the row
    END;

    -- R3: only Active students may be enrolled
    IF NVL(v_status, '-') <> reg_constants_pkg.c_status_active THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
            'student ' || :NEW.student_id || ' is ' || v_status);
    END IF;

    -- R11: 500-level courses need the minimum GPA
    v_level := TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]'));
    IF v_level = reg_constants_pkg.c_advanced_level
       AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_advanced THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
            v_code || ' needs ' || reg_constants_pkg.c_min_gpa_advanced
            || ', student ' || :NEW.student_id || ' has ' || NVL(v_gpa, 0));
    END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R6: the grade may only change through the score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
            'enrollment ' || :OLD.enrollment_id || ' - change the score');
    END IF;

    -- R5: score range
    IF :NEW.score IS NOT NULL
       AND (:NEW.score < reg_constants_pkg.c_score_min
            OR :NEW.score > reg_constants_pkg.c_score_max) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
            'score ' || :NEW.score || ' for enrollment '
            || NVL(:NEW.enrollment_id, :OLD.enrollment_id)
            || ' must be between ' || reg_constants_pkg.c_score_min
            || ' and ' || reg_constants_pkg.c_score_max);
    END IF;

    -- R5: round the score and always derive the grade from it
    -- (both Assignment 5 functions return NULL for a NULL score)
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
-- Counts in ENROLLMENTS directly. reg_util_pkg.seats_left is not
-- used here because it reads COURSES, the table this trigger is on
-- (that would raise ORA-04091, the mutating-table error).
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    IF DELETING THEN
        -- any enrollment at all blocks the delete
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                :OLD.course_code || ' still has ' || v_count
                || ' enrollment(s)');
        END IF;

    ELSIF UPDATING THEN
        -- new capacity may not be below the Active enrollments
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status    = reg_constants_pkg.c_status_active;

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' || v_count
                || ' Active enrollments, cannot set max_students to '
                || :NEW.max_students);
        END IF;
    END IF;
END trg_courses_protect;
/

COLUMN trigger_name FORMAT A32
SELECT trigger_name, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE',
                        'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE',
                        'TRG_COURSES_PROTECT')
ORDER  BY trigger_name;

-- -------------------------------------------
-- Phase 2 quick test (everything is rolled back at the end)
-- -------------------------------------------
DECLARE
    v_id    students.student_id%TYPE;
    v_first students.first_name%TYPE;
    v_last  students.last_name%TYPE;
    v_email students.email%TYPE;
    v_stat  students.status%TYPE;
    v_eid   enrollments.enrollment_id%TYPE;
    v_date  enrollments.enrollment_date%TYPE;
    v_score enrollments.score%TYPE;
    v_grade enrollments.grade%TYPE;
BEGIN
    -- 2.1 names and e-mail cleaned, status defaulted
    SELECT MAX(student_id) + 1 INTO v_id FROM students;
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_id, ' jane ', ' DOE', 'Jane.Doe@Email.com');
    SELECT first_name, last_name, email, status
    INTO   v_first, v_last, v_email, v_stat
    FROM   students WHERE student_id = v_id;
    DBMS_OUTPUT.PUT_LINE('2.1 stored: ' || v_first || ' / ' || v_last
        || ' / ' || v_email || ' / ' || v_stat);

    -- 2.1 invalid e-mail
    BEGIN
        UPDATE students SET email = 'bad-email' WHERE student_id = v_id;
        DBMS_OUTPUT.PUT_LINE('2.1 FAIL: no error');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('2.1 invalid e-mail -> ' || SQLERRM);
    END;

    -- 2.2 defaults filled in
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103)
    RETURNING enrollment_id INTO v_eid;
    SELECT enrollment_date, status INTO v_date, v_stat
    FROM   enrollments WHERE enrollment_id = v_eid;
    DBMS_OUTPUT.PUT_LINE('2.2 new enrollment ' || v_eid || ': '
        || TO_CHAR(v_date, 'DD-MON-YYYY') || ' / ' || v_stat);

    -- 2.2 GPA too low for a 500-level course
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1016, 110);
        DBMS_OUTPUT.PUT_LINE('2.2 FAIL: no error');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('2.2 GPA check -> ' || SQLERRM);
    END;

    -- 2.3 score rounded and grade derived
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_eid;
    SELECT score, grade INTO v_score, v_grade
    FROM   enrollments WHERE enrollment_id = v_eid;
    DBMS_OUTPUT.PUT_LINE('2.3 score 87.3 stored as ' || v_score
        || ' (' || v_grade || ')');

    -- 2.3 grade alone / score out of range
    BEGIN
        UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('2.3 FAIL: no error');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('2.3 grade only -> ' || SQLERRM);
    END;
    BEGIN
        UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('2.3 FAIL: no error');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('2.3 score 105 -> ' || SQLERRM);
    END;

    -- 2.4 delete a course in use / capacity too low
    BEGIN
        DELETE FROM courses WHERE course_id = 101;
        DBMS_OUTPUT.PUT_LINE('2.4 FAIL: no error');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('2.4 delete CS101 -> ' || SQLERRM);
    END;
    BEGIN
        UPDATE courses SET max_students = 2 WHERE course_id = 115;
        DBMS_OUTPUT.PUT_LINE('2.4 FAIL: no error');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('2.4 ENG101 to 2 seats -> ' || SQLERRM);
    END;
END;
/

ROLLBACK;
