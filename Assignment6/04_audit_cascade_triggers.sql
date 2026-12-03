-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- File  : Assignment6/04_phase3_triggers.sql (Phases 3.1 & 3.2)

-- 3.1 trg_enrollments_audit
CREATE OR REPLACE TRIGGER trg_enrollments_audit
    AFTER INSERT OR UPDATE OR DELETE ON enrollments
    FOR EACH ROW
DECLARE
    v_action        enrollment_audit.action%TYPE;
    v_enrollment_id enrollment_audit.enrollment_id%TYPE;
    v_student_id    enrollment_audit.student_id%TYPE;
    v_course_id     enrollment_audit.course_id%TYPE;
    v_old_status    enrollment_audit.old_status%TYPE;
    v_new_status    enrollment_audit.new_status%TYPE;
    v_old_score     enrollment_audit.old_score%TYPE;
    v_new_score     enrollment_audit.new_score%TYPE;
    v_old_grade     enrollment_audit.old_grade%TYPE;
    v_new_grade     enrollment_audit.new_grade%TYPE;
BEGIN
    IF INSERTING THEN
        v_action        := 'I';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
        v_old_status    := NULL;
        v_new_status    := :NEW.status;
        v_old_score     := NULL;
        v_new_score     := :NEW.score;
        v_old_grade     := NULL;
        v_new_grade     := :NEW.grade;
    ELSIF UPDATING THEN
        v_action        := 'U';
        v_enrollment_id := :NEW.enrollment_id;
        v_student_id    := :NEW.student_id;
        v_course_id     := :NEW.course_id;
        v_old_status    := :OLD.status;
        v_new_status    := :NEW.status;
        v_old_score     := :OLD.score;
        v_new_score     := :NEW.score;
        v_old_grade     := :OLD.grade;
        v_new_grade     := :NEW.grade;
    ELSIF DELETING THEN
        v_action        := 'D';
        v_enrollment_id := :OLD.enrollment_id;
        v_student_id    := :OLD.student_id;
        v_course_id     := :OLD.course_id;
        v_old_status    := :OLD.status;
        v_new_status    := NULL;
        v_old_score     := :OLD.score;
        v_new_score     := NULL;
        v_old_grade     := :OLD.grade;
        v_new_grade     := NULL;
    END IF;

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
    ) VALUES (
        enrollment_audit_seq.NEXTVAL,
        v_enrollment_id,
        v_student_id,
        v_course_id,
        v_action,
        v_old_status,
        v_new_status,
        v_old_score,
        v_new_score,
        v_old_grade,
        v_new_grade,
        USER,
        SYSTIMESTAMP
    );
END trg_enrollments_audit;
/

-- 3.2 trg_students_status_cascade
CREATE OR REPLACE TRIGGER trg_students_status_cascade
    AFTER UPDATE OF status ON students
    FOR EACH ROW
    WHEN (
        UPPER(TRIM(OLD.status)) = 'ACTIVE'
        AND NVL(UPPER(TRIM(NEW.status)), 'NULL') <> 'ACTIVE'
        AND NVL(UPPER(TRIM(OLD.status)), 'NULL') <> NVL(UPPER(TRIM(NEW.status)), 'NULL')
    )
DECLARE
    v_updated_cnt NUMBER := 0;
BEGIN
    UPDATE enrollments
    SET    status = 'Dropped'
    WHERE  student_id = :NEW.student_id
      AND  UPPER(TRIM(status)) = 'ACTIVE';

    v_updated_cnt := SQL%ROWCOUNT;

    DBMS_OUTPUT.PUT_LINE(
        'trg_students_status_cascade: student_id=' || :NEW.student_id ||
        ' status ' || :OLD.status || ' -> ' || :NEW.status ||
        '; Active enrollments set to Dropped: ' || v_updated_cnt
    );
END trg_students_status_cascade;
/

