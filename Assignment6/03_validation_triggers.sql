-- =============================================================
-- Assignment 6 | Phase 2 : Row-level validation triggers (BEFORE)
-- Author : [Your Name] | ID: [Your ID]
-- =============================================================

-- ===========================================
-- TRIGGER : trg_students_validate
-- Purpose : Clean names and e-mail, default and validate status
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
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

    -- e-mail needs an '@' and a '.' after it
    IF INSTR(:NEW.email, '@') = 0
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0 THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'Invalid e-mail: ' || :NEW.email);
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                    'Invalid status: ' || :NEW.status);
    END IF;
END trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Purpose : Default date/status; check student is Active and GPA for 500-level
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
    BEFORE INSERT ON enrollments
    FOR EACH ROW
DECLARE
    c_min_gpa_500 CONSTANT NUMBER := 3.0;
    v_status      students.status%TYPE;
    v_gpa         students.gpa%TYPE;
    v_course_code courses.course_code%TYPE;
BEGIN
    -- R2: defaults
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Look up the student and the course (other tables, so no mutating error)
    BEGIN
        SELECT s.status, s.gpa, c.course_code
        INTO   v_status, v_gpa, v_course_code
        FROM   students s, courses c
        WHERE  s.student_id = :NEW.student_id
        AND    c.course_id  = :NEW.course_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RETURN;  -- unknown student/course: the foreign keys reject it
    END;

    -- R3
    IF v_status <> 'Active' THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                    'Student ' || :NEW.student_id || ' is ' || v_status);
    END IF;

    -- R11: 500-level course codes (e.g. CS501)
    IF REGEXP_LIKE(v_course_code, '^[A-Za-z]+5[0-9]{2}$')
       AND NVL(v_gpa, 0) < c_min_gpa_500 THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    'Student ' || :NEW.student_id || ' has GPA ' || v_gpa
                                    || ', ' || v_course_code || ' needs ' || c_min_gpa_500);
    END IF;
END trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Purpose : Validate and round the score, derive the grade, block direct grade changes
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
    BEFORE INSERT OR UPDATE OF score, grade ON enrollments
    FOR EACH ROW
    FOLLOWS trg_enrollments_before_insert
BEGIN
    -- R6: grade named in the SET clause but score not
    IF NOT INSERTING AND UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                                    'Enrollment ' || :OLD.enrollment_id
                                    || ': change the score, not the grade');
    END IF;

    -- R5
    IF :NEW.score IS NULL THEN
        :NEW.grade := NULL;
    ELSE
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                                        'Score ' || :NEW.score || ' is not between 0 and 100');
        END IF;
        :NEW.score := reg_util_pkg.round_score(:NEW.score);
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    END IF;
END trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Purpose : Block deleting a course in use and lowering capacity below active enrollments
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : [Your Name] | ID: [Your ID]
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
    BEFORE DELETE OR UPDATE OF max_students ON courses
    FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_count > 0 THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                                        :OLD.course_code || ' still has ' || v_count
                                        || ' enrollment(s)');
        END IF;

    ELSIF UPDATING THEN
        SELECT COUNT(*)
        INTO   v_count
        FROM   enrollments
        WHERE  course_id = :OLD.course_id
        AND    status    = 'Active';

        IF :NEW.max_students < v_count THEN
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                                        :OLD.course_code || ' has ' || v_count
                                        || ' Active enrollments, new maximum is '
                                        || :NEW.max_students);
        END IF;
    END IF;
END trg_courses_protect;
/
