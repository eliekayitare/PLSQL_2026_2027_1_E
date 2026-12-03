-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- File  : Assignment6/03_validation_triggers.sql (Phase 2.1 - 2.4)

-- 2.1 trg_students_validate
CREATE OR REPLACE TRIGGER trg_students_validate
    BEFORE INSERT OR UPDATE ON students
    FOR EACH ROW
BEGIN
    IF :NEW.first_name IS NOT NULL THEN
        :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    END IF;

    IF :NEW.last_name IS NOT NULL THEN
        :NEW.last_name := INITCAP(TRIM(:NEW.last_name));
    END IF;

    IF :NEW.first_name IS NULL OR :NEW.last_name IS NULL THEN
        trg_support_pkg.raise_error(
            p_code   => trg_support_pkg.c_err_invalid_student,
            p_detail => 'first_name and last_name cannot be null'
        );
    END IF;

    IF :NEW.status IS NULL OR TRIM(:NEW.status) IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated', 'Withdrawn') THEN
        trg_support_pkg.raise_error(
            p_code   => trg_support_pkg.c_err_invalid_student,
            p_detail => 'Invalid student status "' || :NEW.status || '"'
        );
    END IF;
END trg_students_validate;
/

-- 2.2 trg_enrollments_before_insert
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
    BEFORE INSERT ON enrollments
    FOR EACH ROW
DECLARE
    v_student_status students.status%TYPE;
    v_student_gpa    students.gpa%TYPE;
    v_course_code    courses.course_code%TYPE;
    v_course_num_str VARCHAR2(20);
    v_course_level   NUMBER;
BEGIN
    IF :NEW.enroll_date IS NULL THEN
        :NEW.enroll_date := TRUNC(SYSDATE);
    END IF;

    IF :NEW.status IS NULL OR TRIM(:NEW.status) IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    BEGIN
        SELECT status, gpa
        INTO   v_student_status, v_student_gpa
        FROM   students
        WHERE  student_id = :NEW.student_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            trg_support_pkg.raise_error(
                p_code   => trg_support_pkg.c_err_invalid_student,
                p_detail => 'Student ID ' || NVL(TO_CHAR(:NEW.student_id), 'NULL') || ' not found'
            );
    END;

    IF UPPER(NVL(TRIM(v_student_status), '')) <> 'ACTIVE' THEN
        trg_support_pkg.raise_error(
            p_code   => trg_support_pkg.c_err_student_not_active,
            p_detail => 'Student ' || :NEW.student_id || ' has status "' ||
                        NVL(v_student_status, 'NULL') || '"'
        );
    END IF;

    SELECT course_code
    INTO   v_course_code
    FROM   courses
    WHERE  course_id = :NEW.course_id;

    v_course_num_str := REGEXP_SUBSTR(v_course_code, '[0-9]+');
    IF v_course_num_str IS NOT NULL THEN
        v_course_level := TO_NUMBER(v_course_num_str);
        IF v_course_level >= 500 AND NVL(v_student_gpa, 0) < 3.0 THEN
            trg_support_pkg.raise_error(
                p_code   => trg_support_pkg.c_err_gpa_too_low,
                p_detail => 'Course ' || v_course_code ||
                            ' requires GPA >= 3.0; student ' || :NEW.student_id ||
                            ' has GPA ' || NVL(TO_CHAR(v_student_gpa, 'FM990.00'), 'NULL')
            );
        END IF;
    END IF;
END trg_enrollments_before_insert;
/

-- 2.3 trg_enrollments_score
CREATE OR REPLACE TRIGGER trg_enrollments_score
    BEFORE INSERT OR UPDATE OF score, grade ON enrollments
    FOR EACH ROW
DECLARE
    v_score_changed BOOLEAN := FALSE;
    v_grade_changed BOOLEAN := FALSE;
BEGIN
    IF UPDATING('SCORE') THEN
        v_score_changed := (:NEW.score IS NULL AND :OLD.score IS NOT NULL)
                        OR (:NEW.score IS NULL AND :OLD.score IS NOT NULL)
                        OR (:NEW.score <> :OLD.score);
    END IF;

    IF UPDATING('GRADE') THEN
        v_grade_changed := (:NEW.grade IS NULL AND :OLD.grade IS NOT NULL)
                        OR (:NEW.grade IS NULL AND :OLD.grade IS NOT NULL)
                        OR (:NEW.grade <> :OLD.grade);
    END IF;

    IF UPDATING('GRADE') AND v_grade_changed AND NOT v_score_changed THEN
        trg_support_pkg.raise_error(
            p_code   => trg_support_pkg.c_err_grade_change,
            p_detail => 'Cannot change grade without changing score (enrollment_id=' ||
                        NVL(TO_CHAR(:NEW.enrollment_id), 'NULL') || ')'
        );
    END IF;

    IF INSERTING OR (UPDATING('SCORE') AND v_score_changed) THEN
        IF :NEW.score IS NOT NULL THEN
            IF :NEW.score < 0 OR :NEW.score > 100 THEN
                trg_support_pkg.raise_error(
                    p_code   => trg_support_pkg.c_err_invalid_score,
                    p_detail => 'Score ' || :NEW.score || ' must be between 0 and 100 (enrollment_id=' ||
                                NVL(TO_CHAR(:NEW.enrollment_id), 'NEW') || ')'
                );
            END IF;

            :NEW.score := reg_util_pkg.round_score(:NEW.score);
            :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
        ELSE
            :NEW.grade := NULL;
        END IF;
    ELSIF INSERTING AND :NEW.grade IS NOT NULL THEN
        trg_support_pkg.raise_error(
            p_code   => trg_support_pkg.c_err_grade_change,
            p_detail => 'Cannot set grade without a score on insert'
        );
    END IF;
END trg_enrollments_score;
/

-- 2.4 trg_courses_protect
CREATE OR REPLACE TRIGGER trg_courses_protect
    BEFORE DELETE OR UPDATE OF max_students ON courses
    FOR EACH ROW
DECLARE
    v_total_enrollments  NUMBER := 0;
    v_active_enrollments NUMBER := 0;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
        INTO   v_total_enrollments
        FROM   enrollments
        WHERE  course_id = :OLD.course_id;

        IF v_total_enrollments > 0 THEN
            trg_support_pkg.raise_error(
                p_code   => trg_support_pkg.c_err_course_in_use,
                p_detail => 'Cannot delete course ' || :OLD.course_code ||
                            ' (ID=' || :OLD.course_id || ') because it has ' ||
                            v_total_enrollments || ' enrollment(s)'
            );
        END IF;
    END IF;

    IF UPDATING('MAX_STUDENTS') THEN
        IF :NEW.max_students < 0 THEN
            trg_support_pkg.raise_error(
                p_code   => trg_support_pkg.c_err_capacity_too_low,
                p_detail => 'max_students cannot be negative for course ' || :NEW.course_code
            );
        END IF;

        SELECT COUNT(*)
        INTO   v_active_enrollments
        FROM   enrollments
        WHERE  course_id = :NEW.course_id
          AND  UPPER(TRIM(status)) = 'ACTIVE';

        IF :NEW.max_students < v_active_enrollments THEN
            trg_support_pkg.raise_error(
                p_code   => trg_support_pkg.c_err_capacity_too_low,
                p_detail => 'Course ' || :NEW.course_code || ' currently has ' ||
                            v_active_enrollments || ' Active enrollment(s); cannot set max_students to ' ||
                            :NEW.max_students
            );
        END IF;
    END IF;
END trg_courses_protect;
/


