-- ===========================================
-- ASSIGNMENT : 6
-- FILE : 04_audit_cascade_triggers.sql
-- PHASE : 3 - AUDIT, CASCADE AND STATEMENT TRIGGERS
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================


-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R7
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, new_status, new_score, new_grade
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id, :NEW.student_id, :NEW.course_id,
            'I', :NEW.status, :NEW.score, :NEW.grade
        );

    ELSIF UPDATING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, old_status, new_status,
            old_score, new_score, old_grade, new_grade
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :NEW.enrollment_id, :NEW.student_id, :NEW.course_id,
            'U', :OLD.status, :NEW.status,
            :OLD.score, :NEW.score, :OLD.grade, :NEW.grade
        );

    ELSIF DELETING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id,
            action, old_status, old_score, old_grade
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL,
            :OLD.enrollment_id, :OLD.student_id, :OLD.course_id,
            'D', :OLD.status, :OLD.score, :OLD.grade
        );
    END IF;
END;
/


-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table : STUDENTS
-- Timing : AFTER | Level: ROW
-- Events : UPDATE OF status
-- Rules : R8
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
    UPDATE enrollments
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id
      AND status = 'Active';

    DBMS_OUTPUT.PUT_LINE(
        'Student ' || :NEW.student_id ||
        ': ' || SQL%ROWCOUNT || ' active enrollment(s) dropped.'
    );
END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table : ENROLLMENTS
-- Timing : AFTER | Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules : R4
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_id   courses.course_id%TYPE;
    v_course_code courses.course_code%TYPE;
    v_active      NUMBER;
    v_maximum     NUMBER;
BEGIN
    SELECT course_id, course_code, active_count, max_students
    INTO v_course_id, v_course_code, v_active, v_maximum
    FROM (
        SELECT c.course_id,
               c.course_code,
               c.max_students,
               COUNT(e.enrollment_id) AS active_count
        FROM courses c
        JOIN enrollments e ON e.course_id = c.course_id
        WHERE e.status = 'Active'
        GROUP BY c.course_id, c.course_code, c.max_students
        HAVING COUNT(e.enrollment_id) > c.max_students
        ORDER BY COUNT(e.enrollment_id) DESC
    )
    WHERE ROWNUM = 1;

    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_course_code || ' has ' || v_active ||
        ' active enrollments but maximum capacity is ' || v_maximum
    );

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;
END;
/


-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table : ENROLLMENTS
-- Timing : BEFORE | Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules : R10
-- Author : Timee Niwe | ID: 20251SEN047
-- ===========================================

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'Enrollment changes are temporarily disabled'
        );
    END IF;
END;
/

-- ===========================================
-- END OF PHASE 3
-- ===========================================


SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
FROM USER_OBJECTS
WHERE OBJECT_TYPE = 'TRIGGER'
AND OBJECT_NAME IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY OBJECT_NAME;