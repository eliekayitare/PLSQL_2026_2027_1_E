-- =====================================================================
-- INSY 8311 - Assignment 6 - Phase 2
-- Script  : 03_validation_triggers.sql
-- Purpose : the four BEFORE row-level validation triggers
--           (R1, R2, R3, R5, R6, R9, R11)
-- Run as  : lecturer user in XEPDB1, after 02_trg_support_pkg.sql
-- Schema  : students (student_id, first_name, last_name, email, status, gpa, ...)
--           courses  (course_id, course_code, max_students, ...)
--           enrollments (enrollment_id, student_id, course_id,
--                        enrollment_date, status, grade, score)
-- Author  : SINGIZWA Benitha | ID: 27908
-- =====================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : SINGIZWA Benitha | ID: 27908
-- Purpose : cleans first name, last name and e-mail (TRIM, INITCAP,
--           LOWER), gives a missing status the value 'Active' and rejects
--           an invalid e-mail or status with -20101.
-- Note    : on UPDATE each check only looks at the columns that the
--           statement really sets (UPDATING predicate). A GPA update by
--           registrar_pkg.recalculate_gpa therefore never fails because of
--           an old e-mail or name stored before the trigger existed.
--           A NULL e-mail is left as it is (there is nothing to validate).
-- ===========================================
CREATE OR REPLACE TRIGGER trg_students_validate
BEFORE INSERT OR UPDATE ON students
FOR EACH ROW
DECLARE
  v_at PLS_INTEGER;
BEGIN
  -- names: trimmed, proper case
  IF INSERTING OR UPDATING('FIRST_NAME') THEN
    :NEW.first_name := INITCAP(TRIM(:NEW.first_name));
  END IF;

  IF INSERTING OR UPDATING('LAST_NAME') THEN
    :NEW.last_name := INITCAP(TRIM(:NEW.last_name));
  END IF;

  -- e-mail: lower case, must contain '@' and then a '.' (with a character
  -- between them and not at the end), and no blank
  IF INSERTING OR UPDATING('EMAIL') THEN
    :NEW.email := LOWER(TRIM(:NEW.email));

    IF :NEW.email IS NOT NULL THEN
      v_at := INSTR(:NEW.email, '@');
      IF v_at < 2                                      -- no '@', or nothing before it
         OR INSTR(:NEW.email, '@', 1, 2) > 0           -- more than one '@'
         OR INSTR(:NEW.email, '.', v_at + 2) = 0       -- no '.' after the '@'
         OR SUBSTR(:NEW.email, -1) = '.'               -- ends with '.'
         OR INSTR(:NEW.email, ' ') > 0 THEN            -- contains a blank
        trg_support_pkg.raise_error(
          trg_support_pkg.c_err_invalid_student,
          'e-mail "' || :NEW.email || '" must contain @ and a . after it');
      END IF;
    END IF;
  END IF;

  -- status: 'Active' when none is given, otherwise one of the four values
  IF INSERTING OR UPDATING('STATUS') THEN
    :NEW.status := NVL(INITCAP(TRIM(:NEW.status)), reg_constants_pkg.c_student_active);

    IF :NEW.status NOT IN ('Active', 'Inactive', 'Suspended', 'Graduated') THEN
      trg_support_pkg.raise_error(
        trg_support_pkg.c_err_invalid_student,
        'status "' || :NEW.status
        || '" must be Active, Inactive, Suspended or Graduated');
    END IF;
  END IF;
END trg_students_validate;
/

SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : SINGIZWA Benitha | ID: 27908
-- Purpose : fills a missing enrollment_date and status (R2), then looks up
--           the student and the course and rejects the insert when the
--           student is not Active (-20102) or when a 500-level course is
--           taken by a student with a GPA below the minimum (-20109).
-- Note    : it reads STUDENTS and COURSES only, never ENROLLMENTS (a row
--           trigger that reads its own table raises ORA-04091). The foreign
--           keys already reject unknown students and courses, so a missing
--           row is simply left to them. The capacity rule R4 is NOT here:
--           it needs the other rows of ENROLLMENTS, see
--           trg_enrollments_capacity (statement level).
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_before_insert
BEFORE INSERT ON enrollments
FOR EACH ROW
DECLARE
  v_status students.status%TYPE;
  v_gpa    students.gpa%TYPE;
  v_code   courses.course_code%TYPE;
BEGIN
  -- R2: defaults
  :NEW.enrollment_date := NVL(:NEW.enrollment_date, TRUNC(SYSDATE));
  :NEW.status          := NVL(:NEW.status, reg_constants_pkg.c_enrollment_active);

  -- student: status and GPA
  BEGIN
    SELECT status, gpa
    INTO   v_status, v_gpa
    FROM   students
    WHERE  student_id = :NEW.student_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN;                 -- unknown student: the foreign key reports it
  END;

  -- R3: only Active students
  IF NVL(v_status, ' ') <> reg_constants_pkg.c_student_active THEN
    trg_support_pkg.raise_error(
      trg_support_pkg.c_err_student_not_active,
      'student ' || :NEW.student_id || ' (' || reg_util_pkg.student_name(:NEW.student_id)
      || ') has status ' || NVL(v_status, 'NULL'));
  END IF;

  -- course code
  BEGIN
    SELECT course_code
    INTO   v_code
    FROM   courses
    WHERE  course_id = :NEW.course_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN;                 -- unknown course: the foreign key reports it
  END;

  -- R11: first digit of the course number is 5 (CS501, ENG512, ...);
  --      a NULL GPA counts as 0
  IF REGEXP_SUBSTR(v_code, '[0-9]') = reg_constants_pkg.c_advanced_level
     AND NVL(v_gpa, 0) < reg_constants_pkg.c_min_gpa_500 THEN
    trg_support_pkg.raise_error(
      trg_support_pkg.c_err_gpa_too_low,
      v_code || ' needs a GPA of at least ' || reg_constants_pkg.c_min_gpa_500
      || ', student ' || :NEW.student_id || ' has ' || NVL(TO_CHAR(v_gpa), 'no GPA'));
  END IF;
END trg_enrollments_before_insert;
/

SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : SINGIZWA Benitha | ID: 27908
-- Purpose : the score must be between 0 and 100 (-20104) and is rounded to
--           the nearest 0.5; the grade is always derived from the score and
--           is NULL for a NULL score; a statement that changes the grade
--           without changing the score is rejected (-20105).
-- Note    : FOLLOWS trg_enrollments_before_insert gives a fixed firing
--           order for the two BEFORE row triggers on an INSERT. An UPDATE
--           that sets score = score still fires the trigger, which is how
--           old wrong grades are repaired (Go-Live test G1).
-- ===========================================
CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
  -- R6: the grade can only change together with the score
  IF UPDATING('GRADE') AND NOT UPDATING('SCORE') THEN
    trg_support_pkg.raise_error(
      trg_support_pkg.c_err_grade_change,
      'enrollment ' || :OLD.enrollment_id || ': grade ' || NVL(:OLD.grade, 'NULL')
      || ' -> ' || NVL(:NEW.grade, 'NULL') || ' was refused');
  END IF;

  IF :NEW.score IS NOT NULL THEN
    -- R5: range, then rounding
    IF :NEW.score < reg_constants_pkg.c_min_score
       OR :NEW.score > reg_constants_pkg.c_max_score THEN
      trg_support_pkg.raise_error(
        trg_support_pkg.c_err_invalid_score,
        'score ' || :NEW.score || ' is not between ' || reg_constants_pkg.c_min_score
        || ' and ' || reg_constants_pkg.c_max_score);
    END IF;

    :NEW.score := reg_util_pkg.round_score(:NEW.score);
  END IF;

  -- R5/R6: the grade is always derived (NULL when the score is NULL)
  :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
