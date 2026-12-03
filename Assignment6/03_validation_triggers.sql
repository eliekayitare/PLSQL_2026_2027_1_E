-- ================================================================
-- TRIGGER : trg_students_validate
-- Purpose : clean names and e-mail, default and check the status
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ==================================================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    c_active    CONSTANT VARCHAR2(20) := 'Active';
    c_inactive  CONSTANT VARCHAR2(20) := 'Inactive';
    c_suspended CONSTANT VARCHAR2(20) := 'Suspended';
    c_graduated CONSTANT VARCHAR2(20) := 'Graduated';
    v_at        PLS_INTEGER;
BEGIN
    
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

   
    IF :NEW.status IS NULL THEN
        :NEW.status := c_active;
    END IF;

    
    IF (INSERTING OR UPDATING('STATUS'))
       AND :NEW.status NOT IN (c_active, c_inactive, c_suspended, c_graduated) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'invalid status ' || :NEW.status);
    END IF;

    
    IF (INSERTING OR UPDATING('EMAIL')) AND :NEW.email IS NOT NULL THEN
        v_at := INSTR(:NEW.email, '@');
        IF v_at = 0 OR INSTR(:NEW.email, '.', v_at + 1) = 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                        'invalid e-mail ' || :NEW.email);
        END IF;
    END IF;
END trg_students_validate;
/
SHOW ERRORS TRIGGER trg_students_validate

-- =================================================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : default date and status, check student status and GPA
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ===================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    c_active   CONSTANT VARCHAR2(20) := 'Active';
    c_min_gpa  CONSTANT NUMBER       := 3.0;
    v_status   students.status%TYPE;
    v_gpa      students.gpa%TYPE;
    v_code     courses.course_code%TYPE;
BEGIN
  
    :NEW.enrollment_date := NVL(:NEW.enrollment_date, SYSDATE);
    :NEW.status          := NVL(:NEW.status, c_active);

    
    BEGIN
        SELECT status, gpa INTO v_status, v_gpa
        FROM   students WHERE student_id = :NEW.student_id;

        SELECT course_code INTO v_code
        FROM   courses WHERE course_id = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN RETURN;
    END;

    
    IF NVL(v_status, ' ') <> c_active THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                    'student ' || :NEW.student_id || ' is '
                                    || NVL(v_status, 'without status'));
    END IF;

    
    IF REGEXP_LIKE(v_code, '^[A-Za-z]+5[0-9][0-9]$')
       AND NVL(v_gpa, 0) < c_min_gpa THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    v_code || ' needs a GPA of '
                                    || TO_CHAR(c_min_gpa, 'FM0.00')
                                    || ', student has '
                                    || NVL(TO_CHAR(v_gpa, 'FM0.00'), 'none'));
    END IF;
END trg_enrollments_before_insert;
/
SHOW ERRORS TRIGGER trg_enrollments_before_insert

-- =====================================================================
-- TRIGGER : trg_enrollments_score
-- Purpose : validate and round the score, always derive the grade
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ====================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
DECLARE
    c_score_min CONSTANT NUMBER := 0;
    c_score_max CONSTANT NUMBER := 100;
BEGIN
    
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                    'enrollment ' || :OLD.enrollment_id
                                    || ', change the score instead');
    END IF;

    IF INSERTING OR UPDATING('SCORE') THEN
        
        IF :NEW.score IS NOT NULL
           AND (:NEW.score < c_score_min OR :NEW.score > c_score_max) THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                        'score ' || :NEW.score || ' must be between '
                                        || c_score_min || ' and ' || c_score_max);
        END IF;

        
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    END IF;
END trg_enrollments_score;
/
SHOW ERRORS TRIGGER trg_enrollments_score

-- ==============================================================
-- TRIGGER : trg_courses_protect
-- Purpose : protect courses that have enrollments
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Munyemana Umuhoza Delice Christella | ID: 28208
-- ================================================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    c_active CONSTANT VARCHAR2(20) := 'Active';
    v_count  PLS_INTEGER;
BEGIN
    IF DELETING THEN
       
        SELECT COUNT(*) INTO v_count
        FROM   enrollments WHERE course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                        :OLD.course_code || ' has ' || v_count
                                        || ' enrollment(s)');
        END IF;

    ELSIF UPDATING('MAX_STUDENTS') THEN
        
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status    = c_active;

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                        :OLD.course_code || ' has ' || v_count
                                        || ' Active enrollment(s), new max_students is '
                                        || :NEW.max_students);
        END IF;
    END IF;
END trg_courses_protect;
/
SHOW ERRORS TRIGGER trg_courses_protect

-- =========================================================
-- Tests for Phase 2 
-- =========================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
DECLARE
    
    PROCEDURE run (p_label IN VARCHAR2, p_sql IN VARCHAR2) IS
    BEGIN
        EXECUTE IMMEDIATE p_sql;
        DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 36) || 'OK');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE(RPAD(p_label, 36)
                || SUBSTR(SQLERRM, 1, INSTR(SQLERRM || CHR(10), CHR(10)) - 1));
    END run;
