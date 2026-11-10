-- ===========================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 1: FUNCTIONS
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================


-- ===========================================
-- FUNCTION 1: FN_LETTER_GRADE
-- PURPOSE: CONVERT A NUMERIC SCORE INTO A LETTER GRADE
-- PARAMETER: P_SCORE - NUMERIC STUDENT SCORE
-- RETURN: LETTER GRADE (A, B, C, D, F) OR NULL
-- RULE: R6
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

create or replace function fn_letter_grade(
    p_score in number
)
return varchar2
is
begin
    if p_score is null then
        return null;
    elsif p_score >= 90 then
        return 'A';
    elsif p_score >= 80 then
        return 'B';
    elsif p_score >= 70 then
        return 'C';
    elsif p_score >= 60 then
        return 'D';
    else
        return 'F';
    end if;
end fn_letter_grade;
/
-- FUNCTION 2: FN_STUDENT_NAME
-- PURPOSE: RETURN A STUDENT'S FULL NAME
-- PARAMETER: P_STUDENT_ID - STUDENT ID
-- RETURN: FIRST NAME AND LAST NAME
--         OR 'Unknown student' IF NOT FOUND

create or replace function fn_student_name(
    p_student_id in students.student_id%type
)
return varchar2
is
    v_student_name varchar2(200);
begin
    select first_name || ' ' || last_name
    into v_student_name
    from students
    where student_id = p_student_id;

    return v_student_name;

exception
    when no_data_found then
        return 'Unknown student';
end fn_student_name;
/
-- test an existing student
select fn_student_name(1001) as student_name
from dual;

-- test a student who does not exist
select fn_student_name(9999) as student_name
from dual;


-- ===========================================
-- FUNCTION 3: FN_SEATS_LEFT
-- PURPOSE: CALCULATE THE NUMBER OF AVAILABLE SEATS
-- PARAMETER: P_COURSE_ID - COURSE ID
-- RETURN: REMAINING SEATS OR NULL IF COURSE NOT FOUND
-- RULE: R3

create or replace function fn_seats_left(
    p_course_id in courses.course_id%type
)
return number
is
    v_seats_left number;
begin
    select c.max_students - count(e.enrollment_id)
    into v_seats_left
    from courses c
    left join enrollments e
        on c.course_id = e.course_id
        and e.status = 'Active'
    where c.course_id = p_course_id
    group by c.max_students;

    return v_seats_left;

exception
    when no_data_found then
        return null;
end fn_seats_left;
/
-- test an existing course
select
    course_id,
    course_code,
    course_name,
    max_students,
    fn_seats_left(course_id) as seats_left
from courses
where course_id = 101;

-- test a course that does not exist
select fn_seats_left(9999) as seats_left
from dual;

-- FUNCTION 4: FN_STUDENT_AVERAGE
-- PURPOSE: CALCULATE THE AVERAGE OF A STUDENT'S GRADED SCORES
-- PARAMETER: P_STUDENT_ID - STUDENT ID
-- RETURN: AVERAGE SCORE ROUNDED TO 2 DECIMAL PLACES
--         OR NULL IF NO GRADED COURSES

create or replace function fn_student_average(
    p_student_id in students.student_id%type
)
return number
is
    v_average number;
begin
    select round(avg(score), 2)
    into v_average
    from enrollments
    where student_id = p_student_id
      and score is not null;

    return v_average;
end fn_student_average;
/
-- testing null
select fn_student_average(9999) as average_score
from dual;


-- FUNCTION 5: FN_CAN_ENROLL
-- PURPOSE: CHECK WHETHER A STUDENT CAN ENROLL IN A COURSE
-- PARAMETERS:
-- P_STUDENT_ID IN STUDENTS.STUDENT_ID%TYPE
-- P_COURSE_ID IN COURSES.COURSE_ID%TYPE
-- RETURN: VARCHAR2 ('OK' OR FIRST FAILURE REASON)


create or replace function fn_can_enroll(
    p_student_id in students.student_id%type,
    p_course_id in courses.course_id%type
)
return varchar2
is
    v_status students.status%type;
    v_gpa students.gpa%type;
    v_course_code courses.course_code%type;
    v_enrollment_count number;
begin
    -- 1. check whether student exists
    begin
        select status, gpa
        into v_status, v_gpa
        from students
        where student_id = p_student_id;

    exception
        when no_data_found then
            return 'STUDENT NOT FOUND';
    end;

    -- 2. check whether student is active
    if v_status <> 'Active' then
        return 'STUDENT NOT ACTIVE';
    end if;

    -- 3. check whether course exists
    begin
        select course_code
        into v_course_code
        from courses
        where course_id = p_course_id;

    exception
        when no_data_found then
            return 'COURSE NOT FOUND';
    end;

    -- 4. check for duplicate enrollment
    select count(*)
    into v_enrollment_count
    from enrollments
    where student_id = p_student_id
      and course_id = p_course_id;

    if v_enrollment_count > 0 then
        return 'ALREADY ENROLLED';
    end if;

    -- 5. check available seats
    if fn_seats_left(p_course_id) <= 0 then
        return 'COURSE FULL';
    end if;

    -- 6. check GPA for 500-level courses
    -- R4: the first digit in the numeric part of the course code must be 5
    if regexp_substr(v_course_code, '[0-9]') = '5'
       and nvl(v_gpa, 0) < 3.0 then
        return 'GPA TOO LOW';
    end if;

    -- all validation checks passed
    return 'OK';

end fn_can_enroll;
/
-- Testing
--===============
-- TEST 1: STUDENT NOT FOUND
select fn_can_enroll(9999, 101) as result
from dual;

-- EXPECTED: STUDENT NOT FOUND


-- TEST 2: ALREADY ENROLLED
select fn_can_enroll(1001, 101) as result
from dual;

-- EXPECTED: ALREADY ENROLLED


-- TEST 3: SUCCESSFUL ENROLLMENT CHECK
select fn_can_enroll(1010, 103) as result
from dual;

-- EXPECTED: OK


-- TEST 4: COURSE NOT FOUND
select fn_can_enroll(1030, 999) as result
from dual;

-- EXPECTED: COURSE NOT FOUND


-- TEST 5: ADDITIONAL VALIDATION RESULTS
select fn_can_enroll(1049, 104) as result
from dual;

-- ACTUAL: ALREADY ENROLLED


select fn_can_enroll(1016, 110) as result
from dual;

-- ACTUAL: OK


select fn_can_enroll(1020, 115) as result
from dual;

-- ACTUAL: OK


-- TEST 6: VERIFY 500-LEVEL COURSE RULE
select
    course_id,
    course_code,
    regexp_substr(course_code, '[0-9]') as first_numeric_digit
from courses
order by course_id;

-- NOTE:
-- THE CURRENT DATABASE HAS NO 500-LEVEL COURSES.
-- THEREFORE, GPA TOO LOW CANNOT BE TESTED USING
-- THE CURRENT COURSE DATA.

