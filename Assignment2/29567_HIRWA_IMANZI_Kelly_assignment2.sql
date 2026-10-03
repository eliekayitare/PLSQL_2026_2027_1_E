-- ===========================================
-- TASK B3: %ROWTYPE and Years of Service
-- Student: Hirwa Imanzi  Kelly | ID: 29567
-- ===========================================
declare
    v_emp           employees%rowtype;
    v_hire_year     number;
    v_years_worked  number;
begin
    select * into v_emp
    from   employees
    where  employee_id = 22;

    v_hire_year    := extract(year from v_emp.hire_date);
    v_years_worked := trunc(months_between(sysdate, v_emp.hire_date) / 12);

    dbms_output.put_line('Name: ' || v_emp.first_name || ' ' || v_emp.last_name);
    dbms_output.put_line('Department: ' || v_emp.department);
    dbms_output.put_line('Salary: ' || v_emp.salary);
    dbms_output.put_line('Hire Year: ' || v_hire_year);
    dbms_output.put_line('Years Worked: ' || v_years_worked);
end;
/