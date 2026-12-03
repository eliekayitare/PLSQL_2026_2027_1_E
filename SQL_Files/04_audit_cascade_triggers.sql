-- ===========================================
-- FILE    : 04_audit_cascade_triggers.sql
-- Purpose : Phase 3 - audit, cascade and statement-level triggers
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
SET SERVEROUTPUT ON
SET ECHO ON

-- ===========================================
-- TRIGGER : trg_enrollments_audit
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: ROW
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R7
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
-- Writes to ENROLLMENT_AUDIT only (never reads ENROLLMENTS).
-- For an INSERT the :OLD values are NULL, for a DELETE the :NEW
-- values are NULL, so NVL picks whichever side exists for the keys.
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action enrollment_audit.action%TYPE;
BEGIN
    IF INSERTING THEN
        v_action := trg_support_pkg.c_act_insert;
    ELSIF UPDATING THEN
        v_action := trg_support_pkg.c_act_update;
    ELSE
        v_action := trg_support_pkg.c_act_delete;
    END IF;

    INSERT INTO enrollment_audit
        (audit_id, enrollment_id, student_id, course_id, action,
         old_status, new_status, old_score, new_score,
         old_grade, new_grade)
    VALUES
        (enrollment_audit_seq.NEXTVAL,
         NVL(:NEW.enrollment_id, :OLD.enrollment_id),
         NVL(:NEW.student_id,    :OLD.student_id),
         NVL(:NEW.course_id,     :OLD.course_id),
         v_action,
         :OLD.status, :NEW.status,
         :OLD.score,  :NEW.score,
         :OLD.grade,  :NEW.grade);
END trg_enrollments_audit;
/

-- ===========================================
-- TRIGGER : trg_students_status_cascade
-- Table   : STUDENTS
-- Timing  : AFTER | Level: ROW (with WHEN)
-- Events  : UPDATE OF status
-- Rules   : R8
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
-- The WHEN clause is plain SQL, so it cannot read package constants;
-- 'Active' is written there for that reason only. The body uses the
-- constants. These updates fire the ENROLLMENTS triggers (audit,
-- capacity, maintenance); none of them reads STUDENTS, so there is
-- no mutating-table error.
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NVL(NEW.status, '-') <> 'Active')
DECLARE
    v_rows NUMBER;
BEGIN
    UPDATE enrollments
    SET    status     = trg_support_pkg.c_status_dropped
    WHERE  student_id = :NEW.student_id
    AND    status     = reg_constants_pkg.c_status_active;

    v_rows := SQL%ROWCOUNT;   -- read it straight after the UPDATE
    DBMS_OUTPUT.PUT_LINE(v_rows || ' enrollment(s) of student '
        || :NEW.student_id || ' set to '
        || trg_support_pkg.c_status_dropped);
END trg_students_status_cascade;
/

-- ===========================================
-- TRIGGER : trg_enrollments_capacity
-- Table   : ENROLLMENTS
-- Timing  : AFTER | Level: STATEMENT
-- Events  : INSERT OR UPDATE OF status
-- Rules   : R4
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
-- Runs once, after the whole statement. At that point the table is
-- no longer mutating, so it may be queried. If any course is over
-- capacity the error undoes the whole statement.
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
BEGIN
    FOR r IN (SELECT c.course_code, c.max_students,
                     COUNT(*) AS active_cnt
              FROM   enrollments e
              JOIN   courses     c ON c.course_id = e.course_id
              WHERE  e.status = reg_constants_pkg.c_status_active
              GROUP  BY c.course_id, c.course_code, c.max_students
              HAVING COUNT(*) > c.max_students)
    LOOP
        -- the first course found stops the statement
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,
            r.course_code || ' has ' || r.active_cnt || ' of '
            || r.max_students || ' seats taken');
    END LOOP;
END trg_enrollments_capacity;
/

