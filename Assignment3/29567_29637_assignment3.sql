set serveroutput on
-- ===========================================
-- TASK A1: Top Performing Students (RANK)
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
select
    s.first_name || ' ' || s.last_name          as full_name,
    count(e.score)                              as graded_courses,
    round(avg(e.score), 1)                      as avg_score,
    max(e.score)                                as highest_score,
    rank() over (order by avg(e.score) desc)    as score_rank
from students s
join enrollments e on e.student_id = s.student_id
where e.score is not null
group by s.student_id, s.first_name, s.last_name
having avg(e.score) >= 85
order by score_rank;

-- ===========================================
-- TASK A2: Course Fill Rate Report (FOR Loop, No Cursors)
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
declare
    v_course_code     courses.course_code%type;
    v_credits         courses.credits%type;
    v_max_students    courses.max_students%type;
    v_enrolled        number;
    v_fill_rate       number;
    v_label           varchar2(20);

    v_low_count       number := 0;
    v_moderate_count  number := 0;
    v_high_count      number := 0;
begin
    for v_id in 101..115 loop
        select course_code, credits, max_students
        into   v_course_code, v_credits, v_max_students
        from   courses
        where  course_id = v_id;

        select count(*) into v_enrolled
        from   enrollments
        where  course_id = v_id;

        v_fill_rate := round((v_enrolled / v_max_students) * 100, 1);

        case
            when v_fill_rate < 20 then
                v_label := 'Low Demand';
            when v_fill_rate < 50 then
                v_label := 'Moderate Demand';
            else
                v_label := 'High Demand';
        end case;

        if v_label = 'Low Demand' then
            v_low_count := v_low_count + 1;
        elsif v_label = 'Moderate Demand' then
            v_moderate_count := v_moderate_count + 1;
        else
            v_high_count := v_high_count + 1;
        end if;

        dbms_output.put_line(
            v_course_code || ' | Credits: ' || v_credits 
            || ' | Enrolled: ' || v_enrolled 
            || ' | Fill Rate: ' || v_fill_rate || '%'
            || ' | ' || v_label
        );
    end loop;

    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Low Demand: ' || v_low_count);
    dbms_output.put_line('Moderate Demand: ' || v_moderate_count);
    dbms_output.put_line('High Demand: ' || v_high_count);
end;
/

-- ===========================================
-- TASK B1: Implicit Cursor Attributes (SQL%FOUND, SQL%ROWCOUNT)
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
begin
    update enrollments
    set    status = 'Completed'
    where  score is not null
    and    course_id in (
        select course_id
        from   courses
        where  department = 'Mathematics'
    );

    if sql%found then
        dbms_output.put_line(sql%rowcount || ' enrollment(s) marked as Completed');
    else
        dbms_output.put_line('No enrollments updated');
    end if;

    rollback;
    dbms_output.put_line('Changes rolled back');
    -- Note: COMMIT would have permanently saved the status change to the database.
    -- We use ROLLBACK instead so every student's database stays identical to the lab setup.
end;
/

-- ===========================================
-- TASK B2: Implicit Cursor Attributes (SQL%NOTFOUND)
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
-- Run 1: student 1050, course 999 (expected: no match)
declare
    v_student_id  enrollments.student_id%type := 1050;
    v_course_id   enrollments.course_id%type  := 999;
