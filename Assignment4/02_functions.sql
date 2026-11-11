
-- ===========================================
-- ASSIGNMENT 4: AUCA REGISTRAR MODULE
-- PHASE 1: HELPER FUNCTIONS
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================


-- ===========================================
-- FUNCTION 1: FN_LETTER_GRADE
-- PURPOSE: CONVERT A NUMERIC SCORE INTO A LETTER GRADE
-- PARAMETER:
-- P_SCORE IN NUMBER
-- RETURN: VARCHAR2 (A, B, C, D, F) OR NULL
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

-- ===========================================
-- FUNCTION 2: FN_STUDENT_NAME
-- PURPOSE: RETURN A STUDENT'S FULL NAME
-- PARAMETER:
-- P_STUDENT_ID IN STUDENTS.STUDENT_ID%TYPE
-- RETURN: VARCHAR2 (FIRST AND LAST NAME)
--         'Unknown student' IF THE ID DOES NOT EXIST
-- RULE: NONE
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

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

-- ===========================================
-- FUNCTION 3: FN_SEATS_LEFT
-- PURPOSE: CALCULATE THE NUMBER OF AVAILABLE SEATS
-- PARAMETER:
-- P_COURSE_ID IN COURSES.COURSE_ID%TYPE
-- RETURN: NUMBER (REMAINING SEATS)
--         NULL IF THE COURSE DOES NOT EXIST
-- RULE: R3
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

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

-- ===========================================
-- FUNCTION 4: FN_STUDENT_AVERAGE
-- PURPOSE: CALCULATE THE AVERAGE OF GRADED SCORES
-- PARAMETER:
-- P_STUDENT_ID IN STUDENTS.STUDENT_ID%TYPE
-- RETURN: NUMBER (AVERAGE ROUNDED TO 2 DECIMAL PLACES)
--         NULL IF NO GRADED COURSES EXIST
-- RULE: R7
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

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

-- ===========================================
-- FUNCTION 5: FN_CAN_ENROLL
-- PURPOSE: CHECK WHETHER A STUDENT CAN ENROLL
-- PARAMETERS:
-- P_STUDENT_ID IN STUDENTS.STUDENT_ID%TYPE
-- P_COURSE_ID IN COURSES.COURSE_ID%TYPE
-- RETURN: VARCHAR2 ('OK' OR FIRST FAILURE REASON)
-- RULES: R1, R2, R3, R4
-- VALIDATION ORDER:
-- 1. STUDENT NOT FOUND
-- 2. STUDENT NOT ACTIVE
-- 3. COURSE NOT FOUND
-- 4. ALREADY ENROLLED
-- 5. COURSE FULL
-- 6. GPA TOO LOW
-- AUTHOR: ISARO RUBAGUMYA ROXANE
-- STUDENT ID: 28762
-- ===========================================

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
    -- 1. CHECK WHETHER THE STUDENT EXISTS
    begin
        select status, gpa
        into v_status, v_gpa
        from students
        where student_id = p_student_id;

    exception
        when no_data_found then
            return 'STUDENT NOT FOUND';
    end;

    -- 2. CHECK WHETHER THE STUDENT IS ACTIVE
    if v_status <> 'Active' then
        return 'STUDENT NOT ACTIVE';
    end if;

    -- 3. CHECK WHETHER THE COURSE EXISTS
    begin
        select course_code
        into v_course_code
        from courses
        where course_id = p_course_id;

    exception
        when no_data_found then
            return 'COURSE NOT FOUND';
    end;

    -- 4. CHECK FOR DUPLICATE ENROLLMENT
    select count(*)
    into v_enrollment_count
    from enrollments
    where student_id = p_student_id
      and course_id = p_course_id;

    if v_enrollment_count > 0 then
        return 'ALREADY ENROLLED';
    end if;

    -- 5. CHECK AVAILABLE SEATS
    if fn_seats_left(p_course_id) <= 0 then
        return 'COURSE FULL';
    end if;

    -- 6. CHECK GPA FOR 500-LEVEL COURSES
    -- THE FIRST DIGIT IN THE COURSE CODE MUST BE 5
    if regexp_substr(v_course_code, '[0-9]') = '5'
       and nvl(v_gpa, 0) < 3.0 then
        return 'GPA TOO LOW';
    end if;

    -- ALL VALIDATION CHECKS PASSED
    return 'OK';

