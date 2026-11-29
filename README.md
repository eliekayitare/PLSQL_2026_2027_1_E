NAMES: CYOMORO BRUCE 
Reg:29843 
SQL Assignment6:Query Logic and Explanations.

Setup and SQL Baseline : 01_setup_and_baseline.sql
The Explanation for for the execution of  01_setup_and_baseline.sql through my work.
Assignment 6 — Database Triggers, Audit Trail, and Verification

01 Setup & Baseline :01_setup_and_baseline.sql
Drops existing `ENROLLMENT_AUDIT` and `ENROLLMENT_AUDIT_SEQ` safely so the script can re-run, creates them for audit logging, and runs three baseline queries to check grade mismatches, course capacity, and name/email formatting before triggers exist.

The Query Provided on my work 
DECLARE
    v_cnt NUMBER;
BEGIN
    SELECT COUNT(*)
    INTO v_cnt
    FROM user_tables
    WHERE table_name = 'ENROLLMENT_AUDIT';

    IF v_cnt > 0 THEN
        EXECUTE IMMEDIATE 'DROP TABLE enrollment_audit CASCADE CONSTRAINTS';
    END IF;

    SELECT COUNT(*)
    INTO v_cnt
    FROM user_sequences
    WHERE sequence_name = 'ENROLLMENT_AUDIT_SEQ';

    IF v_cnt > 0 THEN
        EXECUTE IMMEDIATE 'DROP SEQUENCE enrollment_audit_seq';
    END IF;
END;
/

CREATE SEQUENCE enrollment_audit_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

CREATE TABLE enrollment_audit (
    audit_id      NUMBER PRIMARY KEY,
    enrollment_id NUMBER NOT NULL,
    student_id    NUMBER NOT NULL,
    course_id     NUMBER NOT NULL,
    action        CHAR(1) NOT NULL
                  CONSTRAINT chk_audit_action CHECK (action IN ('I', 'U', 'D')),
    old_status    VARCHAR2(20),
    new_status    VARCHAR2(20),
    old_score     NUMBER(5,2),
    new_score     NUMBER(5,2),
    old_grade     VARCHAR2(2),
    new_grade     VARCHAR2(2),
    changed_by    VARCHAR2(30) DEFAULT USER NOT NULL,
    changed_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL
);

-- Baseline Query 1: Grade mismatches on graded enrollments
PROMPT === BASELINE 1: GRADE MISMATCHES ===
SELECT
    e.enrollment_id,
    s.first_name || ' ' || s.last_name AS student_name,
    c.course_code,
    e.score,
    e.grade AS stored_grade,
    CASE
        WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
        WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
        WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
        WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
        ELSE 'F'
    END AS correct_grade
FROM enrollments e
JOIN students s ON s.student_id = e.student_id
JOIN courses c  ON c.course_id = e.course_id
WHERE e.score IS NOT NULL
  AND NVL(e.grade, 'X') <> CASE
        WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
        WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
        WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
        WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
        ELSE 'F'
    END
ORDER BY e.enrollment_id;

-- Baseline Query 2: Courses exceeding max_students for Active enrollments
PROMPT === BASELINE 2: CAPACITY CHECK ===
SELECT
    c.course_id,
    c.course_code,
    c.max_students,
    COUNT(e.enrollment_id) AS active_enrollments
FROM courses c
JOIN enrollments e
  ON e.course_id = c.course_id
 AND e.status = 'Active'
GROUP BY c.course_id, c.course_code, c.max_students
HAVING COUNT(e.enrollment_id) > c.max_students
ORDER BY c.course_id;

-- Baseline Query 3: Student name and email formatting check
PROMPT === BASELINE 3: STUDENT FORMATTING CHECK ===
SELECT
    student_id,
    first_name,
    last_name,
    email,
    status
FROM students
WHERE email IS NULL
   OR email <> LOWER(email)
   OR first_name IS NULL
   OR first_name <> INITCAP(TRIM(first_name))
   OR last_name IS NULL
   OR last_name <> INITCAP(TRIM(last_name))