BEGIN
    DBMS_OUTPUT.PUT_LINE('--- R1 students ---');
    run('S1 messy but valid student',
        q'[INSERT INTO students (student_id, first_name, last_name, email, status)
           VALUES (99001, '  jOHN ', ' dOE ', ' John.DOE@Example.COM ', NULL)]');
    FOR r IN (SELECT first_name, last_name, email, status
              FROM students WHERE student_id = 99001) LOOP
        DBMS_OUTPUT.PUT_LINE('   stored: [' || r.first_name || '] [' || r.last_name
                             || '] [' || r.email || '] [' || r.status || ']');
    END LOOP;
    run('S2 e-mail without @',
        q'[INSERT INTO students (student_id, first_name, last_name, email)
           VALUES (99002, 'Ann', 'Lee', 'ann.example.com')]');
    run('S3 no dot after @',
        q'[INSERT INTO students (student_id, first_name, last_name, email)
           VALUES (99003, 'Ann', 'Lee', 'ann@example')]');
    run('S4 invalid status',
        q'[INSERT INTO students (student_id, first_name, last_name, email, status)
           VALUES (99004, 'Ann', 'Lee', 'ann@example.com', 'Gone')]');

    DBMS_OUTPUT.PUT_LINE('--- R2, R3, R11 enrollments ---');
    run('E1 defaults (no date, no status)',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id)
           SELECT 99001, 99001, course_id FROM courses WHERE course_code = 'CS101']');
    FOR r IN (SELECT TO_CHAR(enrollment_date, 'YYYY-MM-DD') AS d, status
              FROM enrollments WHERE enrollment_id = 99001) LOOP
        DBMS_OUTPUT.PUT_LINE('   stored: date ' || r.d || ', status ' || r.status);
    END LOOP;

    UPDATE students SET status = 'Suspended' WHERE student_id = 99001;
    run('E2 student not Active',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id)
           SELECT 99002, 99001, course_id FROM courses WHERE course_code = 'MATH101']');
    UPDATE students SET status = 'Active' WHERE student_id = 99001;

    run('E3 CS501, student has no GPA',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id)
           SELECT 99003, 99001, course_id FROM courses WHERE course_code = 'CS501']');
    UPDATE students SET gpa = 3.5 WHERE student_id = 99001;
    run('E4 CS501, GPA 3.5 is allowed',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id)
           SELECT 99004, 99001, course_id FROM courses WHERE course_code = 'CS501']');

    DBMS_OUTPUT.PUT_LINE('--- R5, R6 score and grade ---');
    run('SC1 score 87.3 with wrong grade A',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id, score, grade)
           SELECT 99005, 99001, course_id, 87.3, 'A' FROM courses WHERE course_code = 'MATH101']');
    FOR r IN (SELECT score, grade FROM enrollments WHERE enrollment_id = 99005) LOOP
        DBMS_OUTPUT.PUT_LINE('   stored: score ' || r.score || ', grade ' || r.grade);
    END LOOP;
    run('SC2 score 105',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id, score)
           SELECT 99006, 99001, course_id, 105 FROM courses WHERE course_code = 'CS201']');
    run('SC3 score -1',
        q'[INSERT INTO enrollments (enrollment_id, student_id, course_id, score)
           SELECT 99007, 99001, course_id, -1 FROM courses WHERE course_code = 'CS202']');
    run('SC4 change grade only',
        q'[UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 99005]');
    run('SC5 change score to 95',
        q'[UPDATE enrollments SET score = 95 WHERE enrollment_id = 99005]');
    FOR r IN (SELECT score, grade FROM enrollments WHERE enrollment_id = 99005) LOOP
        DBMS_OUTPUT.PUT_LINE('   stored: score ' || r.score || ', grade ' || r.grade);
    END LOOP;
    run('SC6 change score to NULL',
        q'[UPDATE enrollments SET score = NULL WHERE enrollment_id = 99005]');
    FOR r IN (SELECT NVL(TO_CHAR(score), 'NULL') AS s, NVL(grade, 'NULL') AS g
              FROM enrollments WHERE enrollment_id = 99005) LOOP
        DBMS_OUTPUT.PUT_LINE('   stored: score ' || r.s || ', grade ' || r.g);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE('--- R9 courses ---');
    run('C1 delete course with enrollments',
        q'[DELETE FROM courses WHERE course_code = 'CS101']');
    run('C2 max_students below Active count',
        q'[UPDATE courses SET max_students = 1 WHERE course_code = 'CS101']');
    run('C3 max_students raised to 60',
        q'[UPDATE courses SET max_students = 60 WHERE course_code = 'CS101']');
    run('C4a insert a course with no students',
        q'[INSERT INTO courses (course_id, course_name, course_code, credits, max_students)
           VALUES (99901, 'Trigger test', 'TST101', 3, 10)]');
    run('C4b delete that empty course',
        q'[DELETE FROM courses WHERE course_id = 99901]');

    
    ROLLBACK;
END;
/