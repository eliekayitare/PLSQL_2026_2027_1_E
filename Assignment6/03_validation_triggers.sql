SET SERVEROUTPUT ON;

CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_at_position NUMBER;
    v_dot_position NUMBER;
BEGIN

    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    :NEW.last_name  := INITCAP(TRIM(:NEW.last_name));

    IF :NEW.email IS NOT NULL THEN
        :NEW.email := LOWER(TRIM(:NEW.email));

        v_at_position := INSTR(:NEW.email, '@');

        IF v_at_position <= 1 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Invalid email address'
            );
        END IF;

        v_dot_position := INSTR(:NEW.email, '.', v_at_position + 1);

        IF v_dot_position <= v_at_position + 1
           OR v_dot_position = LENGTH(:NEW.email) THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_student,
                'Invalid email address'
            );
        END IF;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    IF :NEW.status NOT IN (
        'Active',
        'Inactive',
        'Suspended',
        'Graduated'
    ) THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid student status: ' || :NEW.status
        );
    END IF;
END;
/

-- ============================================================
-- TRIGGER 2: TRG_ENROLLMENTS_BEFORE_INSERT
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_course_level   VARCHAR2(10);
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := SYSDATE;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    SELECT s.status, s.gpa, c.course_code
    INTO v_student_status, v_student_gpa, v_course_code
    FROM students s
    CROSS JOIN courses c
    WHERE s.student_id = :NEW.student_id
      AND c.course_id = :NEW.course_id;

    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ID ' || :NEW.student_id ||
            ' is not Active'
        );
    END IF;

    v_course_level := REGEXP_SUBSTR(v_course_code, '[0-9]+');

    IF SUBSTR(v_course_level, 1, 1) = '5'
       AND NVL(v_student_gpa, 0) < 3.0 THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_gpa_too_low,
            'Student GPA ' || NVL(TO_CHAR(v_student_gpa), 'NULL') ||
            ' is below 3.0 for course ' || v_course_code
        );
    END IF;
END;
/

-- ============================================================
-- TRIGGER 3: TRG_ENROLLMENTS_SCORE
-- ============================================================

CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Grade cannot be changed without changing the score'
        );
    END IF;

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
END;
/

-- ============================================================
-- TRIGGER 4: TRG_COURSES_PROTECT
-- ============================================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_enrollment_count NUMBER;
    v_active_count     NUMBER;
BEGIN
    IF DELETING THEN

        SELECT COUNT(*)
        INTO v_enrollment_count
        FROM enrollments
        WHERE course_id = :OLD.course_id;

        IF v_enrollment_count > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code ||
                ' has ' || v_enrollment_count || ' enrollment(s)'
            );
        END IF;

    END IF;

    IF UPDATING('MAX_STUDENTS') THEN

        SELECT COUNT(*)
        INTO v_active_count
        FROM enrollments
        WHERE course_id = :OLD.course_id
          AND status = 'Active';

        IF :NEW.max_students IS NOT NULL
           AND :NEW.max_students < v_active_count THEN

            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :OLD.course_code ||
                ' has ' || v_active_count ||
                ' active enrollment(s)'
            );

        END IF;
    END IF;
END;
/

-- ============================================================
-- PHASE 2: VERIFICATION
-- ============================================================

PROMPT ==========================================
PROMPT PHASE 2 - TRIGGER STATUS
PROMPT ==========================================

SELECT
    trigger_name,
    table_name,
    status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY trigger_name;

PROMPT ==========================================
PROMPT PHASE 2 - COMPILATION ERRORS
PROMPT ==========================================

SELECT
    name,
    type,
    line,
    position,
    text
FROM user_errors
WHERE name IN (
    'TRG_STUDENTS_VALIDATE',
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE',
    'TRG_COURSES_PROTECT'
)
ORDER BY name, sequence;

PROMPT ==========================================
PROMPT END OF PHASE 2
PROMPT ==========================================