begin
    delete from enrollments
    where  student_id = v_student_id
    and    course_id  = v_course_id;

    if sql%notfound then
        dbms_output.put_line('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    else
        dbms_output.put_line('Enrollment removed');
    end if;

    rollback;
end;
/

-- Run 2: student 1050, course 105 (expected: match, if it exists)
declare
    v_student_id  enrollments.student_id%type := 1050;
    v_course_id   enrollments.course_id%type  := 105;
begin
    delete from enrollments
    where  student_id = v_student_id
    and    course_id  = v_course_id;

    if sql%notfound then
        dbms_output.put_line('No enrollment found for student ' || v_student_id || ' in course ' || v_course_id);
    else
        dbms_output.put_line('Enrollment removed');
    end if;

    rollback;
end;
/

-- Comment: SQL%ISOPEN always returns FALSE for implicit cursors because Oracle
-- automatically opens and closes the implicit cursor around each SQL statement —
-- by the time your code can check %ISOPEN, the cursor has already been closed.

-- ===========================================
-- TASK C1: Explicit Cursor with OPEN-FETCH-CLOSE
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
declare
    cursor c_cohort is
        select student_id, first_name || ' ' || last_name as full_name, email, gpa
        from   students
        where  enrollment_date = date '2024-09-01'
        order by gpa desc;

    v_student     c_cohort%rowtype;
    v_count       number := 0;
    v_gpa_total   number := 0;
    v_avg_gpa     number;
begin
    open c_cohort;

    loop
        fetch c_cohort into v_student;
        exit when c_cohort%notfound;

        v_count     := v_count + 1;
        v_gpa_total := v_gpa_total + v_student.gpa;

        dbms_output.put_line(
            v_count || '. ' || v_student.full_name || ' (' || v_student.student_id || ') | ' 
            || v_student.email || ' | GPA ' || v_student.gpa
        );
    end loop;

    close c_cohort;

    if v_count > 0 then
        v_avg_gpa := round(v_gpa_total / v_count, 2);
    else
        v_avg_gpa := 0;
    end if;

    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Total Students: ' || v_count);
    dbms_output.put_line('Cohort Average GPA: ' || v_avg_gpa);
end;
/

-- ===========================================
-- TASK C2: Cursor Attributes (%ISOPEN, %ROWCOUNT)
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
declare
    cursor c_emp is
        select employee_id, first_name || ' ' || last_name as full_name, salary
        from   employees
        order by salary desc;

    v_emp  c_emp%rowtype;
begin
    dbms_output.put_line('Before OPEN - Is cursor open? ' || 
        case when c_emp%isopen then 'TRUE' else 'FALSE' end);

    open c_emp;

    dbms_output.put_line('After OPEN - Is cursor open? ' || 
        case when c_emp%isopen then 'TRUE' else 'FALSE' end);

    loop
        fetch c_emp into v_emp;
        exit when c_emp%notfound;

        dbms_output.put_line(c_emp%rowcount || '. ' || v_emp.full_name || ' - RWF ' || v_emp.salary);

        exit when c_emp%rowcount >= 5;
    end loop;

    dbms_output.put_line('Rows fetched (%ROWCOUNT): ' || c_emp%rowcount);

    close c_emp;

    dbms_output.put_line('After CLOSE - Is cursor open? ' || 
        case when c_emp%isopen then 'TRUE' else 'FALSE' end);

    -- Comment: %ROWCOUNT after the loop is not the total number of employees in the
    -- table, because we deliberately stopped fetching after the 5th row. %ROWCOUNT
    -- only reflects how many rows THIS cursor has fetched so far, not how many rows
    -- exist that match the query — it would equal the full employee count only if
    -- we had fetched every single row before closing.
end;
/

-- ===========================================
-- TASK D1: Course Roster (Cursor with Parameter, FOR Loop)
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
declare
    cursor c_roster(p_course_id in courses.course_id%type) is
        select s.first_name || ' ' || s.last_name as full_name, e.score, e.grade
        from   enrollments e
        join   students s on s.student_id = e.student_id
        where  e.course_id = p_course_id
        order by e.score desc nulls last;

    v_course_name   courses.course_name%type;
    v_total         number;
    v_graded        number;
    v_score_sum     number;
begin
    for v_course_id in (select 101 as id from dual union select 103 from dual union select 110 from dual) loop

        select course_name into v_course_name
        from   courses
        where  course_id = v_course_id.id;

        dbms_output.put_line('===== ' || v_course_name || ' (Course ' || v_course_id.id || ') =====');

        v_total     := 0;
        v_graded    := 0;
        v_score_sum := 0;

        for v_student in c_roster(v_course_id.id) loop
            v_total := v_total + 1;

            if v_student.score is not null then
                v_graded    := v_graded + 1;
                v_score_sum := v_score_sum + v_student.score;
                dbms_output.put_line(v_student.full_name || ' | Score: ' || v_student.score || ' | Grade: ' || v_student.grade);
            else
                dbms_output.put_line(v_student.full_name || ' | Not graded');
            end if;
        end loop;

        if v_total = 0 then
            dbms_output.put_line('No students enrolled');
        else
            dbms_output.put_line('Total: ' || v_total || ' | Graded: ' || v_graded);
            if v_graded > 0 then
                dbms_output.put_line('Average (graded only): ' || round(v_score_sum / v_graded, 1));
            end if;
        end if;

        dbms_output.put_line(' ');
    end loop;
end;
/

-- ===========================================
-- TASK D2: Staff Above Department Average (Nested Cursors)
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
declare
    cursor c_above_avg(p_department in employees.department%type, p_min_salary in number) is
        select first_name || ' ' || last_name as full_name, salary
        from   employees
        where  department = p_department
        and    salary > p_min_salary
        order by salary desc;

    v_avg_salary       number;
    v_found_any        boolean;
    v_total_listed     number := 0;
begin
    for v_dept in (select department_name from departments) loop

        select avg(salary) into v_avg_salary
        from   employees
        where  department = v_dept.department_name;

        if v_avg_salary is null then
            dbms_output.put_line(v_dept.department_name || ': No staff in this department');
        else
            dbms_output.put_line('===== ' || v_dept.department_name || ' (Avg Salary: ' || round(v_avg_salary, 2) || ') =====');

            v_found_any := false;

            for v_emp in c_above_avg(v_dept.department_name, v_avg_salary) loop
                v_found_any    := true;
                v_total_listed := v_total_listed + 1;

                dbms_output.put_line(
                    v_emp.full_name || ' | Salary: ' || v_emp.salary 
                    || ' | Above Avg by: ' || round(v_emp.salary - v_avg_salary, 2)
                );
            end loop;

            if not v_found_any then
                dbms_output.put_line('(No employees above average in this department)');
            end if;
        end if;

        dbms_output.put_line(' ');
    end loop;

    dbms_output.put_line('Total Employees Listed: ' || v_total_listed);
end;
/

-- ===========================================
-- TASK E1: Cursor Variable (SYS_REFCURSOR) - Three Reports
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
declare
    v_cursor      sys_refcursor;
    v_report      varchar2(20) := 'HONOURS';  -- change this value to test each case

    v_student_id      students.student_id%type;
    v_full_name       varchar2(100);
    v_gpa             students.gpa%type;
    v_enrollment_date students.enrollment_date%type;

    v_count       number := 0;
begin
    if v_report = 'HONOURS' then
        open v_cursor for
            select student_id, first_name || ' ' || last_name, gpa, enrollment_date
            from   students
            where  gpa >= 3.7
            order by gpa desc;

    elsif v_report = 'PROBATION' then
        open v_cursor for
            select student_id, first_name || ' ' || last_name, gpa, enrollment_date
            from   students
            where  gpa < 3.0
            order by gpa asc;

    elsif v_report = 'NEW_INTAKE' then
        open v_cursor for
            select student_id, first_name || ' ' || last_name, gpa, enrollment_date
            from   students
            where  enrollment_date >= date '2024-09-01'
            order by enrollment_date desc;

    else
        dbms_output.put_line('Unknown report type');
    end if;

    if v_report in ('HONOURS', 'PROBATION', 'NEW_INTAKE') then
        dbms_output.put_line('===== ' || v_report || ' REPORT =====');

        loop
            fetch v_cursor into v_student_id, v_full_name, v_gpa, v_enrollment_date;
            exit when v_cursor%notfound;

            v_count := v_count + 1;

            dbms_output.put_line(
                v_student_id || ' | ' || v_full_name || ' | GPA ' || v_gpa 
                || ' | Enrolled: ' || to_char(v_enrollment_date, 'DD-MON-YYYY')
            );
        end loop;

        dbms_output.put_line('----------------------------------------');
        dbms_output.put_line('Total Rows: ' || v_cursor%rowcount);

        close v_cursor;
    end if;
end;
/

-- ===========================================
-- TASK F1: Score Curve (FOR UPDATE / WHERE CURRENT OF)
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
declare
    cursor c_curve is
        select student_id, score, grade
        from   enrollments
        where  course_id = 101
        and    score is not null
        and    score < 80
        for update of score, grade;

    v_new_score     enrollments.score%type;
    v_new_grade     enrollments.grade%type;
    v_old_grade     enrollments.grade%type;
    v_count         number := 0;
begin
    for v_enr in c_curve loop
        v_old_grade := v_enr.grade;

        v_new_score := least(v_enr.score + 3, 100);

        v_new_grade := case
            when v_new_score >= 90 then 'A'
            when v_new_score >= 80 then 'B'
            when v_new_score >= 70 then 'C'
            when v_new_score >= 60 then 'D'
            else 'F'
        end;

        update enrollments
        set    score = v_new_score,
               grade = v_new_grade
        where current of c_curve;

        v_count := v_count + 1;

        dbms_output.put_line(
            'Student ' || v_enr.student_id || ': ' || v_enr.score || ' (' || v_old_grade || ') -> ' 
            || v_new_score || ' (' || v_new_grade || ')'
        );
    end loop;

    dbms_output.put_line('----------------------------------------');
    dbms_output.put_line('Enrollments Curved: ' || v_count);

    rollback;
    -- Note: COMMIT would have permanently saved the curved scores/grades to the database.
    -- We use ROLLBACK instead so every student's database stays identical to the lab setup.

    -- Comment: FOR UPDATE protects against another session modifying or deleting these
    -- same rows while we're in the middle of reading and updating them (preventing a
    -- lost-update race condition). The row locks it takes are released as soon as the
    -- transaction ends — here, at the ROLLBACK (in normal use, a COMMIT would release
    -- them instead).
