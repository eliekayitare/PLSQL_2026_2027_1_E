set serveroutput on;

-- =========================================================================
-- PHASE 3: BATCH PROCESSING AND REPORTS (`04_batch_and_reports.sql`)
-- =========================================================================

-- =========================================================================
-- 1. PROCEDURE: pr_recalculate_all_gpas
-- Purpose : Batch refreshes GPAs for all students using an explicit cursor
--           and counts how many students were updated vs skipped
-- Params  : None
-- Rules   : R7, R8, R9
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace procedure pr_recalculate_all_gpas is
    cursor c_students is
        select student_id, first_name, last_name, gpa
        from students
        order by student_id;

    v_new_gpa       students.gpa%type;
    v_updated_count number := 0;
    v_skipped_count number := 0;
begin
    dbms_output.put_line('=========================================================================');
    dbms_output.put_line('BATCH GPA RECALCULATION STARTED');
    dbms_output.put_line('=========================================================================');

    for r_stu in c_students loop
        v_new_gpa := fn_calculate_gpa(r_stu.student_id);

        if nvl(r_stu.gpa, -1) != nvl(v_new_gpa, -1) then
            pr_refresh_gpa(r_stu.student_id);
            v_updated_count := v_updated_count + 1;
        else
            v_skipped_count := v_skipped_count + 1;
        end if;
    end loop;

    dbms_output.put_line('-------------------------------------------------------------------------');
    dbms_output.put_line('Batch Summary: ' || v_updated_count || ' student(s) updated, ' || v_skipped_count || ' student(s) unchanged.');
    dbms_output.put_line('=========================================================================');

exception
    when others then
        raise_application_error(-20012, 'Unexpected error during batch GPA recalculation: ' || sqlerrm);
end pr_recalculate_all_gpas;
/


-- =========================================================================
-- 2. PROCEDURE: pr_student_transcript
-- Purpose : Prints a formatted academic transcript for a given student
--           including courses, scores, letter grades, and calculated GPA
-- Params  : p_student_id IN NUMBER
-- Rules   : R6, R7, R9
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace procedure pr_student_transcript (
    p_student_id in number
) is
    v_first_name students.first_name%type;
    v_last_name  students.last_name%type;
    v_status     students.status%type;
    v_stored_gpa students.gpa%type;
    v_calc_gpa   number;
    v_course_cnt number := 0;

    cursor c_transcript is
        select 
            c.course_code,
            c.course_name,
            e.status as enrollment_status,
            e.score,
            fn_letter_grade(e.score) as letter_grade
        from enrollments e
        join courses c on e.course_id = c.course_id
        where e.student_id = p_student_id
        order by c.course_code;
begin
    --verify student exists
    select first_name, last_name, status, gpa
    into v_first_name, v_last_name, v_status, v_stored_gpa
    from students
    where student_id = p_student_id;

    v_calc_gpa := fn_calculate_gpa(p_student_id);

    dbms_output.put_line('=========================================================================');
    dbms_output.put_line('OFFICIAL ACADEMIC TRANSCRIPT');
    dbms_output.put_line('Student : ' || v_first_name || ' ' || v_last_name || ' (ID: ' || p_student_id || ')');
    dbms_output.put_line('Status  : ' || v_status);
    dbms_output.put_line('Stored GPA: ' || nvl(to_char(v_stored_gpa, '0.00'), 'N/A') || 
                         ' | Calculated GPA: ' || nvl(to_char(v_calc_gpa, '0.00'), 'N/A'));
    dbms_output.put_line('-------------------------------------------------------------------------');
    dbms_output.put_line(rpad('CODE', 10) || rpad('COURSE NAME', 32) || rpad('STATUS', 12) || rpad('SCORE', 8) || 'GRADE');
    dbms_output.put_line('-------------------------------------------------------------------------');

    for r_row in c_transcript loop
        v_course_cnt := v_course_cnt + 1;
        dbms_output.put_line(
            rpad(r_row.course_code, 10) ||
            rpad(substr(r_row.course_name, 1, 30), 32) ||
            rpad(r_row.enrollment_status, 12) ||
            rpad(nvl(to_char(r_row.score, '990.0'), '  N/A'), 8) ||
            nvl(r_row.letter_grade, '-')
        );
    end loop;

    if v_course_cnt = 0 then
        dbms_output.put_line('No enrollment records found for this student.');
    end if;

    dbms_output.put_line('=========================================================================');

exception
    when no_data_found then
        raise_application_error(-20013, 'Error: Student ID ' || p_student_id || ' does not exist.');
    when others then
        raise_application_error(-20014, 'Unexpected error generating transcript: ' || sqlerrm);
end pr_student_transcript;
/


-- =========================================================================
-- 3. PROCEDURE: pr_course_roster_report
-- Purpose : Displays enrollment capacity and active roster for all courses
-- Params  : None
-- Rules   : R3, R9
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================
create or replace procedure pr_course_roster_report is
    cursor c_courses is
        select course_id, course_code, course_name, max_students
        from courses
        order by course_code;

    v_seats_left number;
    v_enrolled   number;
begin
    dbms_output.put_line('=========================================================================');
    dbms_output.put_line('COURSE CAPACITY & ENROLLMENT SUMMARY REPORT');
    dbms_output.put_line('-------------------------------------------------------------------------');
    dbms_output.put_line(rpad('CODE', 10) || rpad('COURSE NAME', 32) || rpad('MAX', 6) || rpad('ACTIVE', 8) || 'SEATS LEFT');
    dbms_output.put_line('-------------------------------------------------------------------------');

    for r_crs in c_courses loop
        v_seats_left := fn_seats_left(r_crs.course_id);
        v_enrolled   := r_crs.max_students - v_seats_left;

        dbms_output.put_line(
            rpad(r_crs.course_code, 10) ||
            rpad(substr(r_crs.course_name, 1, 30), 32) ||
            rpad(to_char(r_crs.max_students), 6) ||
            rpad(to_char(v_enrolled), 8) ||
            to_char(v_seats_left)
        );
    end loop;

    dbms_output.put_line('==========================================================================');

exception
    when others then
        raise_application_error(-20015, 'Unexpected error generating course roster report: ' || sqlerrm);
end pr_course_roster_report;
/