END trg_enrollments_score;
/

SHOW ERRORS

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : SINGIZWA Benitha | ID: 27908
-- Purpose : DELETING: a course that has any enrollment cannot be deleted
--           (-20106, a clear message instead of ORA-02292).
--           UPDATING: max_students cannot be set below the current number
--           of Active enrollments (-20107).
-- Note    : it reads ENROLLMENTS, not COURSES, so there is no mutating
--           table problem.
-- ===========================================
CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count PLS_INTEGER;
BEGIN
  IF DELETING THEN
    SELECT COUNT(*)
    INTO   v_count
    FROM   enrollments
    WHERE  course_id = :OLD.course_id;

    IF v_count > 0 THEN
      trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_in_use,
        :OLD.course_code || ' still has ' || v_count || ' enrollment(s)');
    END IF;

  ELSIF UPDATING AND :NEW.max_students IS NOT NULL THEN
    SELECT COUNT(*)
    INTO   v_count
    FROM   enrollments
    WHERE  course_id = :OLD.course_id
    AND    status    = reg_constants_pkg.c_enrollment_active;

    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(
        trg_support_pkg.c_err_capacity_too_low,
        :OLD.course_code || ' has ' || v_count || ' Active enrollments, max_students '
        || :NEW.max_students || ' is too low');
    END IF;
  END IF;
END trg_courses_protect;
/

SHOW ERRORS

SELECT trigger_name, table_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  trigger_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                        'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
ORDER  BY trigger_name;

SELECT object_name, object_type, status
FROM   user_objects
WHERE  object_name IN ('TRG_STUDENTS_VALIDATE', 'TRG_ENROLLMENTS_BEFORE_INSERT',
                       'TRG_ENROLLMENTS_SCORE', 'TRG_COURSES_PROTECT')
ORDER  BY object_name;

-- ---------------------------------------------------------------------
-- Tests of Phase 2 (each in its own inner block; everything is rolled
-- back at the end, nothing is committed)
-- ---------------------------------------------------------------------

-- 2.1 trg_students_validate
DECLARE
  v_id    students.student_id%TYPE;
  v_first students.first_name%TYPE;
  v_last  students.last_name%TYPE;
  v_mail  students.email%TYPE;
  v_stat  students.status%TYPE;
BEGIN
  SELECT NVL(MAX(student_id), 0) + 1 INTO v_id FROM students;

  -- messy data, no status: expect Jane / Doe / jane.doe@email.com / Active
  INSERT INTO students (student_id, first_name, last_name, email)
  VALUES (v_id, ' jane ', ' DOE', 'Jane.Doe@Email.com');

  SELECT first_name, last_name, email, status
  INTO   v_first, v_last, v_mail, v_stat
  FROM   students
  WHERE  student_id = v_id;
  DBMS_OUTPUT.PUT_LINE('2.1a stored as: ' || v_first || ' / ' || v_last || ' / '
                       || v_mail || ' / ' || v_stat);

  -- invalid e-mail
  BEGIN
    INSERT INTO students (student_id, first_name, last_name, email)
    VALUES (v_id + 1, 'Bad', 'Mail', 'jane.doe-at-email');
    DBMS_OUTPUT.PUT_LINE('2.1b FAIL: no error');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('2.1b ' || SQLCODE || ' ' || SQLERRM);
  END;

  -- invalid status
  BEGIN
    UPDATE students SET status = 'Expelled' WHERE student_id = v_id;
    DBMS_OUTPUT.PUT_LINE('2.1c FAIL: no error');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('2.1c ' || SQLCODE || ' ' || SQLERRM);
  END;
  ROLLBACK;
END;
/

-- 2.2 trg_enrollments_before_insert
DECLARE
  v_id    enrollments.enrollment_id%TYPE;
  v_date  enrollments.enrollment_date%TYPE;
  v_stat  enrollments.status%TYPE;