-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- File  : Assignment6/04_phase3_triggers.sql (Phase 3.3)

CREATE OR REPLACE TRIGGER trg_enrollments_capacity
    AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code courses.course_code%TYPE;
    v_course_name courses.course_name%TYPE;
    v_max_cap     courses.max_students%TYPE;
    v_active_cnt  NUMBER;
BEGIN
    SELECT c.course_code,
           c.course_name,
           c.max_students,
           COUNT(e.enrollment_id)
    INTO   v_course_code,
           v_course_name,
           v_max_cap,
           v_active_cnt
    FROM   courses c
    JOIN   enrollments e
           ON e.course_id = c.course_id
    WHERE  UPPER(TRIM(e.status)) = 'ACTIVE'
      AND  c.max_students IS NOT NULL
    GROUP  BY c.course_id,
              c.course_code,
              c.course_name,
              c.max_students
    HAVING COUNT(e.enrollment_id) > c.max_students
    FETCH  FIRST 1 ROW ONLY;

    trg_support_pkg.raise_error(
        p_code   => trg_support_pkg.c_err_course_full,
        p_detail => 'Course ' || v_course_code || ' (' || v_course_name ||
                    ') has ' || v_active_cnt || ' Active enrollment(s), exceeding max_students (' ||
                    v_max_cap || ')'
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL; -- No course exceeds max_students for Active enrollments
END trg_enrollments_capacity;
/


-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- File  : Assignment6/04_phase3_triggers.sql (Phase 3.4)

CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
    BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    /*
     * Why BEFORE statement-level (no FOR EACH ROW) is the right level:
     * Maintenance mode applies to the entire DML statement and table state at once,
     * not individual rows after work has started. Running once BEFORE the statement
     * rejects disallowed INSERT, UPDATE, or DELETE operations immediately—before any
     * rows are touched, before row-level validation/audit/cascade triggers fire, and
     * without repeating the maintenance check on every row.
     */
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            p_code   => trg_support_pkg.c_err_maintenance,
            p_detail => 'ENROLLMENTS modifications are blocked while maintenance mode is active'
        );
    END IF;
END trg_enrollments_maintenance;
/

-- Author: Isano Manyovu Prince Julien | Student ID: 29762
-- Quick Test for trg_enrollments_maintenance (Phase 3.4)
SET SERVEROUTPUT ON;

DECLARE
    v_sid NUMBER;
    v_cid NUMBER;
    v_eid NUMBER;
BEGIN
    SELECT MIN(student_id)
    INTO   v_sid
    FROM   students
    WHERE  UPPER(TRIM(status)) = 'ACTIVE';

    SELECT MIN(course_id)
    INTO   v_cid
    FROM   courses
    WHERE  TO_NUMBER(NVL(REGEXP_SUBSTR(course_code, '[0-9]+'), '100')) < 500;

    SELECT NVL(MAX(enrollment_id), 0) + 9960
    INTO   v_eid
    FROM   enrollments;

    IF v_sid IS NULL OR v_cid IS NULL THEN
        DBMS_OUTPUT.PUT_LINE('Need an ACTIVE student and a <500-level course to run maintenance test.');
        RETURN;
    END IF;

    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Setter note: ' || SQLERRM);
    END;

    BEGIN
        INSERT INTO enrollments (enrollment_id, student_id, course_id, enroll_date, status, score, grade)
        VALUES (v_eid, v_sid, v_cid, TRUNC(SYSDATE), 'Active', NULL, NULL);
        DBMS_OUTPUT.PUT_LINE('ERROR: Statement was not blocked in maintenance mode');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Blocked as expected -> SQLCODE=' || SQLCODE || ' | ' || SQLERRM);
    END;

    BEGIN
        trg_support_pkg.set_maintenance_mode(FALSE);
    EXCEPTION
        WHEN OTHERS THEN
            NULL;
    END;

    ROLLBACK;
END;
/    


