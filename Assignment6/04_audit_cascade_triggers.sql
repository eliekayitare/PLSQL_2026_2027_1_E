
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Mazimpaka Ikirezi Ora Lesly | ID: 27802
-- ===========================================
BEGIN
    IF INSERTING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, old_status, new_status,
            old_score, new_score, old_grade, new_grade
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id,
            :NEW.student_id, :NEW.course_id,
            'I', NULL, :NEW.status,
            NULL, :NEW.score, NULL, :NEW.grade
        );

    ELSIF UPDATING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, old_status, new_status,
            old_score, new_score, old_grade, new_grade
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id,
            :NEW.student_id, :NEW.course_id,
            'U', :OLD.status, :NEW.status,
            :OLD.score, :NEW.score, :OLD.grade, :NEW.grade
        );

    ELSIF DELETING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, old_status, new_status,
            old_score, new_score, old_grade, new_grade
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL, :OLD.enrollment_id,
            :OLD.student_id, :OLD.course_id,
            'D', :OLD.status, NULL,
            :OLD.score, NULL, :OLD.grade, NULL
        );
    END IF;
END;
/






SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_AUDIT';







CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Mazimpaka Ikirezi Ora Lesly | ID: 27802
-- ===========================================
BEGIN
    UPDATE enrollments
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Enrollments dropped: ' || SQL%ROWCOUNT
    );
END;
/





SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_STUDENTS_STATUS_CASCADE';







CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
BEGIN
    FOR r IN (
        SELECT c.course_code,
               c.max_students,
               COUNT(e.enrollment_id) AS active_enrollments
        FROM courses c
        JOIN enrollments e
          ON e.course_id = c.course_id
        WHERE e.status = 'Active'
        GROUP BY c.course_code, c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
    )
    LOOP
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' ||
            r.active_enrollments || ' active enrollments; capacity is ' ||
            r.max_students
        );
    END LOOP;
END;
/






SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_CAPACITY';







-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Mazimpaka Ikirezi Ora Lesly | ID: 27802
-- A statement-level trigger checks maintenance mode
-- before any affected enrollment rows are processed.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are temporarily blocked'
        );
    END IF;
END;
/




SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name = 'TRG_ENROLLMENTS_MAINTENANCE';





SELECT trigger_name, status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;





CREATE OR REPLACE TRIGGER trg_capacity_mutating_test
BEFORE UPDATE ON enrollments
FOR EACH ROW
DECLARE
    v_count NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE course_id = :NEW.course_id
      AND status = 'Active';
END;
/






UPDATE enrollments
SET status = status
WHERE enrollment_id = 1;




DROP TRIGGER trg_capacity_mutating_test;