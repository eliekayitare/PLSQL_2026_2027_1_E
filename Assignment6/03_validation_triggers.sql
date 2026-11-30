
-- ============================================================
-- ASSIGNMENT 6: GUARDING THE REGISTRAR DATA - TRIGGERS
-- PHASE 2: VALIDATION TRIGGERS
-- Course: INSY 8311 - Database Development with PL/SQL
-- Author: Emerance Himbazwe
-- Student ID: 28769
-- ============================================================


-- ============================================================
-- TRIGGER: trg_students_validate
-- Table: STUDENTS
-- Timing: BEFORE | Level: ROW
-- Events: INSERT OR UPDATE
-- Rules: R1
-- Author: Emerance Himbazwe | ID: 28769
-- Purpose: Standardize student names, email and status,
--          and reject invalid student information.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
BEGIN
    -- Standardize student names.
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    -- Standardize email when supplied.
    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));

        -- Email must contain one @ and a dot after it.
        IF INSTR(:NEW.email, '@') = 0
           OR INSTR(:NEW.email, '@',
                    INSTR(:NEW.email, '@') + 1) > 0
           OR INSTR(:NEW.email, '.',
                    INSTR(:NEW.email, '@') + 1) = 0
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Invalid email address: ' || :NEW.email
            );
        END IF;
    END IF;

    -- Default missing status to Active.
    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    -- Accept only the four statuses specified in R1.
    IF :NEW.status NOT IN
       ('Active', 'Inactive', 'Suspended', 'Graduated')
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;
END;
/


-- ============================================================
-- TRIGGER: trg_enrollments_before_insert
-- Table: ENROLLMENTS
-- Timing: BEFORE | Level: ROW
-- Events: INSERT
-- Rules: R2, R3, R11
-- Author: Emerance Himbazwe | ID: 28769
-- Purpose: Set enrollment defaults, allow only Active students,
--          and enforce the GPA requirement for 500-level courses.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_student_found  BOOLEAN := FALSE;
BEGIN
    -- R2: Set default enrollment date and status.
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    -- Look up student and course information.
    BEGIN
        SELECT s.status, s.gpa, c.course_code
        INTO v_student_status, v_student_gpa, v_course_code
        FROM students s
        CROSS JOIN courses c
        WHERE s.student_id = :NEW.student_id
          AND c.course_id = :NEW.course_id;

    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;

    -- R3: Only Active students may be enrolled.
    -- Unknown students are handled by the foreign key constraint.
    IF v_student_status IS NULL
       OR UPPER(TRIM(v_student_status)) <> 'ACTIVE'
    THEN
        IF v_student_status IS NOT NULL
           OR (v_student_status IS NULL
               AND v_student_gpa IS NOT NULL)
        THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_student_not_active,
                'Student ID ' || :NEW.student_id ||
                ' is not Active'
            );
        END IF;
    END IF;

    -- R11: 500-level courses require a GPA of at least 3.0.
    IF v_course_code IS NOT NULL
       AND TO_NUMBER(SUBSTR(v_course_code, -3))
           BETWEEN 500 AND 599
       AND NVL(v_student_gpa, 0) < 3.0
    THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Course ' || v_course_code ||
            ' requires a GPA of at least 3.0'
        );
    END IF;
END;
/


-- ============================================================
-- TRIGGER: trg_enrollments_score
-- Table: ENROLLMENTS
-- Timing: BEFORE | Level: ROW
-- Events: INSERT OR UPDATE OF score, grade
-- Rules: R5, R6
-- Author: Emerance Himbazwe | ID: 28769
-- Purpose: Validate and round scores and derive grades.
--          Prevent independent grade changes.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    -- R6: A grade cannot be changed without changing the score.
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Update the score instead of changing the grade alone'
        );
    END IF;

    -- R5: A NULL score must produce a NULL grade.
    IF :NEW.score IS NULL THEN
        :NEW.grade := NULL;
    ELSE
        -- R5: Scores must be between 0 and 100.
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score must be between 0 and 100'
            );
        END IF;

        -- Round the score to the nearest 0.5.
        :NEW.score := reg_util_pkg.round_score(:NEW.score);

        -- Always derive the grade from the rounded score.
        :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
    END IF;
END;
/


-- ============================================================
-- TRIGGER: trg_courses_protect
-- Table: COURSES
-- Timing: BEFORE | Level: ROW
-- Events: DELETE OR UPDATE OF max_students
-- Rules: R9
-- Author: Emerance Himbazwe | ID: 28769
-- Purpose: Prevent deletion of courses with enrollments and
--          prevent capacity from falling below Active enrollment.
-- ============================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
BEGIN
    IF DELETING THEN
        -- R9: A course with any enrollments cannot be deleted.
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code ||
                ' has existing enrollments'
            );
        END IF;

    ELSIF UPDATING('MAX_STUDENTS') THEN
        -- R9: Capacity cannot be lower than Active enrollments.
        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students < v_enrollment_count THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code ||
                ' has ' || v_enrollment_count ||
                ' Active enrollments'
            );
        END IF;
    END IF;
END;
/


-- ============================================================
-- PHASE 2: TRIGGER COMPILATION VERIFICATION
-- ============================================================

SELECT
    OBJECT_NAME,
    OBJECT_TYPE,
    STATUS
FROM USER_OBJECTS
WHERE OBJECT_NAME IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY OBJECT_TYPE, OBJECT_NAME;


-- ============================================================
-- PHASE 2: CHECK FOR COMPILATION ERRORS
-- ============================================================

SELECT
    NAME,
    TYPE,
    LINE,
    POSITION,
    TEXT
FROM USER_ERRORS
WHERE NAME IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY NAME, SEQUENCE;


-- ============================================================
-- END OF PHASE 2
-- ============================================================
