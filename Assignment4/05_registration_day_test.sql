set serveroutput on;
set define off;

-- =========================================================================
-- PHASE 4: REGISTRATION DAY SIMULATION & TEST SUITE (`05_registration_day_test.sql`)
-- Purpose : End-to-end verification of all functions, procedures, batch
--           jobs, reports, and business rules (R1 - R9)
-- Author  : ONDO ABESSOLO Diamant Anthony | ID: 26237
-- =========================================================================

declare
    v_active_stu_1   students.student_id%type;
    v_active_stu_2   students.student_id%type;
    v_inactive_stu   students.student_id%type;
    v_low_gpa_stu    students.student_id%type;
    v_high_gpa_stu   students.student_id%type;
    v_reg_course     courses.course_id%type;
    v_500_course     courses.course_id%type;
    v_full_course    courses.course_id%type;
    v_test_val       number;
    v_test_grade     varchar2(5);
    v_log_count      number;
begin
    dbms_output.put_line('=========================================================================');
    dbms_output.put_line('STARTING REGISTRATION DAY SIMULATION TEST SUITE');
    dbms_output.put_line('=========================================================================');

    -- Create savepoint so we can cleanly roll back test mutations at the end
    savepoint sp_registration_day_start;

    -- ---------------------------------------------------------------------
    -- PART 1: HELPER FUNCTIONS VERIFICATION (R3, R5, R6, R7)
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- PART 1: TESTING HELPER FUNCTIONS ---');

    -- Test fn_round_score for Rule R5
    v_test_val := fn_round_score(84.3);
    dbms_output.put_line('fn_round_score(84.3)  => ' || v_test_val || ' (Expected: 84.5)');
    v_test_val := fn_round_score(84.74);
    dbms_output.put_line('fn_round_score(84.74) => ' || v_test_val || ' (Expected: 84.5)');
    v_test_val := fn_round_score(null);
    dbms_output.put_line('fn_round_score(NULL)  => ' || nvl(to_char(v_test_val), 'NULL') || ' (Expected: NULL)');

    -- Test fn_letter_grade for Rule R6
    v_test_grade := fn_letter_grade(91.2);
    dbms_output.put_line('fn_letter_grade(91.2) => ' || v_test_grade || ' (Expected: A)');
    v_test_grade := fn_letter_grade(79.8);
    dbms_output.put_line('fn_letter_grade(79.8) => ' || v_test_grade || ' (Expected: B - rounds to 80.0)');
    v_test_grade := fn_letter_grade(54.0);
    dbms_output.put_line('fn_letter_grade(54.0) => ' || v_test_grade || ' (Expected: F)');

    -- ---------------------------------------------------------------------
    -- PART 2: PREPARING CONTROLLED TEST DATA (WITH ROBUST CLEANUP)
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- PART 2: PREPARING CONTROLLED TEST DATA ---');

    delete from enrollments where student_id in (9901, 9902, 9903) or course_id in (991, 992);
    delete from courses where course_id in (991, 992) or course_code in ('TST101', 'TST505');
    delete from students where student_id in (9901, 9902, 9903) or email like 'test99%@auca.ac.rw';

    insert into students (student_id, first_name, last_name, email, status, gpa)
    values (9901, 'TestActive', 'StudentOne', 'test9901@auca.ac.rw', 'Active', 3.50)
    returning student_id into v_active_stu_1;

    insert into students (student_id, first_name, last_name, email, status, gpa)
    values (9902, 'TestLowGPA', 'StudentTwo', 'test9902@auca.ac.rw', 'Active', 2.40)
    returning student_id into v_low_gpa_stu;

    insert into students (student_id, first_name, last_name, email, status, gpa)
    values (9903, 'TestInactive', 'StudentThree', 'test9903@auca.ac.rw', 'Suspended', 3.20)
    returning student_id into v_inactive_stu;

    insert into courses (course_id, course_code, course_name, max_students)
    values (991, 'TST101', 'Test Intro to Programming', 1)
    returning course_id into v_reg_course;

    insert into courses (course_id, course_code, course_name, max_students)
    values (992, 'TST505', 'Test Advanced Distributed Systems', 5)
    returning course_id into v_500_course;

    dbms_output.put_line('Test students (9901, 9902, 9903) and courses (TST101 [cap=1], TST505 [500-lvl]) ready.');

    -- ---------------------------------------------------------------------
    -- PART 3: ENROLLMENT RULES VALIDATION (R1, R2, R3, R4, R8)
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- PART 3: TESTING ENROLLMENT RULES (R1 - R4) ---');

    -- Test 3A: Valid enrollment (Active student into TST101)
    dbms_output.put_line('[Test 3A] Valid enrollment of Active Student 9901 into TST101 (991):');
    pr_enroll_student(v_active_stu_1, v_reg_course);

    -- Test 3B: Rule R1 - Inactive/Suspended student rejected
    dbms_output.put_line('[Test 3B] Rule R1 - Suspended Student 9903 attempting enrollment:');
    begin
        pr_enroll_student(v_inactive_stu, v_500_course);
        dbms_output.put_line('FAIL: Inactive student was not blocked!');
    exception
        when others then
            dbms_output.put_line('PASS (Blocked as expected): ' || sqlerrm);
    end;

    -- Test 3C: Rule R2 - Duplicate enrollment rejected
    dbms_output.put_line('[Test 3C] Rule R2 - Duplicate enrollment of Student 9901 into TST101 (991):');
    begin
        pr_enroll_student(v_active_stu_1, v_reg_course);
        dbms_output.put_line('FAIL: Duplicate enrollment was not blocked!');
    exception
        when others then
            dbms_output.put_line('PASS (Blocked as expected): ' || sqlerrm);
    end;

    -- Test 3D: Rule R3 - Full capacity course rejected (TST101 max_students = 1, now full)
    dbms_output.put_line('[Test 3D] Rule R3 - Student 9902 enrolling into full course TST101 (991):');
    begin
        pr_enroll_student(v_low_gpa_stu, v_reg_course);
        dbms_output.put_line('FAIL: Over-capacity enrollment was not blocked!');
    exception
        when others then
            dbms_output.put_line('PASS (Blocked as expected): ' || sqlerrm);
    end;

    -- Test 3E: Rule R4 - 500-level course requires GPA >= 3.0 (Student 9902 has 2.40)
    dbms_output.put_line('[Test 3E] Rule R4 - Low GPA Student 9902 (2.40) enrolling into 500-level TST505 (992):');
    begin
        pr_enroll_student(v_low_gpa_stu, v_500_course);
        dbms_output.put_line('FAIL: Low GPA student was allowed into 500-level course!');
    exception
        when others then
            dbms_output.put_line('PASS (Blocked as expected): ' || sqlerrm);
    end;

    -- Test 3F: Valid 500-level enrollment (Student 9901 has GPA 3.50 >= 3.0)
    dbms_output.put_line('[Test 3F] Valid 500-level enrollment of Student 9901 (GPA 3.50) into TST505 (992):');
    pr_enroll_student(v_active_stu_1, v_500_course);

    -- ---------------------------------------------------------------------
    -- PART 4: SCORING & GPA REFRESH VALIDATION (R5, R7, R8)
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- PART 4: TESTING SCORING & GPA CALCULATION (R5, R7) ---');

    -- Test 4A: Out-of-range score rejected
    dbms_output.put_line('[Test 4A] Rule R5 - Rejecting invalid score (105):');
    begin
        pr_update_score(v_active_stu_1, v_reg_course, 105);
        dbms_output.put_line('FAIL: Invalid score > 100 was not blocked!');
    exception
        when others then
            dbms_output.put_line('PASS (Blocked as expected): ' || sqlerrm);
    end;

    -- Test 4B: Valid scores with rounding (87.3 -> 87.5, 92.8 -> 93.0)
    dbms_output.put_line('[Test 4B] Updating valid scores for Student 9901:');
    pr_update_score(v_active_stu_1, v_reg_course, 87.3);
    pr_update_score(v_active_stu_1, v_500_course, 92.8);

    -- Test 4C: Refresh GPA for Student 9901
    dbms_output.put_line('[Test 4C] Refreshing GPA for Student 9901:');
    pr_refresh_gpa(v_active_stu_1);

    -- ---------------------------------------------------------------------
    -- PART 5: BATCH PROCESSING & REPORTING (PHASE 3)
    -- ---------------------------------------------------------------------
    dbms_output.put_line(chr(10) || '--- PART 5: TESTING BATCH GPA & REPORTS ---');
    pr_recalculate_all_gpas;
    pr_student_transcript(v_active_stu_1);
    pr_course_roster_report;

    -- ---------------------------------------------------------------------
    -- PART 6: AUDIT LOG VERIFICATION (R8)
    -- ---------------------------------------------------------------------
    select count(*) into v_log_count
    from registrar_log
    where student_id in (9901, 9902, 9903);

    dbms_output.put_line(chr(10) || '--- PART 6: AUDIT LOG VERIFICATION (R8) ---');
    dbms_output.put_line('Total REGISTRAR_LOG entries generated for test students: ' || v_log_count);

    -- Roll back test fixture data so baseline tables remain clean
    rollback to savepoint sp_registration_day_start;

    dbms_output.put_line(chr(10) || '=========================================================================');
    dbms_output.put_line('REGISTRATION DAY SIMULATION COMPLETED & CLEANED UP SUCCESSFULLY');
    dbms_output.put_line('=========================================================================');

exception
    when others then
        rollback to savepoint sp_registration_day_start;
        dbms_output.put_line('CRITICAL TEST SUITE FAILURE: ' || sqlerrm);
        raise;
end;
/