end;
/

-- ===========================================
-- TASK G1: Computer Science Course Performance Report (Combined)
-- Student: Hirwa Imanzi Kelly ft Muhire Daddy | ID: 29567 and 29637
-- ===========================================
declare
    cursor c_courses is
        select course_id, course_code, course_name, instructor, max_students
        from   courses
        where  department = 'Computer Science'
        order by course_code;

    cursor c_enrollments(p_course_id in courses.course_id%type) is
        select s.first_name || ' ' || s.last_name as full_name, e.score
        from   enrollments e
        join   students s on s.student_id = e.student_id
        where  e.course_id = p_course_id;

    v_course          c_courses%rowtype;

    v_enrolled        number;
    v_graded          number;
    v_min_score       number;
    v_max_score       number;
    v_score_sum       number;
    v_avg_score       number;
    v_label           varchar2(20);

    v_courses_done        number := 0;
    v_best_course_name    varchar2(100);
    v_best_avg            number := -1;
    v_total_below_avg     number := 0;
begin
    open c_courses;

    loop
        fetch c_courses into v_course;
        exit when c_courses%notfound;

        v_enrolled   := 0;
        v_graded     := 0;
        v_min_score  := null;
        v_max_score  := null;
        v_score_sum  := 0;

        -- First pass: gather stats
        for v_enr in c_enrollments(v_course.course_id) loop
            v_enrolled := v_enrolled + 1;

            if v_enr.score is not null then
                v_graded    := v_graded + 1;
                v_score_sum := v_score_sum + v_enr.score;

                if v_min_score is null or v_enr.score < v_min_score then
                    v_min_score := v_enr.score;
                end if;
                if v_max_score is null or v_enr.score > v_max_score then
                    v_max_score := v_enr.score;
                end if;
            end if;
        end loop;

        if v_graded > 0 then
            v_avg_score := round(v_score_sum / v_graded, 1);
        else
            v_avg_score := null;
        end if;

        if v_avg_score is null then
            v_label := 'No results yet';
        elsif v_avg_score >= 85 then
            v_label := 'Strong';
        elsif v_avg_score >= 75 then
            v_label := 'Satisfactory';
        else
            v_label := 'Needs Attention';
        end if;

        dbms_output.put_line('===== ' || v_course.course_code || ' - ' || v_course.course_name || ' =====');
        dbms_output.put_line('Instructor: ' || v_course.instructor);
        dbms_output.put_line('Enrolled: ' || v_enrolled || ' / ' || v_course.max_students);
        dbms_output.put_line('Graded: ' || v_graded);

        if v_graded > 0 then
            dbms_output.put_line('Min: ' || v_min_score || ' | Max: ' || v_max_score || ' | Avg: ' || v_avg_score);
        end if;

        dbms_output.put_line('Label: ' || v_label);

        -- Second pass: list students below course average
        if v_avg_score is not null then
            for v_enr in c_enrollments(v_course.course_id) loop
                if v_enr.score is not null and v_enr.score < v_avg_score then
                    dbms_output.put_line('Below Average: ' || v_enr.full_name || ' (' || v_enr.score || ')');
                    v_total_below_avg := v_total_below_avg + 1;
                end if;
            end loop;
        end if;

        v_courses_done := v_courses_done + 1;

        if v_avg_score is not null and v_avg_score > v_best_avg then
            v_best_avg         := v_avg_score;
            v_best_course_name := v_course.course_name;
        end if;

        dbms_output.put_line(' ');
    end loop;

    close c_courses;

    dbms_output.put_line('========================================');
    dbms_output.put_line('SUMMARY');
    dbms_output.put_line('Courses Processed: ' || v_courses_done);
    dbms_output.put_line('Highest Average Course: ' || nvl(v_best_course_name, 'N/A') || ' (' || v_best_avg || ')');
    dbms_output.put_line('Total Below-Average Students: ' || v_total_below_avg);
end;
/