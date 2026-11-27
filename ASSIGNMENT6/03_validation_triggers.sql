-- ==========================================
-- trigger:trg_students_validate
-- table:students
-- timing: before | level: row
-- events:insert or update
-- rules:r1
-- Name:UMUTONIWASE Sonia
-- Id:20251IMA013
-- ==========================================
create or replace trigger trg_students_validate
before insert or update on students
for each row
declare
  v_at pls_integer; 
begin
  -- r1: names are stored trimmed and in proper case, the e-mail is stored in
  -- lower case. the new values are changed directly in :new.
  :new.first_name := initcap(trim(:new.first_name));
  :new.last_name  := initcap(trim(:new.last_name));
  :new.email      := lower(trim(:new.email));

  -- r1: a missing status becomes active
  if :new.status is null then
    :new.status := reg_constants_pkg.c_student_active;
  end if;

  -- r1: an e-mail must contain '@' and a '.' after it. a missing e-mail is
  -- not checked, so students without an e-mail can still be updated.
  if :new.email is not null then
    v_at := instr(:new.email, '@');
    if v_at = 0 or instr(:new.email, '.', v_at) = 0 then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                  'invalid e-mail ' || :new.email);
    end if;
  end if;

  -- r1: the status must be one of the four allowed values
  if :new.status not in (reg_constants_pkg.c_student_active,
                         'Inactive', 'Suspended', 'Graduated') then
    trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                                'invalid status ' || :new.status);
  end if;
end trg_students_validate;
/
show errors trigger trg_students_validate

-- ==========================================
-- trigger:trg_enrollments_before_insert
-- table:enrollments
-- timing:before | level: row
-- events:insert
-- rules:r2, r3, r11
-- Name:UMUTONIWASE Sonia
-- ==========================================
create or replace trigger trg_enrollments_before_insert
before insert on enrollments
for each row
declare
  v_status students.status%type;
  v_gpa    students.gpa%type;
  v_code   courses.course_code%type;
  v_found  boolean := true;
  v_level  number;
begin
  -- r2: today's date and the status active when they are not supplied
  if :new.enrollment_date is null then
    :new.enrollment_date := trunc(sysdate);
  end if;
  if :new.status is null then
    :new.status := reg_constants_pkg.c_enroll_active;
  end if;

  begin
    select status, gpa
    into   v_status, v_gpa
    from   students
    where  student_id = :new.student_id;
  exception
    when no_data_found then
      v_found := false;
  end;

  if v_found then
    -- r3: only active students may be enrolled
    if v_status is null or v_status <> reg_constants_pkg.c_student_active then
      trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                                  'student ' || :new.student_id
                                  || ' has the status ' || nvl(v_status, 'null'));
    end if;

    begin
      select course_code into v_code from courses where course_id = :new.course_id;
      v_level := floor(to_number(regexp_substr(v_code, '[0-9]+')) / 100) * 100;
      if v_level = reg_constants_pkg.c_advanced_level
         and nvl(v_gpa, 0) < reg_constants_pkg.c_gpa_min_500 then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                                    v_code || ' needs a gpa of at least '
                                    || reg_constants_pkg.c_gpa_min_500
                                    || ' but student ' || :new.student_id
                                    || ' has ' || nvl(to_char(v_gpa), 'no gpa'));
      end if;
    exception
      when no_data_found then
        null;
    end;
  end if;
end trg_enrollments_before_insert;
/
show errors trigger trg_enrollments_before_insert

-- ==========================================
-- trigger:trg_enrollments_score
-- table:enrollments
-- timing:before | level: row
-- events:insert or update of score, grade
-- rules:r5,r6
-- Name:UMUTONIWASE Sonia | Id:20251IMA013
-- ==========================================


