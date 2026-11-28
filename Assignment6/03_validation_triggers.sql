-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================

SET SERVEROUTPUT ON

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- e-mail must contain '@' and a '.' after it
    IF :NEW.email IS NOT NULL
       AND (INSTR(:NEW.email, '@') = 0
            OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@')) = 0) THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'e-mail ' || :NEW.email || ' is not valid');
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'status ' || :NEW.status || ' is not allowed');
    END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_status students.status%TYPE;
    v_gpa    students.gpa%TYPE;
    v_code   courses.course_code%TYPE;
BEGIN
    -- R2: defaults
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- look up the student and the course; an unknown student or course is
    -- left to the foreign keys, which reject the row after this trigger
    BEGIN
        SELECT s.status, s.gpa, c.course_code
        INTO   v_status, v_gpa, v_code
        FROM   students s, courses c
        WHERE  s.student_id = :NEW.student_id
        AND    c.course_id  = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;
    END;

    -- R3: only Active students may be enrolled
    IF v_status <> 'Active' THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                    'student ' || :NEW.student_id || ' is ' || v_status);
    END IF;

    -- R11: 500-level courses need a GPA of at least 3.0
    IF TRUNC(TO_NUMBER(REGEXP_SUBSTR(v_code, '[0-9]+')) / 100) = 5
       AND NVL(v_gpa, 0) < 3.0 THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    v_code || ' needs a GPA of 3.0, student ' ||
                                    :NEW.student_id || ' has ' || NVL(TO_CHAR(v_gpa), 'none'));
    END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R6: the grade can only change through the score
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                    'enrollment ' || :OLD.enrollment_id ||
                                    ' grade can only change through the score');
    END IF;

    -- R5: validate, round and derive the grade
    IF INSERTING OR UPDATING('SCORE') THEN
        IF :NEW.score IS NOT NULL AND (:NEW.score < 0 OR :NEW.score > 100) THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                        'score ' || :NEW.score || ' is not between 0 and 100');
        END IF;

        IF :NEW.score IS NULL THEN
            :NEW.grade := NULL;
        ELSE
            :NEW.score := reg_util_pkg.round_score(:NEW.score);
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
        END IF;
    END IF;
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Kavumbagu Nicolas | ID: 28289
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_count PLS_INTEGER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                        :OLD.course_code || ' still has ' || v_count || ' enrollment(s)');
        END IF;
    ELSIF UPDATING THEN
        SELECT COUNT(*) INTO v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status = 'Active';

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                        :OLD.course_code || ' has ' || v_count ||
                                        ' Active enrollment(s), cannot set max_students to ' || :NEW.max_students);
        END IF;
    END IF;
END trg_courses_protect;
/
