-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- File  : Assignment6/03_validation_triggers.sql (Updated Phase 2.2)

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
    -- Rule R2: Default missing enroll_date and status
    IF :NEW.enroll_date IS NULL THEN
        :NEW.enroll_date := TRUNC(SYSDATE);
    END IF;

    IF :NEW.status IS NULL OR TRIM(:NEW.status) IS NULL THEN
        :NEW.status := 'Active';
    ELSE
        :NEW.status := INITCAP(TRIM(:NEW.status));
    END IF;

    -- Look up student status and GPA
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

    -- Reject if student is not Active (-20102)
    IF UPPER(NVL(TRIM(v_student_status), '')) <> 'ACTIVE' THEN
        trg_support_pkg.raise_error(
            p_code   => trg_support_pkg.c_err_student_not_active,
            p_detail => 'Student ' || :NEW.student_id || ' has status "' ||
                        NVL(v_student_status, 'NULL') || '"'
        );
    END IF;

    -- Look up course_code (FK enforces valid course_id)
    SELECT course_code
    INTO   v_course_code
    FROM   courses
    WHERE  course_id = :NEW.course_id;

    -- Reject if course is 500-level and student GPA < 3.0 (-20109)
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