BEGIN
  -- R2: defaults (student 1010, course 103, no date, no status)
  INSERT INTO enrollments (enrollment_id, student_id, course_id)
  VALUES (enrollment_seq.NEXTVAL, 1010, 103)
  RETURNING enrollment_id, enrollment_date, status INTO v_id, v_date, v_stat;
  DBMS_OUTPUT.PUT_LINE('2.2a enrollment ' || v_id || ' date '
                       || TO_CHAR(v_date, 'YYYY-MM-DD') || ' status ' || v_stat);

  -- R11: GPA too low for the 500-level course 110
  BEGIN
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1016, 110);
    DBMS_OUTPUT.PUT_LINE('2.2b FAIL: no error');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('2.2b ' || SQLCODE || ' ' || SQLERRM);
  END;

  -- R3: student that is not Active
  BEGIN
    UPDATE students SET status = 'Suspended' WHERE student_id = 1049;
    INSERT INTO enrollments (enrollment_id, student_id, course_id)
    VALUES (enrollment_seq.NEXTVAL, 1049, 105);
    DBMS_OUTPUT.PUT_LINE('2.2c FAIL: no error');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('2.2c ' || SQLCODE || ' ' || SQLERRM);
  END;
  ROLLBACK;
END;
/

-- 2.3 trg_enrollments_score
DECLARE
  v_score enrollments.score%TYPE;
  v_grade enrollments.grade%TYPE;
BEGIN
  -- rounding and derived grade
  UPDATE enrollments SET score = 87.3 WHERE enrollment_id = 5;
  SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('2.3a score 87.3 stored as ' || v_score || ', grade ' || v_grade);

  -- score out of range
  BEGIN
    UPDATE enrollments SET score = 105 WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('2.3b FAIL: no error');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('2.3b ' || SQLCODE || ' ' || SQLERRM);
  END;

  -- grade changed on its own
  BEGIN
    UPDATE enrollments SET grade = 'A' WHERE enrollment_id = 5;
    DBMS_OUTPUT.PUT_LINE('2.3c FAIL: no error');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('2.3c ' || SQLCODE || ' ' || SQLERRM);
  END;

  -- NULL score gives a NULL grade
  UPDATE enrollments SET score = NULL WHERE enrollment_id = 5;
  SELECT score, grade INTO v_score, v_grade FROM enrollments WHERE enrollment_id = 5;
  DBMS_OUTPUT.PUT_LINE('2.3d NULL score -> score ' || NVL(TO_CHAR(v_score), 'NULL')
                       || ', grade ' || NVL(v_grade, 'NULL'));
  ROLLBACK;
END;
/

-- 2.4 trg_courses_protect
DECLARE
  v_active PLS_INTEGER;
BEGIN
  -- delete a course that has enrollments
  BEGIN
    DELETE FROM courses WHERE course_id = 101;
    DBMS_OUTPUT.PUT_LINE('2.4a FAIL: no error');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('2.4a ' || SQLCODE || ' ' || SQLERRM);
  END;

  -- max_students below / equal to the Active enrollments of course 115
  SELECT COUNT(*) INTO v_active
  FROM   enrollments
  WHERE  course_id = 115 AND status = 'Active';
  DBMS_OUTPUT.PUT_LINE('2.4  course 115 has ' || v_active || ' Active enrollments');

  UPDATE courses SET max_students = v_active WHERE course_id = 115;
  DBMS_OUTPUT.PUT_LINE('2.4b max_students = ' || v_active || ' allowed (' || SQL%ROWCOUNT
                       || ' row updated)');

  BEGIN
    UPDATE courses SET max_students = v_active - 1 WHERE course_id = 115;
    DBMS_OUTPUT.PUT_LINE('2.4c FAIL: no error');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('2.4c ' || SQLCODE || ' ' || SQLERRM);
  END;
  ROLLBACK;
END;
/
