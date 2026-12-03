-- ===========================================
-- TRIGGER : trg_students_validate
-- Table   : STUDENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE
-- Rules   : R1
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace trigger trg_students_validate
before insert or update on students
for each row
declare
    v_at number;
begin
    -- the trigger is BEFORE, so :NEW can still be changed before the row is stored
    :new.first_name := initcap(trim(:new.first_name));
    :new.last_name  := initcap(trim(:new.last_name));
    :new.email      := lower(trim(:new.email));

    -- a missing status becomes 'Active'
    if :new.status is null then
        :new.status := reg_constants_pkg.c_student_active;
    end if;

    -- when an e-mail is given it must contain '@' and a '.' after it
    if :new.email is not null then
        v_at := instr(:new.email, '@');
        if v_at < 2 or instr(:new.email, '.', v_at + 2) = 0 then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
                'invalid e-mail ' || :new.email);
        end if;
    end if;

    -- the status must be one of the four allowed values
    if :new.status not in (reg_constants_pkg.c_student_active, 'Inactive', 'Suspended', 'Graduated') then
        trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_student,
            'invalid status ' || :new.status);
    end if;
end trg_students_validate;
/

-- ===========================================
-- TRIGGER : trg_enrollments_before_insert
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT
-- Rules   : R2, R3, R11
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace trigger trg_enrollments_before_insert
before insert on enrollments
for each row
declare
    v_status students.status%type;
    v_gpa    students.gpa%type;
    v_code   courses.course_code%type;
    v_found  boolean := true;
begin
    -- R2: defaults for missing values
    if :new.enrollment_date is null then
        :new.enrollment_date := trunc(sysdate);
    end if;
    if :new.status is null then
        :new.status := reg_constants_pkg.c_enrollment_active;
    end if;

    -- STUDENTS and COURSES are other tables, so reading them causes no mutating-table error
    begin
        select status, gpa
        into   v_status, v_gpa
        from   students
        where  student_id = :new.student_id;

        select course_code
        into   v_code
        from   courses
        where  course_id = :new.course_id;
    exception
        when no_data_found then
            -- unknown student or course: the foreign keys reject the row, so it is not checked here
            v_found := false;
    end;

    if v_found then
        -- R3: only Active students may be enrolled
        if v_status is null or v_status <> reg_constants_pkg.c_student_active then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_student_not_active,
                'student ' || :new.student_id || ' has status ' || nvl(v_status, 'NULL'));
        end if;

        -- R11: 500-level courses need a GPA of at least the minimum
        if regexp_substr(v_code, '[0-9]') = reg_constants_pkg.c_advanced_level_digit
           and v_gpa < reg_constants_pkg.c_min_gpa_level5 then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_gpa_too_low,
                'GPA ' || to_char(v_gpa, 'FM0.00') || ' is below '
                || to_char(reg_constants_pkg.c_min_gpa_level5, 'FM0.0') || ' for ' || v_code);
        end if;
    end if;
end trg_enrollments_before_insert;
/

-- ===========================================
-- TRIGGER : trg_enrollments_score
-- Table   : ENROLLMENTS
-- Timing  : BEFORE | Level: ROW
-- Events  : INSERT OR UPDATE OF score, grade
-- Rules   : R5, R6
-- Author  : Hirwa Imanzi Kelly  | ID: 29567
-- ===========================================
create or replace trigger trg_enrollments_score
before insert or update of score, grade on enrollments
for each row
declare
    v_grade_changed boolean;
begin
    -- R6: a grade can never be changed on its own
    -- (a statement that sets the grade to the value it already has changes nothing, so it is allowed)
    if updating('GRADE') and not updating('SCORE') then
        v_grade_changed := nvl(:new.grade, '~') <> nvl(:old.grade, '~');
        if v_grade_changed then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_grade_change,
                'enrollment ' || :old.enrollment_id || ': change the score, the grade follows from it');
        end if;
    end if;

    -- R5: validate, round and derive the grade whenever a row is inserted or its score is updated
    if inserting or updating('SCORE') then
        if :new.score is not null
           and (:new.score < reg_constants_pkg.c_min_score or :new.score > reg_constants_pkg.c_max_score) then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_invalid_score,
                'score ' || :new.score || ' must be between ' || reg_constants_pkg.c_min_score
                || ' and ' || reg_constants_pkg.c_max_score);
        end if;

        :new.score := reg_util_pkg.round_score(:new.score);
        :new.grade := reg_util_pkg.letter_grade(:new.score);
    end if;
end trg_enrollments_score;
/

-- ===========================================
-- TRIGGER : trg_courses_protect
-- Table   : COURSES
-- Timing  : BEFORE | Level: ROW
-- Events  : DELETE OR UPDATE OF max_students
-- Rules   : R9
-- Author  : Hirwa Imanzi Kelly | ID: 29567
-- ===========================================
create or replace trigger trg_courses_protect
before delete or update of max_students on courses
for each row
declare
    v_count number;