ORDER BY student_id;

02 Support Package (`02_trg_support_pkg.sql`)
Creates `trg_support_pkg with error constants (`-20101` to `-20109`), `raise_error`, and maintenance-mode controls (`set_maintenance_mode`, `is_maintenance_mode`), while reusing `reg_util_pkg` from Assignment 5.

The Query Provided is
CREATE OR REPLACE PACKAGE trg_support_pkg AS
    c_err_invalid_student   CONSTANT PLS_INTEGER := -20101;
    c_err_student_not_active CONSTANT PLS_INTEGER := -20102;
    c_err_course_full       CONSTANT PLS_INTEGER := -20103;
    c_err_invalid_score     CONSTANT PLS_INTEGER := -20104;
    c_err_grade_change      CONSTANT PLS_INTEGER := -20105;
    c_err_course_in_use     CONSTANT PLS_INTEGER := -20106;
    c_err_capacity_too_low  CONSTANT PLS_INTEGER := -20107;
    c_err_maintenance_mode  CONSTANT PLS_INTEGER := -20108;
    c_err_gpa_too_low       CONSTANT PLS_INTEGER := -20109;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    );

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN);

    FUNCTION is_maintenance_mode RETURN BOOLEAN;
END trg_support_pkg;
/

CREATE OR REPLACE PACKAGE BODY trg_support_pkg AS
    g_maintenance_mode BOOLEAN := FALSE;

    FUNCTION error_message(p_code IN PLS_INTEGER) RETURN VARCHAR2 IS
    BEGIN
        CASE p_code
            WHEN c_err_invalid_student THEN
                RETURN 'Invalid student data';
            WHEN c_err_student_not_active THEN
                RETURN 'Student is not active';
            WHEN c_err_course_full THEN
                RETURN 'Course is full';
            WHEN c_err_invalid_score THEN
                RETURN 'Score must be between 0 and 100';
            WHEN c_err_grade_change THEN
                RETURN 'Grade cannot be changed directly; update score instead';
            WHEN c_err_course_in_use THEN
                RETURN 'Course has existing enrollments and cannot be deleted';
            WHEN c_err_capacity_too_low THEN
                RETURN 'New capacity is lower than current active enrollments';
            WHEN c_err_maintenance_mode THEN
                RETURN 'Enrollments table is currently in maintenance mode';
            WHEN c_err_gpa_too_low THEN
                RETURN 'Student GPA is below required minimum for 500-level course';
            ELSE
                RETURN 'Trigger policy violation';
        END CASE;
    END error_message;

    PROCEDURE raise_error(
        p_code   IN PLS_INTEGER,
        p_detail IN VARCHAR2 DEFAULT NULL
    ) IS
        v_msg VARCHAR2(4000);
    BEGIN
        v_msg := error_message(p_code);
        IF p_detail IS NOT NULL THEN
            v_msg := v_msg || ': ' || p_detail;
        END IF;
        RAISE_APPLICATION_ERROR(p_code, v_msg);
    END raise_error;

    PROCEDURE set_maintenance_mode(p_on IN BOOLEAN) IS
    BEGIN
        g_maintenance_mode := NVL(p_on, FALSE);
    END set_maintenance_mode;

    FUNCTION is_maintenance_mode RETURN BOOLEAN IS
    BEGIN
        RETURN g_maintenance_mode;
    END is_maintenance_mode;
END trg_support_pkg;
/

-- Phase 1 verification block
SET SERVEROUTPUT ON
BEGIN
    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_course_full, 'CS202 has 25 of 25 seats taken');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 1 SQLCODE: ' || SQLCODE || ' | Expected: ' || trg_support_pkg.c_err_course_full);
            DBMS_OUTPUT.PUT_LINE('Test 1 SQLERRM: ' || SQLERRM);
    END;

    BEGIN
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low, 'GPA 2.40 < 3.00');
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('Test 2 SQLCODE: ' || SQLCODE || ' | Expected: ' || trg_support_pkg.c_err_gpa_too_low);
            DBMS_OUTPUT.PUT_LINE('Test 2 SQLERRM: ' || SQLERRM);
    END;

    DBMS_OUTPUT.PUT_LINE('round_score(87.3) = ' || reg_util_pkg.round_score(87.3));
    DBMS_OUTPUT.PUT_LINE('letter_grade(87.5) = ' || reg_util_pkg.letter_grade(87.5));
END;
/


03 BEFORE Row Triggers (`03_validation_triggers.sql`)
Enforces row-level rules before changes are saved: cleans student names/emails and checks status/email , sets enrollment defaults and checks active status/500-level GPA rounds scores and sets/protects grades and protects courses with enrollments or active seats .

The Query Provided:
-- File   : 03_validation_triggers.sql
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
    v_email  VARCHAR2(320);
    v_at_pos PLS_INTEGER;
BEGIN
    IF :NEW.first_name IS NOT NULL THEN
        :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
    END IF;

    IF :NEW.last_name IS NOT NULL THEN
        :NEW.last_name := INITCAP(TRIM(:NEW.last_name));
    END IF;

    IF :NEW.email IS NOT NULL THEN
        v_email := LOWER(TRIM(:NEW.email));
        :NEW.email := v_email;
    ELSE
        v_email := NULL;
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid status "' || :NEW.status || '"'
        );
    END IF;

    IF v_email IS NULL OR INSTR(v_email, ' ') > 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Invalid email format "' || NVL(:NEW.email, 'NULL') || '"'
        );
    END IF;

    v_at_pos := INSTR(v_email, '@');
    IF v_at_pos = 0 OR INSTR(v_email, '.', v_at_pos + 1) = 0 THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_invalid_student,
            'Email must contain @ followed by a dot: "' || v_email || '"'
        );
    END IF;
END trg_students_validate;
/
-- TRIGGER : trg_enrollments_before_insert
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
    v_student_status VARCHAR2(20);
    v_gpa            NUMBER(4,2);
    v_course_code    VARCHAR2(20);
    v_course_num_str VARCHAR2(20);
    v_course_num     NUMBER;
BEGIN
    IF :NEW.enrollment_date IS NULL THEN
        :NEW.enrollment_date := TRUNC(SYSDATE);
    END IF;

    IF :NEW.status IS NULL THEN
        :NEW.status := 'Active';
    END IF;

    SELECT status, gpa
      INTO v_student_status, v_gpa
      FROM students
     WHERE student_id = :NEW.student_id;

    SELECT course_code
      INTO v_course_code
      FROM courses
     WHERE course_id = :NEW.course_id;

    IF v_student_status <> 'Active' THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_student_not_active,
            'Student ' || :NEW.student_id || ' has status ' || v_student_status
        );
    END IF;

    v_course_num_str := REGEXP_SUBSTR(v_course_code, '[0-9]+$');
    IF v_course_num_str IS NOT NULL THEN
        v_course_num := TO_NUMBER(v_course_num_str);
        IF v_course_num BETWEEN 500 AND 599 AND NVL(v_gpa, 0) < 3.0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_gpa_too_low,
                'Course ' || v_course_code || ' requires GPA >= 3.0 (student GPA: ' || NVL(TO_CHAR(v_gpa), 'NULL') || ')'
            );
        END IF;
    END IF;
END trg_enrollments_before_insert;
/
-- TRIGGER : trg_enrollments_score
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
DECLARE
    v_rounded_score NUMBER(5,2);
BEGIN
    IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_grade_change,
            'Enrollment ' || :NEW.enrollment_id
        );
    END IF;

    IF :NEW.score IS NOT NULL THEN
        IF :NEW.score < 0 OR :NEW.score > 100 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_invalid_score,
                'Score ' || :NEW.score || ' out of range [0..100]'
            );
        END IF;

        v_rounded_score := reg_util_pkg.round_score(:NEW.score);
        :NEW.score      := v_rounded_score;
        :NEW.grade      := reg_util_pkg.letter_grade(v_rounded_score);
    ELSE
        :NEW.grade := NULL;
    END IF;
END trg_enrollments_score;
/

-- TRIGGER : trg_courses_protect
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
    v_total_enrollments  NUMBER;
    v_active_enrollments NUMBER;
BEGIN
    IF DELETING THEN
        SELECT COUNT(*)
          INTO v_total_enrollments
          FROM enrollments
         WHERE course_id = :OLD.course_id;

        IF v_total_enrollments > 0 THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_course_in_use,
                'Course ' || :OLD.course_code || ' has ' || v_total_enrollments || ' enrollment(s)'
            );
        END IF;
    END IF;

    IF UPDATING('MAX_STUDENTS') THEN
        SELECT COUNT(*)
          INTO v_active_enrollments
          FROM enrollments
         WHERE course_id = :NEW.course_id
           AND status = 'Active';

        IF :NEW.max_students < v_active_enrollments THEN
            trg_support_pkg.raise_error(
                trg_support_pkg.c_err_capacity_too_low,
                'Course ' || :NEW.course_code || ' has ' || v_active_enrollments ||
                ' active enrollments; cannot set max_students to ' || :NEW.max_students
            );
        END IF;
    END IF;
END trg_courses_protect;
/


04 Audit, Cascade & Statement Triggers (`04_audit_cascade_triggers.sql`)
Logs `I`/`U`/`D` changes in `ENROLLMENT_AUDIT` (R7), drops active enrollments when a student leaves `'Active'` status (R8), checks course capacity at statement level (R4), and blocks DML during maintenance mode (R10).

The Query Is This:
-- Task to do : 04_audit_cascade_triggers.sql
CREATE OR REPLACE TRIGGER trg_enrollments_audit
AFTER INSERT OR UPDATE OR DELETE ON enrollments
FOR EACH ROW
DECLARE
    v_action        CHAR(1);
    v_enrollment_id enrollments.enrollment_id%TYPE;
    v_student_id    enrollments.student_id%TYPE;
    v_course_id     enrollments.course_id%TYPE;
    v_old_status    enrollments.status%TYPE;
    v_new_status    enrollments.status%TYPE;
    v_old_score     enrollments.score%TYPE;
    v_new_score     enrollments.score%TYPE;
    v_old_grade     enrollments.grade%TYPE;
    v_new_grade     enrollments.grade%TYPE;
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
    ELSE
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

-- TRIGGER : trg_students_status_cascade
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
        'Cascade for student ' || :NEW.student_id ||
        ': ' || SQL%ROWCOUNT || ' active enrollment(s) set to Dropped.'
    );
END trg_students_status_cascade;
/
-- TRIGGER : trg_enrollments_capacity
CREATE OR REPLACE TRIGGER trg_enrollments_capacity
AFTER INSERT OR UPDATE OF status ON enrollments
DECLARE
    v_course_code VARCHAR2(20);
    v_active_cnt  PLS_INTEGER;
    v_max_stud    PLS_INTEGER;
BEGIN
    SELECT course_code, active_cnt, max_students
      INTO v_course_code, v_active_cnt, v_max_stud
      FROM (
          SELECT c.course_code,
                 COUNT(e.enrollment_id) AS active_cnt,
                 c.max_students
            FROM enrollments e
            JOIN courses c ON c.course_id = e.course_id
           WHERE e.status = 'Active'
           GROUP BY c.course_id, c.course_code, c.max_students
          HAVING COUNT(e.enrollment_id) > c.max_students
      )
     WHERE ROWNUM = 1;

    trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_full,
        v_course_code || ' has ' || v_active_cnt || ' of ' || v_max_stud || ' seats taken'
    );
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        NULL;
END trg_enrollments_capacity;
/
-- TRIGGER : trg_enrollments_maintenance
CREATE OR REPLACE TRIGGER trg_enrollments_maintenance
BEFORE INSERT OR UPDATE OR DELETE ON enrollments
BEGIN
    IF trg_support_pkg.is_maintenance_mode THEN
        trg_support_pkg.raise_error(
            trg_support_pkg.c_err_maintenance_mode,
            'DML blocked on ENROLLMENTS'
        );
    END IF;
END trg_enrollments_maintenance;
/


05 Audit Report (`05_report_pkg_audit.sql`)
Adds `report_pkg.audit_report` using an explicit outer cursor (`OPEN`/`FETCH`/`CLOSE`) for audited enrollments and a parameterized inner cursor `FOR` loop to print changes and count `I`,`U`, and `D` rows.

The Query Is Provided:
-- Task to do : 05_report_pkg_audit.sql
CREATE OR REPLACE PACKAGE report_pkg AS
    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    );
END report_pkg;
/

CREATE OR REPLACE PACKAGE BODY report_pkg AS
    FUNCTION fmt_num(p_val IN NUMBER) RETURN VARCHAR2 IS
    BEGIN
        IF p_val IS NULL THEN
            RETURN 'NULL';
        END IF;
        RETURN TO_CHAR(p_val);
    END fmt_num;

    FUNCTION fmt_str(p_val IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        IF p_val IS NULL THEN
            RETURN 'NULL';
        END IF;
        RETURN p_val;
    END fmt_str;

    PROCEDURE audit_report(
        p_since IN TIMESTAMP DEFAULT TRUNC(SYSTIMESTAMP)
    ) IS
        CURSOR c_enrollments IS
            SELECT DISTINCT a.enrollment_id
              FROM enrollment_audit a
             WHERE a.changed_at >= p_since
             ORDER BY a.enrollment_id;

        CURSOR c_audits(p_enrollment_id NUMBER) IS
            SELECT a.audit_id,
                   a.enrollment_id,
                   a.action,
                   a.old_status,
                   a.new_status,
                   a.old_score,
                   a.new_score,
                   a.old_grade,
                   a.new_grade,
                   a.changed_by,
                   a.changed_at,
                   s.first_name || ' ' || s.last_name AS student_name,
                   c.course_code
              FROM enrollment_audit a
              JOIN students s ON s.student_id = a.student_id
              JOIN courses c  ON c.course_id = a.course_id
             WHERE a.enrollment_id = p_enrollment_id
               AND a.changed_at >= p_since
             ORDER BY a.changed_at, a.audit_id;

        v_enrollment_id enrollment_audit.enrollment_id%TYPE;
        v_inserts       PLS_INTEGER := 0;
        v_updates       PLS_INTEGER := 0;
        v_deletes       PLS_INTEGER := 0;
        v_score_change  VARCHAR2(100);
        v_grade_change  VARCHAR2(100);
        v_time_str      VARCHAR2(20);
        v_line          VARCHAR2(4000);
    BEGIN
        DBMS_OUTPUT.PUT_LINE(
            '=== ENROLLMENT AUDIT REPORT (SINCE ' ||
            TO_CHAR(p_since, 'YYYY-MM-DD HH24:MI:SS') ||
            ') ==='
        );

        OPEN c_enrollments;
        LOOP
            FETCH c_enrollments INTO v_enrollment_id;
            EXIT WHEN c_enrollments%NOTFOUND;

            FOR r_aud IN c_audits(v_enrollment_id) LOOP
                CASE r_aud.action
                    WHEN 'I' THEN v_inserts := v_inserts + 1;
                    WHEN 'U' THEN v_updates := v_updates + 1;
                    WHEN 'D' THEN v_deletes := v_deletes + 1;
                    ELSE NULL;
                END CASE;

                v_score_change := fmt_num(r_aud.old_score) || ' -> ' || fmt_num(r_aud.new_score);
                v_grade_change := fmt_str(r_aud.old_grade) || ' -> ' || fmt_str(r_aud.new_grade);
                v_time_str     := TO_CHAR(r_aud.changed_at, 'HH24:MI:SS');

                v_line := 'Enrollment ' || r_aud.enrollment_id
                          || ' | ' || r_aud.student_name
                          || ' | ' || r_aud.course_code
                          || ' | ' || r_aud.action
                          || ' | score ' || v_score_change
                          || ' | grade ' || v_grade_change
                          || ' | by ' || r_aud.changed_by
                          || ' at ' || v_time_str;

                DBMS_OUTPUT.PUT_LINE(v_line);
            END LOOP;
        END LOOP;
        CLOSE c_enrollments;

        DBMS_OUTPUT.PUT_LINE('--- Summary ---');
        DBMS_OUTPUT.PUT_LINE(
            'Inserts: ' || v_inserts ||
            ', Updates: ' || v_updates ||
            ', Deletes: ' || v_deletes
        );
    END audit_report;
END report_pkg;
/


 06.Go-Live Test (`06_go_live_test.sql`)
Tests rules with plain SQL (`G1`–`G18`) in one transaction without `registrar_pkg`, prints `audit_report`, and runs `ROLLBACK` to restore original data.
Q2 (`ALTER TRIGGER` DDL): `ALTER TRIGGER` is DDL and auto-commits in Oracle, so trigger management stays out of `06_go_live_test.sql` to keep `ROLLBACK` intact.
 Q3 (Redundant `registrar_pkg` checks): `[Write 1–2 sentences on whether you keep or remove duplicate R3/R4/R11 checks in registrar_pkg and why.]`


The Query Is Provided To Show What We used :
-- Task to do  : 06_go_live_test.sql
SET SERVEROUTPUT ON

DECLARE
    v_rows_cnt     NUMBER;
    v_student_id   students.student_id%TYPE;
    v_course_id    courses.course_id%TYPE;
    v_enr_id       enrollments.enrollment_id%TYPE;
    v_first_name   students.first_name%TYPE;
    v_last_name    students.last_name%TYPE;
    v_email        students.email%TYPE;
    v_status       students.status%TYPE;
    v_enr_date     enrollments.enrollment_date%TYPE;
    v_enr_status   enrollments.status%TYPE;
    v_score        enrollments.score%TYPE;
    v_grade        enrollments.grade%TYPE;
    v_max_stud     courses.max_students%TYPE;
    v_ins_cnt      NUMBER := 0;
    v_upd_cnt      NUMBER := 0;
    v_del_cnt      NUMBER := 0;
    v_stud_cnt     NUMBER;
    v_enr_cnt      NUMBER;
    v_aud_cnt      NUMBER;
BEGIN
    -- G1: Re-score existing graded enrollments to align grades with R5
    BEGIN
        UPDATE enrollments
           SET score = score
         WHERE score IS NOT NULL;
        v_rows_cnt := SQL%ROWCOUNT;

        SELECT COUNT(*)
          INTO v_rows_cnt
          FROM enrollments e
         WHERE e.score IS NOT NULL
           AND NVL(e.grade, '##') <> CASE
                 WHEN ROUND(e.score * 2) / 2 >= 90 THEN 'A'
                 WHEN ROUND(e.score * 2) / 2 >= 80 THEN 'B'
                 WHEN ROUND(e.score * 2) / 2 >= 70 THEN 'C'
                 WHEN ROUND(e.score * 2) / 2 >= 60 THEN 'D'
                 ELSE 'F'
             END;

        IF SQL%ROWCOUNT >= 0 AND v_rows_cnt = 0 THEN
            DBMS_OUTPUT.PUT_LINE('G1: PASS (0 mismatches remaining)');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G1: FAIL (mismatches left: ' || v_rows_cnt || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G1: FAIL - ' || SQLERRM);
    END;

    -- G2: Insert student with messy casing and no status
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_student_id FROM students;

        INSERT INTO students (student_id, first_name, last_name, email)
        VALUES (v_student_id, '  jane ', ' DOE', 'Jane.Doe@Email.com');

        SELECT first_name, last_name, email, status
          INTO v_first_name, v_last_name, v_email, v_status
          FROM students
         WHERE student_id = v_student_id;

        IF v_first_name = 'Jane' AND v_last_name = 'Doe'
           AND v_email = 'jane.doe@email.com' AND v_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G2: PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G2: FAIL (' || v_first_name || '/' || v_last_name || '/' || v_email || '/' || v_status || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G2: FAIL - ' || SQLERRM);
    END;

    -- G3: Invalid email -> -20101
    BEGIN
        SELECT NVL(MAX(student_id), 0) + 1 INTO v_student_id FROM students;
        INSERT INTO students (student_id, first_name, last_name, email, status)
        VALUES (v_student_id, 'Jane', 'Doe', 'jane.doe-at-email', 'Active');
        DBMS_OUTPUT.PUT_LINE('G3: FAIL (expected -20101)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G3: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G3: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G4: Update student 1001 status to invalid 'Expelled' -> -20101
    BEGIN
        UPDATE students
           SET status = 'Expelled'
         WHERE student_id = 1001;
        DBMS_OUTPUT.PUT_LINE('G4: FAIL (expected -20101)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_student THEN
                DBMS_OUTPUT.PUT_LINE('G4: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G4: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G5: Insert enrollment for student 1010, course 103, no date or status
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '103' OR course_id = 103;
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1010, v_course_id);

        SELECT enrollment_date, status
          INTO v_enr_date, v_enr_status
          FROM enrollments
         WHERE enrollment_id = v_enr_id;

        IF TRUNC(v_enr_date) = TRUNC(SYSDATE) AND v_enr_status = 'Active' THEN
            DBMS_OUTPUT.PUT_LINE('G5: PASS (enrollment_id=' || v_enr_id || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G5: FAIL (date=' || TO_CHAR(v_enr_date, 'YYYY-MM-DD') || ', status=' || v_enr_status || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G5: FAIL - ' || SQLERRM);
    END;

    -- G6: Insert enrollment for student 1016, course 110 -> -20109 (or expected error)
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '110' OR course_id = 110;
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1016, v_course_id);
        DBMS_OUTPUT.PUT_LINE('G6: FAIL (expected -20109)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_gpa_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G6: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G6: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G7: Update student 1049 status to 'Suspended' -> cascades to Dropped
    BEGIN
        UPDATE students
           SET status = 'Suspended'
         WHERE student_id = 1049;

        SELECT COUNT(*)
          INTO v_rows_cnt
          FROM enrollments
         WHERE student_id = 1049
           AND status = 'Dropped';

        IF v_rows_cnt >= 1 THEN
            DBMS_OUTPUT.PUT_LINE('G7: PASS (dropped=' || v_rows_cnt || ')');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G7: FAIL (dropped=' || v_rows_cnt || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G7: FAIL - ' || SQLERRM);
    END;

    -- G8: Insert enrollment for student 1049, course 105 -> -20102
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '105' OR course_id = 105;
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1049, v_course_id);
        DBMS_OUTPUT.PUT_LINE('G8: FAIL (expected -20102)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_student_not_active THEN
                DBMS_OUTPUT.PUT_LINE('G8: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G8: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G9: Update course 115 max_students to 3
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '115' OR course_id = 115;

        UPDATE courses
           SET max_students = 3
         WHERE course_id = v_course_id;

        SELECT max_students INTO v_max_stud FROM courses WHERE course_id = v_course_id;
        IF v_max_stud = 3 THEN
            DBMS_OUTPUT.PUT_LINE('G9: PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G9: FAIL');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G9: FAIL - ' || SQLERRM);
    END;

    -- G10: Insert enrollment student 1020 into course 115 -> -20103
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '115' OR course_id = 115;
        SELECT NVL(MAX(enrollment_id), 0) + 1 INTO v_enr_id FROM enrollments;

        INSERT INTO enrollments (enrollment_id, student_id, course_id)
        VALUES (v_enr_id, 1020, v_course_id);
        DBMS_OUTPUT.PUT_LINE('G10: FAIL (expected -20103)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_full THEN
                DBMS_OUTPUT.PUT_LINE('G10: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G10: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G11: Update course 115 max_students to 2 -> -20107
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '115' OR course_id = 115;

        UPDATE courses
           SET max_students = 2
         WHERE course_id = v_course_id;
        DBMS_OUTPUT.PUT_LINE('G11: FAIL (expected -20107)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_capacity_too_low THEN
                DBMS_OUTPUT.PUT_LINE('G11: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G11: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G12: Update the G5 enrollment score to 87.3 -> 87.5, grade B
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '103' OR course_id = 103;
        SELECT enrollment_id
          INTO v_enr_id
          FROM enrollments
         WHERE student_id = 1010
           AND course_id = v_course_id;

        UPDATE enrollments
           SET score = 87.3
         WHERE enrollment_id = v_enr_id;

        SELECT score, grade
          INTO v_score, v_grade
          FROM enrollments
         WHERE enrollment_id = v_enr_id;

        IF v_score = 87.5 AND v_grade = 'B' THEN
            DBMS_OUTPUT.PUT_LINE('G12: PASS');
        ELSE
            DBMS_OUTPUT.PUT_LINE('G12: FAIL (score=' || v_score || ', grade=' || v_grade || ')');
        END IF;
    EXCEPTION
        WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('G12: FAIL - ' || SQLERRM);
    END;

    -- G13: Update enrollment 5 score to 105 -> -20104
    BEGIN
        UPDATE enrollments
           SET score = 105
         WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G13: FAIL (expected -20104)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_invalid_score THEN
                DBMS_OUTPUT.PUT_LINE('G13: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G13: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G14: Update enrollment 5 grade to 'A' -> -20105
    BEGIN
        UPDATE enrollments
           SET grade = 'A'
         WHERE enrollment_id = 5;
        DBMS_OUTPUT.PUT_LINE('G14: FAIL (expected -20105)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_grade_change THEN
                DBMS_OUTPUT.PUT_LINE('G14: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G14: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G15: Delete course 101 -> -20106
    BEGIN
        SELECT course_id INTO v_course_id FROM courses WHERE course_code = '101' OR course_id = 101;
        DELETE FROM courses WHERE course_id = v_course_id;
        DBMS_OUTPUT.PUT_LINE('G15: FAIL (expected -20106)');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE = trg_support_pkg.c_err_course_in_use THEN
                DBMS_OUTPUT.PUT_LINE('G15: PASS');
            ELSE
                DBMS_OUTPUT.PUT_LINE('G15: FAIL - ' || SQLERRM);
            END IF;
    END;

    -- G16: Maintenance mode ON -> DELETE enrollment 75 (-20108) -> Maintenance mode OFF
    BEGIN
        trg_support_pkg.set_maintenance_mode(TRUE);
        BEGIN
            DELETE FROM enrollments WHERE enrollment_id = 75;
            DBMS_OUTPUT.PUT_LINE('G16: FAIL (expected -20108)');
        EXCEPTION
            WHEN OTHERS THEN
                IF SQLCODE = trg_support_pkg.c_err_maintenance_mode THEN
                    DBMS_OUTPUT.PUT_LINE('G16: PASS');
                ELSE
                    DBMS_OUTPUT.PUT_LINE('G16: FAIL - ' || SQLERRM);
                END IF;
        END;
        trg_support_pkg.set_maintenance_mode(FALSE);
    END;

    -- G17: Count ENROLLMENT_AUDIT rows by action and run report_pkg.audit_report
    SELECT NVL(SUM(CASE WHEN action = 'I' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'U' THEN 1 ELSE 0 END), 0),
           NVL(SUM(CASE WHEN action = 'D' THEN 1 ELSE 0 END), 0)
      INTO v_ins_cnt, v_upd_cnt, v_del_cnt
      FROM enrollment_audit;

    DBMS_OUTPUT.PUT_LINE('G17 Audit Counts -> I = ' || v_ins_cnt || ', U = ' || v_upd_cnt || ', D = ' || v_del_cnt);

    report_pkg.audit_report(TRUNC(SYSTIMESTAMP));
END;
/

-- G18: Rollback entire test transaction and verify original state
ROLLBACK;

SELECT COUNT(*) AS enrollments_count FROM enrollments;
SELECT COUNT(*) AS students_count FROM students;
SELECT max_students AS course_115_max_students FROM courses WHERE course_code = '115' OR course_id = 115;
SELECT COUNT(*) AS audit_rows_count FROM enrollment_audit;