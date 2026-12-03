-- =========================================================================
-- SCRIPT: 04_audit_cascade_triggers.sql
-- Phase 3: Audit, Status Cascade, and Statement-Level Capacity/Maintenance Triggers
-- Author: Patrick NIYONKURU | ID: 20251SEN018
-- =========================================================================

-- =========================================================================
-- TRIGGER: trg_enrollments_audit
-- Table  : ENROLLMENTS
-- Timing : AFTER | Level: ROW
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R7
-- =========================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
v_action CHAR(1);
BEGIN
IF INSERTING THEN
v_action := 'T';
INSERT INTO enrollment_audit (audit_id, enrollment_id, student_id, course_id, action,old_status, new_status, old_score, new_score, old_grade, new_grade) VALUES (enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, v_action,NULL, :NEW.status, NULL, :NEW.score, NULL, :NEW.grade);
ELSIF UPDATING THEN
v_action := 'U';
INSERT INTO enrollment_audit (audit_id, enrollment_id, student_id, course_id, action,old_status, new_status, old_score, new_score, old_grade, new_grade ) VALUES (enrollment_audit_seq.NEXTVAL, :NEW.enrollment_id, :NEW.student_id, :NEW.course_id, v_action,:OLD.status, :NEW.status, :OLD.score, :NEW.score, :OLD.grade, :NEW.grade);
ELSIF DELETING THEN
v_action := 'D';
INSERT INTO enrollment_audit (audit_id, enrollment_id, student_id, course_id, action,old_status, new_status, old_score, new_score, old_grade, new_grade ) VALUES (enrollment_audit_seq.NEXTVAL, :OLD.enrollment_id, :OLD.student_id, :OLD.course_id, v_action,:OLD.status, NULL, :OLD.score, NULL, :OLD.grade, NULL);
END IF;
END trg_enrollments_audit;
/


-- =========================================================================
-- TRIGGER: trg_students_status_cascade
-- Table  : STUDENTS
-- Timing : AFTER | Level: ROW (with WHEN clause)
-- Events : UPDATE OF status
-- Rules  : R8
-- =========================================================================
CREATE OR REPLACE TRIGGER trg_students_status_cascade
AFTER UPDATE OF status ON students
FOR EACH ROW
WHEN (OLD.status = 'Active' AND NEW.status <> 'Active')
DECLARE
v_rows NUMBER;
BEGIN
UPDATE enrollments
SET status = 'Dropped'
WHERE student_id = :NEW.student_id
AND status = 'Active';

v_rows := SQL%ROWCOUNT;
DBMS_OUTPUT.PUT_LINE('Cascade Status Change: Student ID ' || :NEW.student_id || ' status changed from Active to ' || :NEW.status || '. ' || v_rows || ' active enrollment(s) set to Dropped.');
END trg_students_status_cascade;
/


-- =========================================================================
-- TRIGGER: trg_enrollments_capacity
-- Table  : ENROLLMENTS
-- Timing : AFTER | Level: STATEMENT
-- Events : INSERT OR UPDATE OF status
-- Rules  : R4
-- =========================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
v_bad_course courses.course_code%TYPE;
v_excess NUMBER;
BEGIN
-- Check if any course exceeds max_students
BEGIN
SELECT c.course_code, (cnt.active_cnt - c.max_students) INTO v_bad_course, v_excess FROM courses c JOIN (SELECT course_id, COUNT(*) AS active_cnt FROM enrollments
WHERE status = 'Active' GROUP BY course_id) cnt ON c.course_id = cnt.course_id
WHERE cnt.active_cnt > c.max_students
FETCH FIRST 1 ROWS ONLY;

trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'Course ' || v_bad_course || ' exceeds capacity limit.');
EXCEPTION
WHEN NO_DATA_FOUND THEN
NULL;
END;
END trg_enrollments_capacity;
/


-- =========================================================================
-- TRIGGER: trg_enrollments_maintenance
-- Table  : ENROLLMENTS
-- Timing : BEFORE | Level: STATEMENT
-- Events : INSERT OR UPDATE OR DELETE
-- Rules  : R10
-- =========================================================================
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
IF trg_support_pkg.is_maintenance_mode THEN
trg_support_pkg.raise_error(trg_support_pkg.c_err_maintenance_mode);
END IF;
END trg_enrollments_maintenance;
/