CREATE OR REPLACE TRIGGER trg_enrollments_score
BEFORE INSERT OR UPDATE OF score, grade ON enrollments
FOR EACH ROW
FOLLOWS trg_enrollments_before_insert
BEGIN
  -- R6: A grade cannot be changed directly
  IF UPDATING('grade')
     AND NOT UPDATING('score')
     AND NVL(:NEW.grade, '-') <> NVL(:OLD.grade, '-') THEN

    trg_support_pkg.raise_error(
      trg_support_pkg.c_err_grade_change,
      'enrollment ' || :OLD.enrollment_id ||
      ': change the score, not the grade'
    );
  END IF;

  IF :NEW.score IS NOT NULL THEN
    -- R5: Check the allowed score range
    IF :NEW.score < reg_constants_pkg.c_score_min
       OR :NEW.score > reg_constants_pkg.c_score_max THEN

      trg_support_pkg.raise_error(
        trg_support_pkg.c_err_invalid_score,
        'score ' || :NEW.score || ' is not between ' ||
        reg_constants_pkg.c_score_min || ' and ' ||
        reg_constants_pkg.c_score_max
      );
    END IF;

    -- Round score to the nearest 0.5
    :NEW.score := reg_util_pkg.round_score(:NEW.score);
  END IF;

  -- R5: Calculate grade from score
  IF INSERTING OR UPDATING('score') OR UPDATING('grade') THEN
    :NEW.grade := reg_util_pkg.letter_grade(:NEW.score);
  END IF;
END trg_enrollments_score;
/

SHOW ERRORS TRIGGER trg_enrollments_score;

-- ==========================================
-- trigger:trg_courses_protect
-- table:courses
-- timing:before | level: row
-- events:delete or update of max_students
-- rules:r9
-- Author :UMUTONIWASE Sonia| Id:20251IMA013
-- ==========================================

CREATE OR REPLACE TRIGGER trg_courses_protect
BEFORE DELETE OR UPDATE OF max_students ON courses
FOR EACH ROW
DECLARE
  v_count PLS_INTEGER;
BEGIN
  IF DELETING THEN
    -- R9: Prevent deleting courses with enrollments
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE course_id = :OLD.course_id;

    IF v_count > 0 THEN
      trg_support_pkg.raise_error(
        trg_support_pkg.c_err_course_in_use,
        :OLD.course_code || ' still has ' ||
        v_count || ' enrollment(s)'
      );
    END IF;

  ELSIF UPDATING THEN
    -- R9: Capacity cannot be lower than active enrollments
    SELECT COUNT(*)
    INTO v_count
    FROM enrollments
    WHERE course_id = :OLD.course_id
      AND status = reg_constants_pkg.c_enrollment_active;

    IF :NEW.max_students < v_count THEN
      trg_support_pkg.raise_error(
        trg_support_pkg.c_err_capacity_too_low,
        :OLD.course_code || ' has ' ||
        v_count || ' active enrollment(s), new capacity is ' ||
        :NEW.max_students
      );
    END IF;
  END IF;
END trg_courses_protect;
/

SHOW ERRORS TRIGGER trg_courses_protect; 

SELECT object_name, status
FROM user_objects
WHERE object_type = 'TRIGGER'
AND object_name IN (
    'TRG_ENROLLMENTS_BEFORE_INSERT',
    'TRG_ENROLLMENTS_SCORE'
);

SHOW ERRORS TRIGGER trg_enrollments_before_insert;
SHOW ERRORS TRIGGER trg_enrollments_score;



---In this phase, I created four triggers to automatically validate data whenever students, enrollments, or courses are inserted, updated, or deleted.

The first trigger validates student information by formatting names and email addresses, assigning a default status, and checking that the email and status are valid.

The second trigger checks enrollment information. It assigns a default enrollment date and status, verifies that the student is active, and checks whether the student's GPA is sufficient for advanced courses.

The third trigger validates scores, prevents grades from being changed directly, rounds scores to the nearest 0.5, and automatically calculates the correct letter grade.

The fourth trigger protects courses from being deleted while they still have enrollments and prevents course capacity from being reduced below the number of active enrollments.