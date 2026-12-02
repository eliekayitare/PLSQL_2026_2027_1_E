SET SERVEROUTPUT ON;

CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
BEGIN
    IF INSERTING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score,
            old_grade, new_grade, changed_by, changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id,
            :NEW.student_id, :NEW.course_id, 'I',
            NULL, :NEW.status, NULL, :NEW.score,
            NULL, :NEW.grade, USER, SYSTIMESTAMP
        );
    ELSIF UPDATING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score,
            old_grade, new_grade, changed_by, changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id,
            :NEW.student_id, :NEW.course_id, 'U',
            :OLD.status, :NEW.status, :OLD.score, :NEW.score,
            :OLD.grade, :NEW.grade, USER, SYSTIMESTAMP
        );
    ELSIF DELETING THEN
        INSERT INTO enrollment_audit (
            audit_id, enrollment_id, student_id, course_id, action,
            old_status, new_status, old_score, new_score,
            old_grade, new_grade, changed_by, changed_at
        )
        VALUES (
            enrollment_audit_seq.NEXTVAL, :OLD.enrollment_id,
            :OLD.student_id, :OLD.course_id, 'D',
            :OLD.status, NULL, :OLD.score, NULL,
            :OLD.grade, NULL, USER, SYSTIMESTAMP
        );
    END IF;
END;
/

CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
DECLARE
    v_changed NUMBER;
BEGIN
    UPDATE enrollments
    SET status = 'Dropped'
    WHERE student_id = :NEW.student_id
      AND status = 'Active';

    v_changed := SQL%ROWCOUNT;
    DBMS_OUTPUT.PUT_LINE(
        'Student ' || :NEW.student_id ||
        ': ' || v_changed || ' enrollment(s) set to Dropped'
    );
END;
/

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
    v_active_count NUMBER;
    v_max_students NUMBER;
BEGIN
    BEGIN
        SELECT course_code, active_count, max_students
        INTO v_course_code, v_active_count, v_max_students
        FROM (
            SELECT
                c.course_code,
                COUNT(e.enrollment_id) AS active_count,
                c.max_students
            FROM courses c
            JOIN enrollments e
              ON e.course_id = c.course_id
             AND e.status = 'Active'
            GROUP BY c.course_code, c.max_students
            HAVING COUNT(e.enrollment_id) > c.max_students
            ORDER BY c.course_code
        )
        WHERE ROWNUM = 1;

        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_course_full,
            v_course_code || ' has ' || v_active_count ||
            ' of ' || v_max_students || ' seats taken'
        );
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            NULL;
    END;
END;
/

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

SELECT
    trigger_name,
    table_name,
    triggering_event,
    trigger_type,
    status
FROM user_triggers
WHERE trigger_name IN (
    'TRG_ENROLLMENTS_AUDIT',
    'TRG_STUDENTS_STATUS_CASCADE',
    'TRG_ENROLLMENTS_CAPACITY',
    'TRG_ENROLLMENTS_MAINTENANCE'
)
ORDER BY trigger_name;

SELECT object_name, object_type, status
FROM user_objects
WHERE object_type = 'TRIGGER'
  AND object_name IN (
      'TRG_ENROLLMENTS_AUDIT',
      'TRG_STUDENTS_STATUS_CASCADE',
      'TRG_ENROLLMENTS_CAPACITY',
      'TRG_ENROLLMENTS_MAINTENANCE'
  )
ORDER BY object_name;
