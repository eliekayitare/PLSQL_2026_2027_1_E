--------------------------------------------------------------------------------
-- SCRIPT: 04_audit_cascade_triggers.sql
-- PURPOSE: Phase 3 - Audit, cascading status update, statement-level capacity & maintenance.
-- AUTHOR: Jean D'Amour Ndagijimana | ID: 20251SEN017
--------------------------------------------------------------------------------

SET SERVEROUTPUT ON;

-- =============================================================================
-- TRIGGER: trg_enrollments_audit
-- Table  : ENROLLMENTS
-- Timing : AFTER | Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R7[cite: 20, 23]
-- Author : Jean D'Amour Ndagijimana | ID: 20251SEN017
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
v_action CHAR(1);
BEGIN
IF INSERTING THEN
v_action := 'I';
INSERT INTO enrollment_audit (audit_id, enrollment_id, student_id, course_id, action,old_status, new_status, old_score, new_score, old_grade, new_grade) VALUES (enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, v_action,NULL, :NEW.status, NULL, :NEW.score, NULL, :NEW.grade );
ELSIF UPDATING THEN
v_action := 'U';
INSERT INTO enrollment_audit (audit_id, enrollment_id, student_id, course_id, action,old_status, new_status, old_score, new_score, old_grade, new_grade) VALUES (enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, v_action,:OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade);
ELSIF DELETING THEN
v_action := 'D';
INSERT INTO enrollment_audit (audit_id, enrollment_id, student_id, course_id, action,old_status, new_status, old_score, new_score, old_grade, new_grade) VALUES (enrollment_audit_seq.NEXTVAL, :OLD.enrollment_id, :OLD.student_id, :OLD.course_id, v_action, :OLD.status, NULL, :OLD.score, NULL, :OLD.grade, NULL);
END IF;
END trg_enrollments_audit;
/

-- =============================================================================
-- TRIGGER: trg_students_status_cascade
-- Table  : STUDENTS
-- Timing : AFTER | Level: ROW (WITH WHEN CLAUSE)
-- Events : UPDATE OF status
-- Rules  : R8[cite: 20, 23]
-- Author : Jean D'Amour Ndagijimana | ID: 20251SEN017
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
BEGIN
UPDATE enrollments SET status = 'Dropped' WHERE student_id = :NEW.student_id AND status = 'Active';
DBMS_OUTPUT.PUT_LINE('Cascade R8: Set ' || SQL%ROWCOUNT || ' enrollment(s) to Dropped for student ' || :NEW.student_id);
END trg_students_status_cascade;
/

-- =============================================================================
-- TRIGGER: trg_enrollments_capacity
-- Table  : ENROLLMENTS
-- Timing : AFTER | Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules  : R4[cite: 20, 23]
-- Author : Jean D'Amour Ndagijimana | ID: 20251SEN017
-- =============================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
v_course_code courses.course_code%TYPE;
v_enrolled  NUMBER;
v_max NUMBER;
BEGIN
SELECT c.course_code, COUNT(e.enrollment_id), c.max_students INTO v_course_code, v_enrolled, v_max FROM courses c JOIN enrollments e ON c.course_id = e.course_id
WHERE e.status = 'Active' GROUP BY c.course_id, c.course_code, c.max_students HAVING COUNT(e.enrollment_id) > c.max_students FETCH FIRST 1 ROWS ONLY;

trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full,v_course_code || ' has ' || v_enrolled || ' of ' || v_max || ' seats taken' );
EXCEPTION
WHEN NO_DATA_FOUND THEN
NULL; -- Within capacity limits
END trg_enrollments_capacity;
/

-- =============================================================================
-- TRIGGER: trg_enrollments_maintenance
-- Table  : ENROLLMENTS
-- Timing : BEFORE | Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R10[cite: 20, 23, 24]
-- Author : Jean D'Amour Ndagijimana | ID: 20251SEN017
-- =============================================================================
-- Statement-level is chosen here because maintenance mode applies globally to 
-- the entire DML statement before any rows are processed, preventing unnecessary 
-- row iteration overhead and instantly aborting restricted transactions.
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
IF trg_support_pkg.is_maintenance_mode THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode,'DML operations on ENROLLMENTS are suspended');
END IF;
END trg_enrollments_maintenance;
/