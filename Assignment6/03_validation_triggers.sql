-- ===========================================
-- TRIGGER : trg_students_validate
-- Rules   : R1
-- Author  : Nelia Pius Okumu 
-- ID      : 28215
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Clean names and email
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));
    :NEW.email      := LOWER(TRIM(:NEW.email));

    -- Default status
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Validate email
    IF :NEW.email IS NULL
       OR INSTR(:NEW.email, '@') <= 1
       OR INSTR(:NEW.email, '.', INSTR(:NEW.email, '@') + 1) = 0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email address'
        );
    END IF;

    -- Validate status
    IF :NEW.status NOT IN (
        'Active',
        'Inactive',
        'Suspended',
        'Graduated'
    )
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status'
        );
    END IF;
END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Rules   : R2, R3, R11
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT OR UPDATE ON enrollments
FOR EACH ROW
DECLARE
    l_student_status students.status%TYPE;
    l_student_gpa    students.gpa%TYPE;
    l_course_code    courses.course_code%TYPE;
BEGIN
    -- R2: supply defaults for a new enrollment
    IF INSERTING THEN
        IF :NEW.enrollment_date IS NULL THEN
            :NEW.enrollment_date := SYSDATE;
        END IF;

        IF :NEW.status IS NULL THEN
            :NEW.status := 'Active';
        END IF;
    END IF;

    -- R3 and R11:
    -- Check eligibility when inserting an enrollment
    -- or when the student/course is changed.
    IF INSERTING
       OR UPDATING('STUDENT_ID')
       OR UPDATING('COURSE_ID')
    THEN

        SELECT status, gpa
        INTO l_student_status, l_student_gpa
        FROM students
        WHERE student_id = :NEW.student_id;

        SELECT course_code
        INTO l_course_code
        FROM courses
        WHERE course_id = :NEW.course_id;

        -- R3: only Active students may enroll
        IF l_student_status <> 'Active' THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_student_not_active,
                'Student ' || :NEW.student_id || ' is not Active'
            );
        END IF;

        -- R11: 500-level course requires GPA >= 3.0
        IF SUBSTR(l_course_code, 3, 1) = '5'
           AND NVL(l_student_gpa, 0) < 3.0
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                l_course_code || ' requires GPA 3.0 or higher'
            );
        END IF;

    END IF;
END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Rules   : R5, R6
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R6: grade cannot be changed by itself
    IF UPDATING('GRADE')
       AND NOT UPDATING('SCORE')
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Grade can only change when score changes'
        );
    END IF;

    -- R5: validate and derive grade from score
    IF INSERTING OR UPDATING('SCORE') THEN

        IF :NEW.score IS NOT NULL THEN

            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    trg_support_pkg.c_err_invalid_score,
                    'Score must be between 0 and 100'
                );
            END IF;

            :NEW.score := reg_util_pkg.round_score(:NEW.score);
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);

        ELSE
            :NEW.grade := NULL;
        END IF;

    END IF;
END;
/


-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Rules   : R9
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    l_enrollment_count NUMBER;
BEGIN

    -- R9: course cannot be deleted if it has enrollments
    IF DELETING THEN

        SELECT COUNT(*)
        INTO l_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF l_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code ||
                ' still has enrollments'
            );
        END IF;

    END IF;


    -- R9: capacity cannot be lower than
    -- current number of Active enrollments
    IF UPDATING('MAX_STUDENTS') THEN

        SELECT COUNT(*)
        INTO l_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < l_enrollment_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                :OLD.course_code || ' has ' ||
                l_enrollment_count ||
                ' Active enrollments'
            );
        END IF;

    END IF;

END;
/

-- Compile
SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY object_name, object_type;