-- ===========================================
-- TRIGGER : trg_enrollments_maintenance
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: STATEMENT
-- Events  : INSERT OR UPDATE OR DELETE
-- Rules   : R10
-- Author  : Kavumbagu Kenny David | ID: 28305
-- ===========================================
-- Why statement level: the rule is about the whole statement, not
-- about any row's values. It needs no :NEW or :OLD, it is checked
-- once per statement instead of once per row (cheaper on a big
-- UPDATE), and it also blocks a statement that would touch 0 rows.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,
            'try again when the Registrar switches it off');
    END IF;
END trg_enrollments_maintenance;
/

COLUMN trigger_name FORMAT A32
COLUMN trigger_type FORMAT A16
SELECT trigger_name, trigger_type, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_ENROLLMENTS_AUDIT',
                        'TRG_STUDENTS_STATUS_CASCADE',
                        'TRG_ENROLLMENTS_CAPACITY',
                        'TRG_ENROLLMENTS_MAINTENANCE')
ORDER  BY trigger_name;

-- -------------------------------------------
-- Phase 3 quick test (everything is rolled back at the end)
-- -------------------------------------------
DECLARE
    v_eid enrollments.enrollment_id%TYPE;
BEGIN
    -- 3.1 audit: one insert, one update, one delete
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1010, 103)
    RETURNING enrollment_id INTO v_eid;
    UPDATE enrollments SET score = 87.3 WHERE enrollment_id = v_eid;
    DELETE FROM enrollments WHERE enrollment_id = v_eid;

    FOR r IN (SELECT action, old_score, new_score, old_grade, new_grade,
                     changed_by
              FROM   enrollment_audit
              WHERE  enrollment_id = v_eid
              ORDER  BY audit_id)
    LOOP
        DBMS_OUTPUT.PUT_LINE('3.1 audit ' || r.action
            || ' | score ' || NVL(TO_CHAR(r.old_score), '-')
            || ' -> ' || NVL(TO_CHAR(r.new_score), '-')
            || ' | grade ' || NVL(r.old_grade, '-')
            || ' -> ' || NVL(r.new_grade, '-')
            || ' | by ' || r.changed_by);
    END LOOP;

    -- 3.2 cascade: 1049 stops being Active
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;

    -- 3.3 capacity: ENG101 to 3 seats, then one more student
    UPDATE courses SET max_students = 3 WHERE course_id = 115;
    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (enrollment_seq.NEXTVAL, 1020, 115);
        DBMS_OUTPUT.PUT_LINE('3.3 FAIL: no error');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('3.3 capacity -> ' || SQLERRM);
    END;

    -- 3.4 maintenance mode blocks any change
    trg_support_pkg.set_maintenance_mode(TRUE);
    BEGIN
        UPDATE enrollments SET score = score WHERE enrollment_id = 1;
        DBMS_OUTPUT.PUT_LINE('3.4 FAIL: no error');
    EXCEPTION WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('3.4 maintenance -> ' || SQLERRM);
    END;
    trg_support_pkg.set_maintenance_mode(FALSE);
END;
/

ROLLBACK;

-- -------------------------------------------
-- README QUESTION 1 DEMO (run once by hand, NOT part of the normal run)
-- Remove the /* */, run it, screenshot the error, then
-- 1) put the /* */ back, 2) re-run the trg_enrollments_before_insert
--    section of 03_validation_triggers.sql to restore the real trigger.
-- -------------------------------------------
/*
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_active NUMBER;
    v_max    NUMBER;
BEGIN
    -- WRONG PLACE for R4: a row trigger reading its own table
    SELECT COUNT(*) INTO v_active
    FROM   enrollments
    WHERE  course_id = :NEW.course_id
    AND    status    = 'Active';

    SELECT max_students INTO v_max
    FROM   courses WHERE course_id = :NEW.course_id;

    IF v_active >= v_max THEN
        RAISE_APPLICATION_ERROR(-20103, 'Course is full');
    END IF;
END;
/

INSERT INTO enrollments (enrollment_id, student_id, course_id)
SELECT enrollment_seq.NEXTVAL, 1010, 103 FROM dual;

ROLLBACK;
*/