end fn_can_enroll;
/

-- ===========================================
-- PHASE 1: FUNCTION TESTING
-- ===========================================


-- ===========================================
-- TEST 1: FN_LETTER_GRADE
-- TEST ACTUAL SCORES FROM ENROLLMENTS
-- ===========================================

select distinct
    score,
    fn_letter_grade(score) as letter_grade
from enrollments
where score is not null
order by score;


-- TEST NULL SCORE
select fn_letter_grade(null) as letter_grade
from dual;


-- ===========================================
-- TEST 2: FN_STUDENT_NAME
-- ===========================================

-- EXISTING STUDENT
select
    student_id,
    fn_student_name(student_id) as student_name
from students
where student_id = 1001;

-- NON-EXISTING STUDENT
select fn_student_name(9999) as student_name
from dual;


-- ===========================================
-- TEST 3: FN_SEATS_LEFT
-- ===========================================

-- EXISTING COURSES
select
    course_id,
    course_code,
    course_name,
    max_students,
    fn_seats_left(course_id) as seats_left
from courses
order by course_id;

-- NON-EXISTING COURSE
select fn_seats_left(9999) as seats_left
from dual;


-- ===========================================
-- TEST 4: FN_STUDENT_AVERAGE
-- ===========================================

-- STUDENTS WITH GRADED COURSES
select
    student_id,
    fn_student_name(student_id) as student_name,
    fn_student_average(student_id) as average_score
from students
where student_id in (1001, 1010, 1050)
order by student_id;

-- STUDENT WITH NO MATCHING GRADED ENROLLMENTS
select fn_student_average(9999) as average_score
from dual;


-- ===========================================
-- TEST 5: FN_CAN_ENROLL
-- ===========================================

-- TEST 1: STUDENT NOT FOUND
select fn_can_enroll(9999, 101) as result
from dual;

-- TEST 2: ALREADY ENROLLED
select fn_can_enroll(1001, 101) as result
from dual;

-- TEST 3: SUCCESSFUL ENROLLMENT CHECK
select fn_can_enroll(1010, 103) as result
from dual;

-- TEST 4: COURSE NOT FOUND
select fn_can_enroll(1030, 999) as result
from dual;

-- TEST 5: ANOTHER EXISTING ENROLLMENT
select fn_can_enroll(1049, 104) as result
from dual;

-- TEST 6: ANOTHER STUDENT-COURSE CHECK
select fn_can_enroll(1016, 110) as result
from dual;

-- TEST 7: ANOTHER STUDENT-COURSE CHECK
select fn_can_enroll(1020, 115) as result
from dual;


-- VERIFY THE COURSE CODES FOR THE GPA RULE
select
    course_id,
    course_code,
    regexp_substr(course_code, '[0-9]') as first_numeric_digit
from courses
order by course_id;


-- ===========================================
-- PHASE 1: COMBINED FUNCTION TEST
-- PURPOSE: CALL ALL FIVE FUNCTIONS IN ONE SELECT
-- USING REAL ENROLLMENT, STUDENT AND COURSE ROWS
-- ===========================================

select
    e.student_id,
    e.course_id,
    e.score,
    fn_letter_grade(e.score) as letter_grade,
    fn_student_name(e.student_id) as student_name,
    fn_seats_left(e.course_id) as seats_left,
    fn_student_average(e.student_id) as student_average,
    fn_can_enroll(e.student_id, e.course_id) as enrollment_check
from enrollments e
where e.score is not null
order by e.student_id, e.course_id
fetch first 10 rows only;


-- ===========================================
-- END OF PHASE 1
-- ===========================================