begin
    if deleting then
        -- a clear message instead of the ORA-02292 foreign-key error
        select count(*)
        into   v_count
        from   enrollments
        where  course_id = :old.course_id;

        if v_count > 0 then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_course_in_use,
                :old.course_code || ' still has ' || v_count || ' enrollment(s)');
        end if;
    elsif updating('MAX_STUDENTS') then
        select count(*)
        into   v_count
        from   enrollments
        where  course_id = :old.course_id
        and    status    = reg_constants_pkg.c_enrollment_active;

        if :new.max_students < v_count then
            trg_support_pkg.raise_error(trg_support_pkg.c_err_capacity_too_low,
                :old.course_code || ': ' || :new.max_students || ' seats for ' || v_count || ' Active enrollments');
        end if;
    end if;
end trg_courses_protect;
/

set serveroutput on
declare
    v_text varchar2(200);

    procedure expect_error (p_test in varchar2, p_expected in pls_integer, p_sql in varchar2)
    is
    begin
        execute immediate p_sql;
        dbms_output.put_line(rpad(p_test, 36) || 'FAIL (no error was raised)');
    exception
        when others then
            dbms_output.put_line(rpad(p_test, 36) ||
                case when sqlcode = p_expected then 'PASS' else 'FAIL' end || ' (SQLCODE ' || sqlcode || ')');
    end expect_error;
begin
    -- R1: values are cleaned and a missing status becomes Active
    insert into students (student_id, first_name, last_name, email, status)
    values (student_seq.nextval, '  jane ', ' DOE', 'Jane.Doe@Email.com', null);
    select first_name || '/' || last_name || '/' || email || '/' || status
    into   v_text
    from   students
    where  email = 'jane.doe@email.com';
    dbms_output.put_line('R1 cleaned row: ' || v_text);

    expect_error('R1 e-mail without @', trg_support_pkg.c_err_invalid_student,
        q'[insert into students (student_id, first_name, last_name, email) values (student_seq.nextval, 'Jane', 'Doe', 'jane.doe-at-email')]');
    expect_error('R1 invalid status', trg_support_pkg.c_err_invalid_student,
        q'[update students set status = 'Expelled' where student_id = 1001]');

    -- R2: date and status are filled in when they are explicitly NULL
    insert into enrollments (enrollment_id, student_id, course_id, enrollment_date, status)
    values (enrollment_seq.nextval, 1010, 103, null, null);
    select to_char(enrollment_date, 'DD-MON-YYYY') || ' / ' || status
    into   v_text
    from   enrollments
    where  student_id = 1010 and course_id = 103;
    dbms_output.put_line('R2 date and status: ' || v_text);

    -- R11 and R3
    expect_error('R11 GPA too low (1016, CS501)', trg_support_pkg.c_err_gpa_too_low,
        q'[insert into enrollments (enrollment_id, student_id, course_id) values (enrollment_seq.nextval, 1016, 110)]');
    update students set status = 'Suspended' where student_id = 1049;
    expect_error('R3 student not active (1049)', trg_support_pkg.c_err_student_not_active,
        q'[insert into enrollments (enrollment_id, student_id, course_id) values (enrollment_seq.nextval, 1049, 105)]');

    -- R5 and R6
    update enrollments set score = 87.3 where student_id = 1010 and course_id = 103;
    select score || ' (' || grade || ')'
    into   v_text
    from   enrollments
    where  student_id = 1010 and course_id = 103;
    dbms_output.put_line('R5 stored score: ' || v_text);
    expect_error('R5 score 105', trg_support_pkg.c_err_invalid_score,
        q'[update enrollments set score = 105 where enrollment_id = 5]');
    expect_error('R6 grade on its own', trg_support_pkg.c_err_grade_change,
        q'[update enrollments set grade = 'A' where enrollment_id = 5]');

    -- R9
    expect_error('R9 delete course 101', trg_support_pkg.c_err_course_in_use,
        q'[delete from courses where course_id = 101]');
    update courses set max_students = 3 where course_id = 115;
    dbms_output.put_line('R9 max_students = 3 on course 115: allowed');
    expect_error('R9 max_students = 2', trg_support_pkg.c_err_capacity_too_low,
        q'[update courses set max_students = 2 where course_id = 115]');

    rollback;
end;
/

select count(*) as enrollments_now from enrollments;
select count(*) as students_now    from students;
select count(*) as mismatches_left
from   enrollments
where  score is not null
and    nvl(grade, '-') <> reg_util_pkg.letter_grade(score);

select trigger_name, table_name, trigger_type, triggering_event, status
from   user_triggers
order by trigger_name;