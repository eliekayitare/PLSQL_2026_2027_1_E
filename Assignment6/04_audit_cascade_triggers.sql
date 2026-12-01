-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Rules   : R7
-- Name    : Nelia Pius Okumu 
-- ID      : 28215
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN

    IF INSERTING THEN

        INSERT INTO enrollment_audit (
            audit_id,
            enrollment_id,
            student_id,
            course_id,
            action,
            old_status,
            new_status,
            old_score,
            new_score,
            old_grade,
            new_grade,
            changed_by,
            changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id,
            :NEW.student_id,
            :NEW.course_id,
            'I',
            NULL,
            :NEW.status,
            NULL,
            :NEW.score,
            NULL,
            :NEW.grade,
            USER,
            SYSTIMESTAMP
        );

    ELSIF UPDATING THEN

        INSERT INTO enrollment_audit (
            audit_id,
            enrollment_id,
            student_id,
            course_id,
            action,
            old_status,
            new_status,
            old_score,
            new_score,
            old_grade,
            new_grade,
            changed_by,
            changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id,
            :NEW.student_id,
            :NEW.course_id,
            'U',
            :OLD.status,
            :NEW.status,
            :OLD.score,
            :NEW.score,
            :OLD.grade,
            :NEW.grade,
            USER,
            SYSTIMESTAMP
        );

    ELSIF DELETING THEN

        INSERT INTO enrollment_audit (
            audit_id,
            enrollment_id,
            student_id,
            course_id,
            action,
            old_status,
            new_status,
            old_score,
            new_score,
            old_grade,
            new_grade,
            changed_by,
            changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :OLD.enrollment_id,
            :OLD.student_id,
            :OLD.course_id,
            'D',
            :OLD.status,
            NULL,
            :OLD.score,
            NULL,
            :OLD.grade,
            NULL,
            USER,
            SYSTIMESTAMP
        );

    END IF;

END;
/


-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Rules   : R8
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (
    OLD.status = 'Active'
    AND NEW.status <> 'Active'
)
BEGIN

    UPDATE enrollments
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Cascade: ' || SQL%ROWCOUNT ||
        ' enrollment(s) set to Dropped for student ' ||
        :NEW.student_id
    );

END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Rules   : R4
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN

    FOR r IN (
        SELECT
            c.course_code,
            c.max_students,
            COUNT(e.enrollment_id) AS active_count
        FROM courses c
        JOIN enrollments e
            ON e.course_id = c.course_id
        WHERE e.status = 'Active'
        GROUP BY
            c.course_code,
            c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    )
    LOOP

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' ||
            r.active_count || ' of ' ||
            r.max_students || ' seats taken'
        );

    END LOOP;

END;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Rules   : R10
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN

    IF trg_support_pkg.is_maintenance_mode THEN

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'ENROLLMENTS changes are temporarily disabled'
        );

    END IF;

END;
/

-- Compile
SELECT object_name,
       object_type,
       status
FROM user_objects
WHERE object_name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY object_name;

--Mutating-table experiment
ALTER TRIGGER trg_enrollments_capacity DISABLE;

-- ===========================================
-- TEMPORARY MUTATING-TABLE TEST
-- Purpose : Demonstrate why R4 cannot be
--           implemented in a row-level trigger
-- ===========================================

CREATE OR REPLACE TRIGGER trg_test_capacity_row
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    l_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO l_count
    FROM enrollments
    WHERE course_id = :NEW.course_id
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Current active enrollments: ' || l_count
    );
END;
/

-- Testing
INSERT INTO enrollments (
    enrollment_id,
    student_id,
    course_id,
    enrollment_date,
    status
)
SELECT
    9999,
    student_id,
    101,
    SYSDATE,
    'Active'
FROM students
WHERE student_id = 1001;

-- clean up the temporary trigger
DROP TRIGGER trg_test_capacity_row;

-- restore the real trigger
ALTER TRIGGER trg_enrollments_capacity ENABLE;

-- Verify
SELECT trigger_name,
       status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_TEST_CAPACITY_ROW'
);