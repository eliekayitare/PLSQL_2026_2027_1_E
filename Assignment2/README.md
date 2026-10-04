DECLARE
v_emp employees%ROWTYPE;
v_hire_year NUMBER;
v_years_worked NUMBER;
begin
SELECT \*
INTO v_emp
FROM EMPLOYEES
WHERE EMPLOYEE_ID=22;

v_hire_year := EXTRACT(YEAR FROM v_emp.hire_date);
v_years_worked:= EXTRACT(YEAR FROM SYSDATE)-v_hire_year;

DBMS_OUTPUT.PUT_LINE('Employee Name: ' ||v_emp.first_name || ' ' || v_emp.last_name);
DBMS_OUTPUT.PUT_LINE('Department: ' || v_emp.department);
DBMS_OUTPUT.PUT_LINE('Salary: ' || v_emp.salary);
DBMS_OUTPUT.PUT_LINE('Hire Year: ' || v_hire_year);
DBMS_OUTPUT.PUT_LINE('Complete Years Worked: ' || v_years_worked);

END;
/
